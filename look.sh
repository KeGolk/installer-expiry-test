#!/bin/bash
# Opens every installer the way a double-click does and writes down the words on the screen.
# Usage: ./look.sh today | 2027-02-02 | 2027-04-06
set -u
cd "$(dirname "$0")" || exit 1
. ./common.sh
day=${1:?a date or today}

swiftc -O words.swift -o words || exit 1
fetch_all
rm -f pkgs/not-a-package.pkg
sw_vers -productVersion > out/macos.txt
for f in pkgs/*.pkg; do
  name=$(basename "$f" .pkg)
  echo "Ticket attached: $(limit 60 xcrun stapler validate "$f" >/dev/null 2>&1 && echo yes || echo no)" > "out/$name.txt"
  go_to "$day"
  echo "Clock: $(date -u +%Y-%m-%d)" >> "out/$name.txt"
  open -F "$f" 2>> "out/$name.txt" &  # waits until somebody closes a warning, so it must not hold up the rest
  limit 90 ./words 60 com.apple.installer com.apple.coreservices.uiagent >> "out/$name.txt" 2>&1
  killall -9 Installer CoreServicesUIAgent open 2>/dev/null
  back_to_now "$day"
  echo "$(date -u +%H:%M:%S) $name done"
  sleep 1
done
tail -n +1 out/*.txt
