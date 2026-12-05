#!/usr/bin/env bash
# 解压缩全能王 4.8.2 脱壳 —— Colab 一键脚本
# 用法：
#   1) 在 Colab 新建 notebook，先跑：
#        from google.colab import files; files.upload()   # 上传 解压缩全能王.apk
#   2) 然后：
#        !bash colab_unpack.sh /content/target.apk
# 产物：/content/dump/*.dex ，最后自动打包 /content/dump.zip
set -uo pipefail

APK="${1:-/content/target.apk}"
WORK="${WORK:-/content}"
SDK=$WORK/android-sdk
DUMP=$WORK/dump
FRIDA_VER=16.5.9

say(){ echo -e "\n\033[1;36m[*] $*\033[0m"; }
die(){ echo -e "\033[1;31m[!] $*\033[0m"; exit 1; }

[ -f "$APK" ] || die "找不到 APK：$APK"

say "0. 硬件检查"
if [ -w /dev/kvm ]; then
  ACCEL=on; echo "  KVM 可用 → 硬件加速"
elif [ -e /dev/kvm ]; then
  chmod 666 /dev/kvm 2>/dev/null || true
  if [ -w /dev/kvm ]; then ACCEL=on; echo "  KVM 已 chmod → 硬件加速"
  else die "有 /dev/kvm 但无写权限且 chmod 失败，换机器。"; fi
else
  die "这台机器没有 /dev/kvm。2 核 TCG 跑 x86_64 Android 需要数小时且必然超时，不跑。
  正确做法：运行时 → 断开连接并删除运行时 → 连接 → 再跑本脚本。"
  ACCEL=off
fi
nproc; free -g | head -2

say "1. 安装依赖"
apt-get -qq update
apt-get -qq install -y openjdk-11-jdk-headless unzip wget xz-utils zip libx11-6 libpulse0 libgl1 libnss3 python3-pip >/dev/null 2>&1

say "2. 安装 Android SDK"
mkdir -p "$SDK/cmdline-tools"
cd "$SDK/cmdline-tools"
if [ ! -d latest ]; then
  wget -q https://dl.google.com/android/repository/commandlinetools-linux-9477386_latest.zip -O cmdtools.zip
  unzip -q cmdtools.zip && mv cmdline-tools latest && rm cmdtools.zip
fi
export ANDROID_HOME=$SDK
export ANDROID_SDK_ROOT=$SDK
export PATH=$SDK/cmdline-tools/latest/bin:$SDK/platform-tools:$SDK/emulator:$PATH
# sdkmanager 要 Java 11，Colab 默认 17/21 → 强制切 11
export JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64
export PATH=$JAVA_HOME/bin:$PATH
java -version 2>&1 | head -1
yes | sdkmanager --licenses >/dev/null 2>&1 || true
sdkmanager --install "platform-tools" "emulator" "system-images;android-30;google_apis;x86_64" 2>&1 | tail -3

say "3. 创建 AVD"
echo no | avdmanager create avd -n jg -k "system-images;android-30;google_apis;x86_64" -d pixel_5 --force 2>&1 | tail -2

say "4. 启动模拟器（arm64 so 走 NDK translation）"
pkill -f qemu-system 2>/dev/null
nohup emulator -avd jg \
  -no-window -no-audio -no-boot-anim -no-snapshot \
  -gpu swiftshader_indirect -accel $ACCEL \
  -memory 4096 -cores 4 \
  -netdelay none -netspeed full \
  > $WORK/emu.log 2>&1 &

adb wait-for-device
say "   等待 Android 启动完成…"
for i in $(seq 1 180); do
  B=$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$B" = "1" ] && break
  sleep 5
  [ $((i % 12)) -eq 0 ] && echo "   ... ${i}0s"
done
[ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = "1" ] || die "启动超时，看 /content/emu.log"
echo "   boot ok: $(adb shell getprop ro.build.version.release | tr -d '\r') / $(adb shell getprop ro.product.cpu.abi | tr -d '\r')"

say "5. 拿 root（google_apis 镜像 adb root 可用）"
adb root 2>/dev/null; sleep 3; adb wait-for-device
echo "   whoami=$(adb shell whoami | tr -d '\r')"

say "6. 装 frida-server ($FRIDA_VER, x86_64)"
cd $WORK
if [ ! -f frida-server ]; then
  wget -q "https://github.com/frida/frida/releases/download/$FRIDA_VER/frida-server-$FRIDA_VER-android-x86_64.xz" -O fs.xz \
    || die "frida-server 下载失败，检查版本号"
  unxz -f fs.xz && mv fs frida-server
fi
adb push frida-server /data/local/tmp/frida-server >/dev/null
adb shell "chmod 755 /data/local/tmp/frida-server; pkill -f frida-server; nohup /data/local/tmp/frida-server >/dev/null 2>&1 &"
sleep 3
adb shell "ps -A | grep frida" | head -2

say "7. 安装目标 APK"
adb install -r -g "$APK" 2>&1 | tail -3
adb shell "pm list packages | grep cjtec"

say "8. frida-dexdump 脱壳"
pip3 install -q "frida==$FRIDA_VER" frida-tools frida-dexdump 2>&1 | tail -2
mkdir -p $DUMP
# -f 启动并 attach，-d 深度 dump，-o 输出目录
timeout 900 frida-dexdump -U -f com.cjtec.uncompress -d -o $DUMP 2>&1 | tail -30 || echo "  dexdump 返回非 0，继续检查产物"

say "9. 结果"
ls -la $DUMP 2>/dev/null | head -20
CNT=$(ls $DUMP/*.dex 2>/dev/null | wc -l)
echo "   dex 数量: $CNT"
if [ "$CNT" -gt 0 ]; then
  cd $WORK && zip -qr dump.zip dump && ls -lh dump.zip
  echo -e "\n\033[1;32m[✓] 成功，下载 /content/dump.zip\033[0m"
  echo "    Colab 里执行：from google.colab import files; files.download('/content/dump.zip')"
else
  echo -e "\n\033[1;31m[!] 没 dump 到 dex\033[0m"
  echo "    1) 先手动点开一次 App：adb shell monkey -p com.cjtec.uncompress -c android.intent.category.LAUNCHER 1"
  echo "    2) 再跑：frida-dexdump -U -f com.cjtec.uncompress -d -o /content/dump"
  echo "    3) 若 App 因 x86 环境拒绝启动，看：adb logcat | grep -i jiagu"
fi
