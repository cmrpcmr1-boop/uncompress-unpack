#!/bin/bash
# GCE 启动脚本：开机自动脱壳，产物落在 /content/dump.zip
exec > /var/log/unpack.log 2>&1
set -x
export DEBIAN_FRONTEND=noninteractive

mkdir -p /content
chmod 666 /dev/kvm || { echo "FATAL: no /dev/kvm"; exit 1; }
ls -l /dev/kvm

apt-get update -qq
apt-get install -y -qq wget unzip zip openjdk-11-jdk-headless \
  libx11-6 libpulse0 libgl1 libnss3

cd /content
wget -q https://raw.githubusercontent.com/cmrpcmr1-boop/uncompress-unpack/main/target.apk -O target.apk
wget -q https://raw.githubusercontent.com/cmrpcmr1-boop/uncompress-unpack/main/colab_unpack.sh -O u.sh
chmod +x u.sh
bash u.sh /content/target.apk
echo "=== DONE rc=$? ==="
ls -lh /content/dump.zip 2>/dev/null || echo "no dump.zip"
touch /content/READY
