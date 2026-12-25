"""plain MD4 (RFC 1320), for NTLM = MD4 of a password in UTF-16LE."""
import struct
def _lr(x, n): return ((x << n) | (x >> (32 - n))) & 0xffffffff
def md4(msg):
    a, b, c, d = 0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476
    ml = len(msg) * 8; msg += b'\x80'; msg += b'\x00' * ((56 - len(msg)) % 64); msg += struct.pack('<Q', ml)
    for off in range(0, len(msg), 64):
        X = struct.unpack('<16I', msg[off:off + 64]); A, B, C, D = a, b, c, d
        F = lambda x, y, z: (x & y) | (~x & z); G = lambda x, y, z: (x & y) | (x & z) | (y & z); H = lambda x, y, z: x ^ y ^ z
        for i in range(16):
            k = i; s = (3, 7, 11, 19)[i % 4]; A, B, C, D = D, (_lr((A + F(B, C, D) + X[k]) & 0xffffffff, s)), B, C
        for i in range(16):
            k = (i % 4) * 4 + i // 4; s = (3, 5, 9, 13)[i % 4]; A, B, C, D = D, (_lr((A + G(B, C, D) + X[k] + 0x5a827999) & 0xffffffff, s)), B, C
        for i in range(16):
            k = (0, 8, 4, 12, 2, 10, 6, 14, 1, 9, 5, 13, 3, 11, 7, 15)[i]; s = (3, 9, 11, 15)[i % 4]; A, B, C, D = D, (_lr((A + H(B, C, D) + X[k] + 0x6ed9eba1) & 0xffffffff, s)), B, C
        a = (a + A) & 0xffffffff; b = (b + B) & 0xffffffff; c = (c + C) & 0xffffffff; d = (d + D) & 0xffffffff
    return struct.pack('<4I', a, b, c, d)
if __name__ == '__main__':
    import binascii; assert binascii.hexlify(md4(b'')) == b'31d6cfe0d16ae931b73c59d7e0c089c0'
    assert binascii.hexlify(md4('password'.encode('utf-16-le'))) == b'8846f7eaee8fb117ad06bdd830b7586c'  # NTLM of "password"
    print('MD4 self-test ok; NTLM(password) =', binascii.hexlify(md4('password'.encode('utf-16-le'))).decode())
