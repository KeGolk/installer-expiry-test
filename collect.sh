#!/bin/bash
# Asks macOS about every installer, installs it from the command line and writes results.tsv.
# Usage: ./collect.sh today | 2027-02-02 | 2027-04-06
set -u
cd "$(dirname "$0")" || exit 1
. ./common.sh
day=${1:?a date or today}

one_line() { tr '\t\r\n' '   ' | sed 's/  */ /g; s/^ //; s/ $//'; }

check() { # NAME KIND
  local f="pkgs/$1.pkg" stapled before after facts sig stamp ends gate code said
  if [ ! -s "$f" ]; then
    printf '%s\t%s\t-\t-\t-\t-\t-\tnot fetched\tnot fetched\t-\tnot fetched\n' "$1" "$2" >> results.tsv
    return
  fi
  if xcrun stapler validate "$f" >/dev/null 2>&1; then stapled=yes; else stapled=no; fi
  # The clock is only wrong while this one file is checked.
  go_to "$day"
  before=$(date -u +%Y-%m-%dT%H:%MZ)
  facts=$(pkgutil --check-signature "$f" 2>&1)
  sig=$(sed -n 's/^ *Status: //p' <<< "$facts" | head -1)
  stamp=$(sed -n 's/^ *Signed with a trusted timestamp on: \([0-9-]*\).*/\1/p' <<< "$facts" | head -1)
  # The first end date is the maker's own certificate, the second is the authority above it.
  ends=$(sed -n 's/^ *Expires: \([0-9-]*\).*/\1/p' <<< "$facts" | head -2 | paste -sd ' ' -)
  gate=$(limit 60 spctl -a -vv -t install "$f" 2>&1 </dev/null | sed "s#^$f: ##; /^origin=/d; s/^source=//" | one_line)
  limit 300 sudo installer -pkg "$f" -target / > "out/$1.txt" 2>&1 </dev/null
  code=$?
  after=$(date -u +%Y-%m-%dT%H:%MZ)
  back_to_now "$day"
  said=$(grep -v '^ *$' "out/$1.txt" | tail -2 | one_line | cut -c1-220)
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$stapled" "${stamp:-no}" "${ends:-none}" \
    "$before" "$after" "${sig:-none}" "${gate:-no answer}" "$code" "$said" >> results.tsv
}

fetch_all
printf 'name\tkind\tstapled\ttime_stamp\tends\tclock_before\tclock_after\tpkgutil\tspctl\tinstaller_code\tinstaller_said\n' > results.tsv
while IFS=$'\t' read -r name kind url <&3; do
  [ "$name" = name ] && continue
  check "$name" "$kind"
done 3< installers.tsv
check unsigned unsigned
check not-a-package not-a-package
sw_vers -productVersion > out/macos.txt
cat results.tsv
