#!/usr/bin/env python3
# 离线尝试：从 classes.dex 的加密 payload 里直接解出明文 dex
import zipfile, hashlib, os, sys, struct, itertools

APK = '/content/target.apk'
OUT = '/content/offline_out'
os.makedirs(OUT, exist_ok=True)

z = zipfile.ZipFile(APK)
data = z.read('classes.dex')
print('classes.dex size =', len(data))
print('header =', data[:8].hex())

# 已知：前 20228 字节是合法 dex 头/表，之后是加密 payload
PAYLOAD_OFF = 20228
payload = data[PAYLOAD_OFF:]
print('payload size =', len(payload), 'first16 =', payload[:16].hex())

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

def ok(b):
    return b[:4] == b'dex\n' or b[:8] == b'dex\n035\x00' or b[:4] == b'PK\x03\x04' or b[:4] == b'\x7fELF'

bases = [b'RMUTGF_KEY', b'AeSm8V', b'getAppkey', b'makekey',
         b'libjiagu_vip', b'libjiagu_vip_enc.so', b'jiagu', b'360jiagu',
         b'com.cjtec.uncompress', b'com/stub/StubApp', b'StubApp',
         b'rmutgf_key', b'RMUTGF', b'key', b'dex', b'360']
keys = list(bases)
for b in bases:
    keys += [hashlib.md5(b).digest(), hashlib.md5(b).hexdigest().encode(),
             hashlib.sha1(b).digest()[:16], hashlib.sha256(b).digest()[:16],
             hashlib.sha256(b).digest()[:32]]
hits = []
for k in keys:
    if not k: continue
    try:
        o = rc4(k, payload[:0x2000])
        if ok(o):
            hits.append(('rc4', k, o[:8].hex()))
            open(os.path.join(OUT, 'hit_rc4_%s.dex' % k[:12].hex()), 'wb').write(rc4(k, payload))
            print('[HIT] rc4 key=%r head=%s' % (k, o[:8].hex()))
    except Exception:
        pass

# 直接看 payload 里有没有内嵌 dex
idx = payload.find(b'dex\n035')
print('payload contains dex magic at', idx)
if idx >= 0:
    open(os.path.join(OUT, 'embedded.dex'), 'wb').write(payload[idx:idx+0x800000])
    print('  wrote embedded.dex')

# 单字节 XOR 回扫
for x in range(1, 256):
    o = bytes(b ^ x for b in payload[:8])
    if o[:4] == b'dex\n':
        print('[HIT] xor', hex(x)); break

print('hits =', len(hits))
print('done')
