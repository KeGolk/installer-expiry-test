#!/bin/bash
# What does a Mac say about an installer that is broken, unsigned, or unknown to Apple?
# Fetches or makes one file of every kind, opens each the way a double-click does and writes down the words.
# Usage: ./others.sh answer | no-answer      no-answer: the Mac cannot reach the server that knows what Apple has checked
set -u
cd "$(dirname "$0")" || exit 1
. ./common.sh
ask=${1:?answer or no-answer}

mkdir -p src pkgs out empty
while IFS=$'\t' read -r name _ url <&3; do
  case $url in https:*) curl -fsSL --retry 2 --max-time 400 -o "src/$name.pkg" "$url" </dev/null || echo "could not fetch $name" ;; esac
done 3< others.tsv
pkgbuild --root empty --identifier test.unsigned --version 1 src/unsigned.pkg >/dev/null
python3 make_others.py || exit 1
swiftc -O words.swift -o words || exit 1

{ echo "macOS $(sw_vers -productVersion), $(uname -m)"
  echo "Rosetta: $(arch -x86_64 /usr/bin/true 2>/dev/null && echo installed || echo not installed)"
  echo "Gatekeeper: $(spctl --status 2>&1)"; } > out/mac.txt
if [ "$ask" = no-answer ]; then
  printf '127.0.0.1 api.apple-cloudkit.com\n::1 api.apple-cloudkit.com\n' | sudo tee -a /etc/hosts >/dev/null
  sudo dscacheutil -flushcache
  sudo killall -HUP mDNSResponder
fi
echo "Apple's ticket server: $(curl -s -o /dev/null --max-time 10 https://api.apple-cloudkit.com/ && echo answers || echo 'does not answer')" >> out/mac.txt
cat out/mac.txt

while IFS=$'\t' read -r name _ _ <&3; do
  f="pkgs/$name.pkg"
  [ -f "$f" ] || continue
  xattr -w com.apple.quarantine "0083;$(printf %x "$(date +%s)");Safari;$(uuidgen)" "$f"
  open -F "$f" 2> "out/$name.txt" &  # waits until somebody closes a warning, so it must not hold up the rest
  limit 90 ./words 60 com.apple.installer com.apple.coreservices.uiagent >> "out/$name.txt" 2>&1 </dev/null
  killall -9 Installer CoreServicesUIAgent open 2>/dev/null
  # Asked after the double-click, so that the Mac has no answer in store when the file is opened.
  { echo; echo "\$ spctl -a -vv -t install"; limit 60 spctl -a -vv -t install "$f"
    echo "\$ pkgutil --check-signature"; limit 60 pkgutil --check-signature "$f"
    echo "\$ stapler validate"; limit 60 xcrun stapler validate "$f"
    case $name in changed* | half | stub | web-page | zip | empty) echo "\$ installer"; limit 120 sudo installer -pkg "$f" -target / ;; esac
  } >> "out/$name.txt" 2>&1 </dev/null
  echo "$(date -u +%H:%M:%S) $name done"
  sleep 1
done 3< others.tsv
