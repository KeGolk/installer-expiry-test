#!/usr/bin/env python3
"""Asks Apple's ticket server what it knows about an installer. Usage: ticket.py FILE

A ticket is Apple's proof that it has checked a file. Only a checksum goes to Apple, the file stays here.
"""
import base64
import hashlib
import json
import struct
import sys
import time
import urllib.request

SERVER = 'https://api.apple-cloudkit.com/database/1/com.apple.gk.ticket-delivery/production/public/records/lookup'

with open(sys.argv[1], 'rb') as f:
    head = f.read(28)
    if head[:4] != b'xar!':
        sys.exit('not an installer')
    size, _, length = struct.unpack('>HHQ', head[4:16])
    f.seek(size)
    checksum = hashlib.sha1(f.read(length)).hexdigest()
print(f'checksum of the list of contents: {checksum}')
body = json.dumps({'records': [{'recordName': f'2/1/{checksum}'}]}).encode()
try:
    with urllib.request.urlopen(urllib.request.Request(SERVER, body, {'Content-Type': 'application/json'}), timeout=20) as answer:
        record = json.load(answer)['records'][0]
except OSError as error:
    sys.exit(f'no answer: {error}')
if 'fields' not in record:
    sys.exit(f"Apple says: {record.get('serverErrorCode')}")
ticket = base64.b64decode(record['fields']['signedTicket']['value'])
start = 16 + struct.unpack('<I', ticket[8:12])[0]
version, _, count, flags, made = struct.unpack('<HHIII', ticket[start + 4:start + 20])
print(f"Apple has a ticket: version {version}, flags {flags}, {count} checksums, made {time.strftime('%Y-%m-%d', time.gmtime(made))}")
