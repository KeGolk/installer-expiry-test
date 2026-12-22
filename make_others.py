#!/usr/bin/env python3
"""Makes the broken, wrong and self-signed files for others.sh.

Takes src/attached.pkg, src/not-attached.pkg and src/unsigned.pkg and writes everything to pkgs/.
Only bytes are changed. Nothing is run or installed.
"""
import base64
import hashlib
import re
import struct
import subprocess
import tempfile
import zipfile
import zlib
from pathlib import Path


def parts(data):
    """The header, the packed list of contents and everything after it."""
    size, _, packed = struct.unpack('>HHQ', data[4:16])
    return data[:size], data[size:size + packed], data[size + packed:]


def flip(data, at):
    """The same file with one byte changed."""
    copy = bytearray(data)
    copy[at] ^= 0xFF
    return bytes(copy)


def signature(data, style):
    """Where the signature of this style lies: RSA is the older kind, CMS the newer one with the time stamp."""
    head, packed, _ = parts(data)
    toc = zlib.decompress(packed).decode()
    offset, size = map(int, re.search(rf'<(?:x-)?signature style="{style}">\s*<offset>(\d+)</offset>\s*<size>(\d+)</size>', toc).groups())
    start = len(head) + len(packed) + offset
    return start, data[start:start + size]


def sign(data, name):
    """Signs an unsigned package with a certificate made here, the way an installer is signed."""
    head, packed, heap = parts(data)
    toc = zlib.decompress(packed).decode()
    size = int(re.search(r'<checksum style="\w+">\s*<offset>0</offset>\s*<size>(\d+)</size>', toc).group(1))
    with tempfile.TemporaryDirectory() as folder:
        key, cert = f'{folder}/key', f'{folder}/cert'
        subprocess.run(['/usr/bin/openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '365', '-subj', f'/CN={name}',
                        '-keyout', key, '-out', cert, '-outform', 'DER'], check=True, capture_output=True)
        text = base64.b64encode(Path(cert).read_bytes()).decode()
        # The signature sits right after the checksum, so every file in the package moves by its length.
        toc = re.sub(r'<offset>(\d+)</offset>', lambda m: f'<offset>{int(m.group(1)) + (256 if int(m.group(1)) else 0)}</offset>', toc)
        toc = toc.replace('</checksum>', f'''</checksum>
  <signature style="RSA">
   <offset>{size}</offset>
   <size>256</size>
   <KeyInfo xmlns="http://www.w3.org/2000/09/xmldsig#"><X509Data><X509Certificate>{text}</X509Certificate></X509Data></KeyInfo>
  </signature>''', 1)
        packed = zlib.compress(toc.encode(), 9)
        kind = {20: 'sha1', 32: 'sha256'}[size]
        checksum = hashlib.new(kind, packed).digest()
        signature = subprocess.run(['/usr/bin/openssl', 'pkeyutl', '-sign', '-inkey', key, '-pkeyopt', f'digest:{kind}'],
                                   input=checksum, check=True, capture_output=True).stdout
    return head[:8] + struct.pack('>QQ', len(packed), len(toc.encode())) + head[24:] + packed + checksum + signature + heap[size:]


if __name__ == '__main__':
    src, out = Path('src'), Path('pkgs')
    out.mkdir(exist_ok=True)
    good, other, unsigned = ((src / f'{name}.pkg').read_bytes() for name in ('attached', 'not-attached', 'unsigned'))
    head, packed, _ = parts(good)
    older, _ = signature(good, 'RSA')
    newer, box = signature(good, 'CMS')
    maker, stamp = [m.end() for m in re.finditer(rb'\x04\x82\x01\x00', box)]  # the two numbers of 256 bytes: the maker's signature and Apple's on the time stamp
    ticket = good[-16 - struct.unpack('<I', good[-8:-4])[0] - 16:]
    made = {
        'self-made': sign(unsigned, 'Example Software'),
        'changed-inside': flip(good, len(good) // 2),
        'changed-inside-2': flip(other, len(other) // 2),
        'changed-list': flip(good, len(head) + len(packed) // 2),
        'half': good[:len(good) // 2],
        'stub': good[:2000],
        'changed-older-signature': flip(good, older + 100),
        'changed-newer-signature': flip(good, newer + maker + 100),
        'changed-time-stamp': flip(good, newer + stamp + 100),
        'ticket-of-another': other + ticket,
        'changed-ticket': flip(good, len(good) - 100),
        'web-page': b'<!DOCTYPE html>\n<html><head><title>Download</title></head><body><p>Your download starts soon.</p></body></html>\n',
        'empty': b'',
    }
    if (src / 'xquartz.pkg').exists():
        asks = (src / 'xquartz.pkg').read_bytes()
        made['changed-xquartz'] = flip(asks, len(asks) // 2)
    for name, data in made.items():
        (out / f'{name}.pkg').write_bytes(data)
    with zipfile.ZipFile(out / 'zip.pkg', 'w', zipfile.ZIP_DEFLATED) as z:
        z.write(src / 'unsigned.pkg', 'unsigned.pkg')
    for path in src.glob('*.pkg'):
        (out / path.name).write_bytes(path.read_bytes())
