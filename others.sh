#!/bin/bash
# What does a Mac say about an installer that is broken, unsigned, or unknown to Apple?
# Fetches or makes one file of every kind, opens each the way a double-click does and writes down the words.
# Usage: ./others.sh answer|no-answer [today|2027-02-02] [NAME...]
# no-answer: the Mac cannot reach the server that knows what Apple has checked. Without names it takes every file.
set -u
cd "$(dirname "$0")" || exit 1
. ./common.sh
ask=${1:?answer or no-answer}
day=${2:-today}
shift; shift
wanted=" $* "

mkdir -p src pkgs out empty
while IFS=$'\t' read -r name _ url <&3; do
  [[ $wanted == '  ' || $wanted == *" $name "* ]] || case $name in attached | not-attached) ;; *) continue ;; esac
  case $url in https:*) curl -fsSL --retry 2 --max-time 400 -o "src/$name.pkg" "$url" </dev/null || echo "could not fetch $name" ;; esac
done 3< others.tsv
pkgbuild --root empty --identifier test.unsigned --version 1 src/unsigned.pkg >/dev/null
# own NAME WHAT-IT-SAYS [TITLE] [FOLDER] makes a package of our own that needs something from the Mac or checks something first.
mkdir -p check texts german/de.lproj english/en.lproj
page='<html><body><h1>Hello</h1><p>This is <b>our</b> text.</p></body></html>'
echo "$page" > texts/page.txt
echo "$page" > texts/page
echo "$page" > german/de.lproj/page.html
echo '"PAPER_BOAT_TITLE" = "Papierboot";' > german/de.lproj/Localizable.strings
cp -R german/de.lproj english/
echo '"PAPER_BOAT_TITLE" = "Paper Boat";' > english/en.lproj/Localizable.strings
printf '#!/bin/sh\nexit 0\n' > check/check.sh
chmod +x check/check.sh
own() {
  local title="<title>${3-$1}</title>"
  [ "$1" = no-title ] && title=
  printf '%s' '<installer-gui-script minSpecVersion="2">'"$title$2"'<choices-outline><line choice="all"/></choices-outline><choice id="all"><pkg-ref id="test.unsigned"/></choice><pkg-ref id="test.unsigned">unsigned.pkg</pkg-ref></installer-gui-script>' > "$1.xml"
  productbuild --distribution "$1.xml" --resources "${4-texts}" --scripts check --package-path src "src/$1.pkg" >/dev/null
}
own needs-newer '<allowed-os-versions><os-version min="99.0"/></allowed-os-versions>'
own own-check '<installation-check script="check()"/><script>function check() { return true }</script>'
own own-check-fails '<installation-check script="check()"/><script>function check() { my.result.title = "No printer"; my.result.message = "This needs a printer."; my.result.type = "Fatal"; return false }</script>'
own runs-program '<options customize="never" allow-external-scripts="yes"/><installation-check script="check()"/><script>function check() { system.run("check.sh"); return true }</script>'
own runs-program-unasked '<options customize="never"/><installation-check script="check()"/><script>function check() { system.run("check.sh"); return true }</script>'
own may-run-program '<options customize="never" allow-external-scripts="yes"/>'
own no-title ''
own welcome-as-text '<welcome file="page.txt"/>'
own welcome-no-ending '<welcome file="page"/>'
own welcome-as-page '<welcome file="page.txt" mime-type="text/html"/>'
own asks-not-required '<options customize="never" allow-external-scripts="yes" require-scripts="false"/>'
own asks-1 '<options customize="never" allow-external-scripts="1"/>'
own asks-YES '<options customize="never" allow-external-scripts="YES"/>'
own asks-no '<options customize="never" allow-external-scripts="no"/>'
own scripts-required '<options customize="never" require-scripts="true"/><installation-check script="check()"/><script>function check() { return true }</script>'
own title-as-key '' PAPER_BOAT_TITLE
own title-in-english '' PAPER_BOAT_TITLE english
own title-in-german '<welcome file="page.html"/>' PAPER_BOAT_TITLE german
cp src/unsigned.pkg src/one-part-only.pkg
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
echo "Clock: $day" >> out/mac.txt
cat out/mac.txt
# On this borrowed Mac nobody can type a password, so the click on Install goes on without one.
sudo security authorizationdb write system.install.software allow 2>/dev/null

while IFS=$'\t' read -r name _ _ <&3; do
  f="pkgs/$name.pkg"
  [ -f "$f" ] && [[ $wanted == '  ' || $wanted == *" $name "* || $name == attached || $name == unsigned ]] || continue
  # Our own packages are not signed. Without the mark of a download the Mac does not mind, and Installer goes on to what they ask for.
  case $name in needs-newer | own-check* | runs-program* | may-run-program | no-title | welcome-* | one-part-only | asks-* | scripts-required | title-*) ;; *) false ;; esac || xattr -w com.apple.quarantine "0083;$(printf %x "$(date +%s)");Safari;$(uuidgen)" "$f"
  go_to "$day"
  open -F "$f" 2> "out/$name.txt" &  # waits until somebody closes a warning, so it must not hold up the rest
  limit 90 ./words 60 com.apple.installer com.apple.coreservices.uiagent >> "out/$name.txt" 2>&1 </dev/null
  case $name in attached | changed-inside* | changed-newer-signature | changed-time-stamp)
    osascript -e 'tell application "System Events" to tell process "Installer" to click button "Install" of window 1' >/dev/null 2>> "out/$name.txt" && sleep 25
    { echo; echo "After a click on Install:"; limit 30 ./words 5 com.apple.installer com.apple.coreservices.uiagent com.apple.SecurityAgent; } >> "out/$name.txt" 2>&1 </dev/null ;;
  esac
  case $name in runs-program* | may-run-program | asks-* | xquartz | changed-xquartz)
    { echo; echo "After a click on Allow:"
      osascript -e 'tell application "System Events" to tell process "Installer" to click button "Allow" of sheet 1 of window 1' && sleep 3
      limit 30 ./words 5 com.apple.installer com.apple.coreservices.uiagent; } >> "out/$name.txt" 2>&1 </dev/null ;;
  esac
  killall -9 Installer CoreServicesUIAgent open 2>/dev/null
  back_to_now "$day"
  sleep 2
  # Asked after the double-click, so that the Mac has no answer in store when the file is opened.
  { echo; echo "\$ spctl -a -vv -t install"; limit 60 spctl -a -vv -t install "$f"
    echo "\$ pkgutil --check-signature"; limit 60 pkgutil --check-signature "$f"
    echo "\$ stapler validate"; limit 60 xcrun stapler validate "$f"
    echo "\$ ticket.py"; limit 30 python3 ticket.py "$f"
    case $name in changed* | half | stub | web-page | zip | empty) echo "\$ installer"; limit 120 sudo installer -pkg "$f" -target / ;; esac
  } >> "out/$name.txt" 2>&1 </dev/null
  echo "$(date -u +%H:%M:%S) $name done"
  sleep 1
done 3< others.tsv
