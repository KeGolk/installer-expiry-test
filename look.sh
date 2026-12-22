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
for f in pkgs/*.pkg; do
  name=$(basename "$f" .pkg)
  go_to "$day"
  open "$f" 2> "out/$name.txt"
  code=$?
  echo "Clock: $(date -u +%Y-%m-%d), open ended with code $code" >> "out/$name.txt"
  limit 60 ./words 25 com.apple.installer com.apple.coreservices.uiagent >> "out/$name.txt" 2>&1
  killall Installer CoreServicesUIAgent 2>/dev/null
  back_to_now "$day"
  sleep 2
done
sw_vers -productVersion > out/macos.txt
tail -n +1 out/*.txt
