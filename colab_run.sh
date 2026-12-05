#!/bin/bash
# 全自动：arm64 Android 9 + emulator 30.0.26 + TCG + frida-dexdump
APK="${1:-/content/target.apk}"
DEST="${DEST:-/content}"
WORK=/content/work
mkdir -p "$WORK" "$DEST/dump"

step(){ echo ""; echo "########## $* ##########"; }
fail(){ echo ""; echo "!!!!!!!!!! FAIL: $* !!!!!!!!!!"; exit 1; }

step "0 环境"
nproc; free -g | head -2
[ -f "$APK" ] || wget -q https://raw.githubusercontent.com/cmrpcmr1-boop/uncompress-unpack/main/target.apk -O "$APK" || fail "APK 下载失败"
ls -lh "$APK"

step "1 依赖"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq 2>/dev/null || true
apt-get install -y -qq wget unzip zip xz-utils lib32stdc++6 lib32z1 libx11-6 libpulse0 libgl1 libnss3 python3-pip 2>/dev/null || true
if ! ldconfig -p | grep -q libtinfo.so.5; then
  curl -sL -o /tmp/t5.deb http://archive.ubuntu.com/ubuntu/pool/universe/n/ncurses/libtinfo5_6.2-0ubuntu2.1_amd64.deb 2>/dev/null && dpkg -i /tmp/t5.deb >/dev/null 2>&1 || true
fi
if [ ! -x /opt/jdk8/bin/java ]; then
  step "1b 下载 JDK8"
  curl -sL -o /tmp/jdk8.tgz "https://github.com/adoptium/temurin8-binaries/releases/download/jdk8u422-b05/OpenJDK8U-jdk_x64_linux_hotspot_8u422b05.tar.gz" || fail "jdk8 下载失败"
  mkdir -p /opt/jdk8 && tar xzf /tmp/jdk8.tgz -C /opt/jdk8 --strip-components=1 || fail "jdk8 解压失败"
fi
[ -x /opt/jdk8/bin/java ] || fail "jdk8 不可用"
[ -x /usr/lib/jvm/java-11-openjdk-amd64/bin/java ] || (apt-get install -y -qq openjdk-11-jdk-headless 2>/dev/null || true)
[ -x /usr/lib/jvm/java-11-openjdk-amd64/bin/java ] || fail "jdk11 不可用"

step "2 emulator 30.0.26"
cd "$WORK"
if [ ! -x emulator/emulator ]; then
  curl -sL -o emu.zip https://dl.google.com/android/repository/emulator-linux-5889189.zip || fail "emulator 下载失败"
  unzip -q emu.zip || fail "emulator 解压失败"
fi
[ -x emulator/emulator ] || fail "emulator 二进制缺失"
export JAVA_HOME=/opt/jdk8; export PATH=$JAVA_HOME/bin:$PATH
./emulator/emulator -version 2>&1 | head -2 || fail "emulator 无法运行"

step "3 SDK + 镜像"
export ANDROID_SDK_ROOT="$WORK/sdk"
export ANDROID_HOME="$WORK/sdk"
mkdir -p "$ANDROID_SDK_ROOT/cmdline-tools"
if [ ! -d "$ANDROID_SDK_ROOT/cmdline-tools/latest/bin" ]; then
  [ -d cmdline-tools ] || { curl -sL -o ct.zip https://dl.google.com/android/repository/commandlinetools-linux-9477386_latest.zip || fail "cmdline-tools 下载失败"; unzip -q ct.zip; }
  rm -rf "$ANDROID_SDK_ROOT/cmdline-tools/latest"
  mv cmdline-tools "$ANDROID_SDK_ROOT/cmdline-tools/latest"
fi
export JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64
export PATH=$JAVA_HOME/bin:$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/platform-tools:$PATH
java -version 2>&1 | head -1
yes 2>/dev/null | sdkmanager --licenses >/dev/null 2>&1 || true
sdkmanager "platform-tools" "system-images;android-28;google_apis;arm64-v8a" 2>&1 | tail -5
[ -d "$ANDROID_SDK_ROOT/system-images/android-28/google_apis/arm64-v8a" ] || fail "arm64 镜像未安装"

step "4 AVD"
export ANDROID_AVD_HOME="$HOME/.android/avd"
mkdir -p "$ANDROID_AVD_HOME"
rm -rf "$ANDROID_AVD_HOME/jg.avd" "$ANDROID_AVD_HOME/jg.ini"
echo no | avdmanager create avd -n jg -k "system-images;android-28;google_apis;arm64-v8a" --force 2>&1 | tail -10
ls -l "$ANDROID_AVD_HOME" 2>/dev/null
[ -f "$ANDROID_AVD_HOME/jg.ini" ] || fail "jg.ini 没生成，AVD 创建失败"
grep -E "image.sysdir|abi.type|hw.cpu.arch" "$ANDROID_AVD_HOME/jg.avd/config.ini" || true

step "5 启动 emulator"
export JAVA_HOME=/opt/jdk8; export PATH=$JAVA_HOME/bin:$PATH
export ANDROID_AVD_HOME="$HOME/.android/avd"
cd "$WORK"
./emulator/emulator -avd jg -no-window -no-audio -no-boot-anim -no-snapshot \
  -accel off -gpu swiftshader_indirect -memory 2048 -cores 2 -wipe-data \
  > "$WORK/emu.log" 2>&1 &
echo "pid=$!"
sleep 25
tail -25 "$WORK/emu.log"
grep -qi "panic\|error: unknown avd\|not supported" "$WORK/emu.log" && fail "emulator 启动即失败，见上方日志"
"$ANDROID_SDK_ROOT/platform-tools/adb" start-server >/dev/null 2>&1

step "6 等开机 (最多 100 分钟)"
for i in $(seq 1 600); do
  b=$("$ANDROID_SDK_ROOT/platform-tools/adb" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$b" = "1" ] && { echo "BOOTED after $((i*10))s"; break; }
  [ $((i % 6)) -eq 0 ] && echo "[$((i*10))s] $(tail -1 "$WORK/emu.log" 2>/dev/null | cut -c1-70)"
  sleep 10
done
b=$("$ANDROID_SDK_ROOT/platform-tools/adb" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
[ "$b" = "1" ] || { tail -30 "$WORK/emu.log"; fail "开机超时"; }
ADB="$ANDROID_SDK_ROOT/platform-tools/adb"
$ADB shell getprop ro.product.cpu.abi

step "7 frida"
$ADB root >/dev/null 2>&1 || true
sleep 3
[ -f fs64.xz ] || curl -sL -o fs64.xz https://github.com/frida/frida/releases/download/16.5.9/frida-server-16.5.9-android-arm64.xz || fail "frida 下载失败"
xz -dkf fs64.xz
$ADB push fs64 /data/local/tmp/frida-server >/dev/null || fail "push frida 失败"
$ADB shell chmod 755 /data/local/tmp/frida-server
$ADB shell "nohup /data/local/tmp/frida-server >/dev/null 2>&1 &"
sleep 6
pip3 install -q frida==16.5.9 frida-tools frida-dexdump 2>&1 | tail -2
frida-ps -U 2>&1 | head -10 || fail "frida 连不上"

step "8 装 App"
$ADB install -r -g "$APK" 2>&1 | tail -3 || fail "APK 安装失败"

step "9 脱壳"
frida-dexdump -U -f com.cjtec.uncompress -d -o "$DEST/dump" 2>&1 | tail -40

step "10 打包"
ls -lh "$DEST/dump" 2>/dev/null | head -20
(cd "$DEST/dump" && zip -qr "$DEST/dump.zip" .) 2>/dev/null
ls -lh "$DEST/dump.zip" 2>/dev/null
echo ""; echo "########## DONE ##########"
