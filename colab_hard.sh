#!/bin/bash
# 无 KVM 硬跑：emulator 30.0.26 + armeabi-v7a Android 7.1 + TCG 全仿真
# 用法: bash colab_hard.sh [apk]   默认 /content/target.apk

APK="${1:-/content/target.apk}"
DEST="${DEST:-/content}"
WORK=/content/work
mkdir -p "$WORK" "$DEST/dump"

die(){ echo "FATAL: $*" >&2; exit 1; }

echo "=== 0. 环境 ==="
nproc; free -g | head -2
[ -f "$APK" ] || { echo "下载 APK"; wget -q https://raw.githubusercontent.com/cmrpcmr1-boop/uncompress-unpack/main/target.apk -O "$APK"; }

echo "=== 1. 依赖 (Java8 + 32位运行库) ==="
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq || true
# Ubuntu 22.04+ 没有 libncurses5/libtinfo5：从 focal 仓库补装，失败也不中断
apt-get install -y -qq wget unzip zip xz-utils lib32stdc++6 lib32z1 \
  libx11-6 libpulse0 libgl1 libnss3 python3-pip openjdk-8-jdk-headless > /dev/null || \
  apt-get install -y -qq wget unzip zip xz-utils lib32stdc++6 lib32z1 \
  libx11-6 libpulse0 libgl1 libnss3 python3-pip > /dev/null || true
# libtinfo5 (emulator 30 需要老 ncurses)
if ! ldconfig -p | grep -q libtinfo.so.5; then
  curl -sL -o /tmp/t5.deb http://archive.ubuntu.com/ubuntu/pool/universe/n/ncurses/libtinfo5_6.2-0ubuntu2.1_amd64.deb \
    && dpkg -i /tmp/t5.deb > /dev/null 2>&1 || true
fi
# Java 8：Ubuntu 22.04+ 仓库没有 openjdk-8，用 Temurin 8 的 tar.gz
if [ ! -x /opt/jdk8/bin/java ]; then
  echo "下载 Temurin JDK 8"
  curl -sL -o /tmp/jdk8.tar.gz "https://github.com/adoptium/temurin8-binaries/releases/download/jdk8u422-b05/OpenJDK8U-jdk_x64_linux_hotspot_8u422b05.tar.gz"
  mkdir -p /opt/jdk8
  tar xzf /tmp/jdk8.tar.gz -C /opt/jdk8 --strip-components=1 || true
fi
export JAVA_HOME=/opt/jdk8
export PATH=$JAVA_HOME/bin:$PATH
java -version 2>&1 | head -2 || echo "WARN: jdk8 未就绪"

echo "=== 2. 老 emulator 30.0.26 (支持 ARM 镜像 + TCG) ==="
cd "$WORK"
[ -x emulator/emulator ] || {
  curl -sL -o emu.zip https://dl.google.com/android/repository/emulator-linux-5889189.zip
  unzip -q emu.zip
}
./emulator/emulator -version 2>&1 | head -3
export ANDROID_SDK_ROOT="$WORK/sdk"
export ANDROID_HOME="$WORK/sdk"
mkdir -p "$ANDROID_SDK_ROOT"
[ -d cmdline-tools ] || {
  curl -sL -o ct.zip https://dl.google.com/android/repository/commandlinetools-linux-9477386_latest.zip
  unzip -q ct.zip
}
mkdir -p "$ANDROID_SDK_ROOT/cmdline-tools"
[ -d "$ANDROID_SDK_ROOT/cmdline-tools/latest" ] || mv cmdline-tools "$ANDROID_SDK_ROOT/cmdline-tools/latest"
export PATH="$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/platform-tools:$PATH"

echo "=== 3. 系统镜像 (arm64-v8a, Android 9) ==="
yes | sdkmanager --licenses > /dev/null 2>&1 || true
sdkmanager "platform-tools" "system-images;android-28;google_apis;arm64-v8a" 2>&1 | tail -3

echo "=== 4. AVD ==="
# avdmanager 是 SDK 组件，需要 Java 11+；emulator 30 反过来只认 Java 8
export JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64
export PATH=$JAVA_HOME/bin:$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/platform-tools:$PATH
java -version 2>&1 | head -1
AVDHOME="$HOME/.android/avd"
mkdir -p "$AVDHOME"
rm -rf "$AVDHOME/jg.avd" "$AVDHOME/jg.ini"
echo no | avdmanager create avd -n jg -k "system-images;android-28;google_apis;arm64-v8a" --force
if [ ! -f "$AVDHOME/jg.ini" ]; then
  echo "AVD 创建失败，重试（老 avdmanager 语法）"
  echo no | avdmanager create avd -n jg -k "system-images;android-28;google_apis;arm64-v8a" --force
fi
ls -l "$AVDHOME" | head
[ -f "$AVDHOME/jg.ini" ] || { echo "FAIL: jg.ini 不存在，AVD 没建成"; exit 1; }
grep -E "image.sysdir|abi.type|hw.cpu" "$AVDHOME/jg.avd/config.ini"

echo "=== 5. 启动 (TCG, 这是慢的部分) ==="
# emulator 30.0.26 必须要 Java 8
export JAVA_HOME=/opt/jdk8
export PATH=$JAVA_HOME/bin:$PATH
export ANDROID_AVD_HOME="$HOME/.android/avd"
java -version 2>&1 | head -1
cd "$WORK"
nohup ./emulator/emulator -avd jg  -no-window -no-audio -no-boot-anim -no-snapshot \
  -accel off -gpu swiftshader_indirect -memory 2048 -cores 2 \
  -wipe-data > "$WORK/emu.log" 2>&1 &
EMUPID=$!
echo "emulator pid=$EMUPID"
sleep 20
tail -20 "$WORK/emu.log"
"$ANDROID_SDK_ROOT/platform-tools/adb" start-server > /dev/null 2>&1

echo "=== 6. 等开机 (最多 90 分钟) ==="
for i in $(seq 1 540); do
  b=$("$ANDROID_SDK_ROOT/platform-tools/adb" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  if [ "$b" = "1" ]; then echo "BOOTED after $((i*10))s"; break; fi
  if [ $((i % 12)) -eq 0 ]; then
    echo "[$((i*10))s] still booting... $(tail -1 "$WORK/emu.log" 2>/dev/null | cut -c1-80)"
  fi
  sleep 10
done
b=$("$ANDROID_SDK_ROOT/platform-tools/adb" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
[ "$b" = "1" ] || { echo "BOOT TIMEOUT"; tail -40 "$WORK/emu.log"; exit 1; }
"$ANDROID_SDK_ROOT/platform-tools/adb" shell getprop ro.product.cpu.abi

echo "=== 7. frida ==="
cd "$WORK"
ADB="$ANDROID_SDK_ROOT/platform-tools/adb"
$ADB root 2>/dev/null || true
sleep 3
[ -f fs64.xz ] || curl -sL -o fs64.xz https://github.com/frida/frida/releases/download/16.5.9/frida-server-16.5.9-android-arm64.xz
xz -dkf fs64.xz
$ADB push fs64 /data/local/tmp/frida-server
$ADB shell chmod 755 /data/local/tmp/frida-server
$ADB shell "nohup /data/local/tmp/frida-server >/dev/null 2>&1 &"
sleep 5

echo "=== 8. 装 App + 脱壳 ==="
$ADB install -r -g "$APK" 2>&1 | tail -3
pip3 install -q frida==16.5.9 frida-tools frida-dexdump
frida-dexdump -U -f com.cjtec.uncompress -d -o "$DEST/dump" 2>&1 | tail -30

echo "=== 9. 打包 ==="
cd "$DEST"
ls -lh dump/ 2>/dev/null | head -20
(cd dump && zip -qr "$DEST/dump.zip" . ) 2>/dev/null
ls -lh "$DEST/dump.zip" 2>/dev/null
echo "=== DONE ==="
