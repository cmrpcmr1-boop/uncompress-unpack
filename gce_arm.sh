#!/bin/bash
# GCE startup-script: x86_64 Android 11 + KVM + frida hook 绕过 ABI 检测 + 脱壳
exec > /var/log/unpack.log 2>&1
set -x
echo "=== 0. KVM ==="
ls -l /dev/kvm
chmod 666 /dev/kvm || { echo "NO KVM"; exit 1; }
echo "=== 1. deps ==="
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq wget unzip zip xz-utils openjdk-11-jdk-headless libx11-6 libpulse0 libgl1 libnss3 python3-pip
echo "=== 2. sdk ==="
mkdir -p /opt/android-sdk
cd /opt
wget -q https://dl.google.com/android/repository/commandlinetools-linux-9477386_latest.zip -O ct.zip
unzip -q ct.zip
mkdir -p /opt/android-sdk/cmdline-tools
mv cmdline-tools /opt/android-sdk/cmdline-tools/latest
export ANDROID_SDK_ROOT=/opt/android-sdk
export ANDROID_HOME=/opt/android-sdk
export PATH=$PATH:/opt/android-sdk/cmdline-tools/latest/bin:/opt/android-sdk/platform-tools:/opt/android-sdk/emulator
yes | sdkmanager --licenses > /dev/null 2>&1
sdkmanager "platform-tools" "emulator" "system-images;android-30;google_apis;x86_64" > /dev/null 2>&1
echo no | avdmanager create avd -n jg -k "system-images;android-30;google_apis;x86_64" -d pixel_5 --force
echo "=== 3. emulator ==="
nohup emulator -avd jg -no-window -no-audio -no-boot-anim -no-snapshot \
  -gpu swiftshader_indirect -accel on -memory 4096 -cores 4 \
  > /var/log/emu.log 2>&1 &
adb wait-for-device
for i in $(seq 1 180); do
  b=$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  [ "$b" = "1" ] && { echo "BOOTED at $i"; break; }
  sleep 5
done
adb root; sleep 5
adb shell getprop ro.product.cpu.abilist
echo "=== 4. frida ==="
cd /opt
wget -q https://github.com/frida/frida/releases/download/16.5.9/frida-server-16.5.9-android-x86_64.xz
unxz -f frida-server-16.5.9-android-x86_64.xz
adb push frida-server-16.5.9-android-x86_64 /data/local/tmp/frida-server
adb shell chmod 755 /data/local/tmp/frida-server
adb shell "nohup /data/local/tmp/frida-server >/dev/null 2>&1 &"
sleep 5
echo "=== 5. apk ==="
wget -q https://raw.githubusercontent.com/cmrpcmr1-boop/uncompress-unpack/main/target.apk -O /opt/target.apk
adb install -r -g /opt/target.apk
echo "=== 6. hook + dump ==="
pip3 install -q frida==16.5.9 frida-tools frida-dexdump
cat > /opt/hook.js <<'JS'
Java.perform(function () {
  try {
    var Build = Java.use('android.os.Build');
    Build.SUPPORTED_ABIS.value = ['arm64-v8a', 'armeabi-v7a'];
    Build.CPU_ABI.value = 'arm64-v8a';
    Build.CPU_ABI2.value = 'armeabi-v7a';
    console.log('[hook] ABI spoofed');
  } catch (e) { console.log('[hook] err ' + e); }
});
JS
nohup frida -U -f com.cjtec.uncompress -l /opt/hook.js --no-pause > /var/log/hook.log 2>&1 &
sleep 25
frida-ps -U | head -40
frida-dexdump -U -n com.cjtec.uncompress -d -o /opt/dump
zip -qr /opt/dump.zip /opt/dump 2>/dev/null
ls -lh /opt/dump/ 2>/dev/null | head -20
echo "=== DONE ==="
