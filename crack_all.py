#!/usr/bin/env python3
"""离线穷举：从 classes.dex 的加密 payload 直接还原明文 dex。
不依赖 Android 环境、不依赖 KVM，纯 CPU。"""
import zipfile, hashlib, os, sys, struct, binascii

APK = os.environ.get('APK', '/content/target.apk')
OUT = os.environ.get('OUT', '/content/offline_out')
os.makedirs(OUT, exist_ok=True)
REPORT = []

def log(s=''):
    print(s, flush=True)
    REPORT.append(str(s))

if not os.path.exists(APK):
    log('downloading apk...')
    os.system('wget -q https://raw.githubusercontent.com/cmrpcmr1-boop/uncompress-unpack/main/target.apk -O %s' % APK)

z = zipfile.ZipFile(APK)
data = z.read('classes.dex')
log('classes.dex size = %d' % len(data))
log('header = %s' % data[:8].hex())

PAYLOAD_OFF = 20228
payload = data[PAYLOAD_OFF:]
log('payload size = %d' % len(payload))
log('payload head = %s' % payload[:32].hex())

def ok(b):
    return (b[:4] == b'dex\n' or b[:8] == b'dex\n035\x00' or
            b[:4] == b'PK\x03\x04' or b[:4] == b'\x7fELF' or
            b[:2] == b'\x1f\x8b' or b[:3] == b'\x00\x00\x00')

def rc4(key, buf):
    S = list(range(256)); j = 0
    for i in range(256):
        j = (j + S[i] + key[i % len(key)]) & 0xff
        S[i], S[j] = S[j], S[i]
    i = j = 0; out = bytearray()
    for b in buf:
        i = (i + 1) & 0xff
        j = (j + S[i]) & 0xff
        S[i], S[j] = S[j], S[i]
        out.append(b ^ S[(S[i] + S[j]) & 0xff])
    return bytes(out)

bases = [b'RMUTGF_KEY', b'AeSm8V', b'getAppkey', b'makekey', b'libjiagu_vip',
         b'libjiagu_vip_enc.so', b'jiagu', b'360jiagu', b'com.cjtec.uncompress',
         b'com/stub/StubApp', b'StubApp', b'rmutgf_key', b'RMUTGF', b'key',
         b'dex', b'360', b'qihoo', b'com.qihoo', b'libjiagu.so', b'libjiagu_a64.so',
         b'4.8.2', b'112', b'com.cjtec.uncompress112', b'com.cjtec.uncompress4.8.2']
keys = list(bases)
for b in list(bases):
    keys += [hashlib.md5(b).digest(), hashlib.md5(b).hexdigest().encode(),
             hashlib.sha1(b).digest()[:16], hashlib.sha256(b).digest()[:16],
             hashlib.sha256(b).digest()[:32], hashlib.sha256(b).digest()]

hits = 0
log('--- RC4 ---')
for k in keys:
    if not k: continue
    try:
        o = rc4(k, payload[:0x2000])
        if ok(o):
            hits += 1
            name = os.path.join(OUT, 'rc4_%s.dex' % k[:10].hex())
            open(name, 'wb').write(rc4(k, payload))
            log('[HIT rc4] %r -> %s head=%s' % (k, name, o[:8].hex()))
    except Exception as e:
        pass
log('rc4 hits = %d' % hits)

log('--- AES ---')
try:
    from Crypto.Cipher import AES
    k16 = [k for k in keys if len(k) in (16, 24, 32)]
    log('candidate aes keys: %d' % len(k16))
    ivs = [b'\x00'*16, b'\x01'*16, b'0123456789abcdef', b'1234567890123456']
    ah = 0
    for k in k16:
        for mode, name in ((AES.MODE_ECB, 'ECB'), (AES.MODE_CBC, 'CBC')):
            for iv in (ivs if mode == AES.MODE_CBC else [None]):
                try:
                    c = AES.new(k, mode, iv) if iv else AES.new(k, mode)
                    o = c.decrypt(payload[:0x400])
                    if ok(o):
                        ah += 1
                        fn = os.path.join(OUT, 'aes_%s_%s.bin' % (name, k[:8].hex()))
                        open(fn, 'wb').write(c.decrypt(payload))
                        log('[HIT aes-%s] %r -> %s head=%s' % (name, k, fn, o[:8].hex()))
                except Exception:
                    pass
    log('aes hits = %d' % ah)
except ImportError:
    log('pycryptodome not available')

log('--- XOR ---')
xh = 0
for x in range(1, 256):
    o = bytes(b ^ x for b in payload[:8])
    if o[:4] == b'dex\n':
        xh += 1
        log('[HIT xor] %s' % hex(x))
log('xor hits = %d' % xh)

log('--- scan embedded ---')
for magic, tag in ((b'dex\n035', 'dex'), (b'PK\x03\x04', 'zip'), (b'\x7fELF', 'elf')):
    p = 0; n = 0
    while True:
        p = payload.find(magic, p)
        if p < 0: break
        n += 1
        log('  %s at 0x%x' % (tag, p))
        if n == 1:
            open(os.path.join(OUT, 'embedded_%s.bin' % tag), 'wb').write(payload[p:p+0x400000])
        p += 1
    log('  %s count = %d' % (tag, n))

with open(os.path.join(OUT, 'report.txt'), 'w') as f:
    f.write('\n'.join(REPORT))
log('')
log('REPORT -> %s/report.txt' % OUT)
log('files:')
for fn in sorted(os.listdir(OUT)):
    log('  %s  %d bytes' % (fn, os.path.getsize(os.path.join(OUT, fn))))
