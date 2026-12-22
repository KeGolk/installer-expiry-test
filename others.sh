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
# part NAME FOLDER [WHAT-COMES-AFTER] makes a single part that puts one small file into FOLDER.
mkdir -p stuff steps/Hello.bundle/Contents/MacOS
echo hello > stuff/hello.txt
part() {
  pkgbuild --root stuff --identifier "test.$1" --version 1 --install-location "$2" "src/$1.pkg" >/dev/null
  [ -n "${3-}" ] || return 0
  rm -rf opened && pkgutil --expand "src/$1.pkg" opened && sed -i '' "s/<pkg-info /<pkg-info postinstall-action=\"$3\" /; s/postinstall-action=\"$3\" \(.*\) postinstall-action=\"none\"/postinstall-action=\"$3\" \1/" opened/PackageInfo && pkgutil --flatten opened "src/$1.pkg"
}
# after NAME WHAT: the installer with this part. holding NAME PART: the same, and says nothing about it.
holding() {
  printf '%s' '<installer-gui-script minSpecVersion="2"><title>'"$1"'</title>'"${4-}"'<choices-outline><line choice="all"/></choices-outline><choice id="all"><pkg-ref id="'"$2"'"/></choice><pkg-ref id="'"$2"'"'"${3-}"'>'"$2"'.pkg</pkg-ref></installer-gui-script>' > "$1.xml"
  productbuild --distribution "$1.xml" --package-path src "src/$1.pkg" >/dev/null
}
# under NAME PATH... makes a single part for / with these files in it. A path that ends in / is an empty folder.
under() {
  local name=$1 p
  shift
  rm -rf "under-$name"
  for p; do
    case $p in
      */) mkdir -p "under-$name/$p" ;;
      *) mkdir -p "under-$name/$(dirname "$p")" && echo hello > "under-$name/$p" ;;
    esac
  done
  pkgbuild --root "under-$name" --identifier "test.$name" --version 1 --install-location / "src/$name.pkg" >/dev/null
}
under system-files-4 usr/bin/paper-boat.txt
under system-files-5 paper-boat.txt
under system-files-6 usr/share/paper-boat/
under system-files-7 etc/paper-boat.txt
under system-files-8 'Paper Boat/paper-boat.txt'
under system-files-9 usr/bin/
under free-folders Applications/paper-boat.txt Library/paper-boat.txt usr/local/bin/paper-boat.txt opt/paper-boat.txt private/etc/paper-boat.txt
part restart-part-only /tmp/never restart
part system-files /usr/bin
part a-driver /System/Library/Extensions
part a-tool /usr/local/bin
holding restart unsigned ' onConclusion="RequireRestart"'
holding logout unsigned ' onConclusion="RequireLogout"'
holding shutdown unsigned ' onConclusion="RequireShutdown"'
holding restart-in-part restart-part-only
holding system-files-2 a-driver
holding system-files-3 a-tool
own too-new '<allowed-os-versions><os-version before="10.16"/></allowed-os-versions>'
own too-new-2 '<volume-check><allowed-os-versions><os-version before="12"/></allowed-os-versions></volume-check>'
own too-new-3 '<volume-check><allowed-os-versions><os-version min="10.9" before="12"/></allowed-os-versions></volume-check>'
own too-new-4 '<volume-check><allowed-os-versions><os-version min="10.9" before="10.10"/><os-version min="10.11" before="10.16"/></allowed-os-versions></volume-check>'
own not-on-27 '<volume-check><allowed-os-versions><os-version min="10.13" before="27"/></allowed-os-versions></volume-check>'
own needs-26 '<volume-check><allowed-os-versions><os-version min="26.0"/></allowed-os-versions></volume-check>'
own needs-26-1 '<volume-check><allowed-os-versions><os-version min="26.1"/><os-version min="11.0" before="11.1"/></allowed-os-versions></volume-check>' # productbuild writes both lines when somebody asks for 26.1
own only-26 '<volume-check><allowed-os-versions><os-version min="26" before="27"/></allowed-os-versions></volume-check>'
own not-on-26 '<volume-check><allowed-os-versions><os-version min="10.13" before="26"/><os-version min="27"/></allowed-os-versions></volume-check>'
holding limit-and-files system-files '' '<volume-check><allowed-os-versions><os-version min="10.13" before="27"/></allowed-os-versions></volume-check>'
# placed NAME PART FOLDER: the installer with this part, and its own settings send the part to FOLDER.
placed() {
  holding "$1" "$2"
  sed -i '' "s|<choice id=\"all\">|<choice id=\"all\" customLocation=\"$3\">|" "$1.xml"
  productbuild --distribution "$1.xml" --package-path src "src/$1.pkg" >/dev/null
}
placed own-place a-tool /usr/bin
placed own-place-2 system-files /usr/local/bin
# with_old NAME PART [CHOICE] [REFERENCE]: an installer of two parts. The second one is for old Macs and switched off on new ones, in the choice or in the reference.
with_old() {
  printf '%s' '<installer-gui-script minSpecVersion="2"><title>'"$1"'</title><options customize="never"/><choices-outline><line choice="new"/><line choice="old"/></choices-outline><choice id="new"><pkg-ref id="unsigned"/></choice><choice id="old" visible="false"'"${3-}"'><pkg-ref id="'"$2"'"/></choice><pkg-ref id="unsigned">unsigned.pkg</pkg-ref><pkg-ref id="'"$2"'"'"${4-}"'>'"$2"'.pkg</pkg-ref></installer-gui-script>' > "$1.xml"
  productbuild --distribution "$1.xml" --package-path src "src/$1.pkg" >/dev/null
}
before="system.compareVersions(system.version.ProductVersion, '10.15') &lt; 0"
with_old switched-off system-files '' " active=\"$before\""
with_old old-part-restarts a-tool " selected=\"$before\"" ' onConclusion="RequireRestart"'
under home-files 'Music/Paper Boat/paper-boat.txt' Documents/paper-boat.txt .config/paper-boat/paper-boat.txt
part an-app /Applications
holding home-only home-files '' '<domains enable_anywhere="false" enable_currentUserHome="true" enable_localSystem="false"/>'
holding three-places an-app '' '<domains enable_anywhere="true" enable_currentUserHome="true" enable_localSystem="true"/>' # electron-builder writes these
# needing NAME VERSION: a single part that needs this macOS, written the way pkgbuild --min-os-version does it.
needing() { rm -rf opened && pkgutil --expand "src/${3-an-app}.pkg" opened && sed -i '' "s/<pkg-info /<pkg-info minimumSystemVersion=\"$2\" /" opened/PackageInfo && pkgutil --flatten opened "src/$1.pkg"; }
needing part-needs-99 99.0
needing part-needs-26 26.0
holding product-needs-99 part-needs-99
with_old old-part-needs-99 part-needs-99 " selected=\"$before\""
limits() { echo '<volume-check><allowed-os-versions><os-version min="'"$1"'"'"${2:+ before=\"$2\"}"'/></allowed-os-versions></volume-check>'; }
holding three-places-files system-files '' '<domains enable_anywhere="true" enable_currentUserHome="true" enable_localSystem="true"/>'
holding three-places-needs-26 an-app '' '<domains enable_anywhere="true" enable_currentUserHome="true" enable_localSystem="true"/>'"$(limits 26.0)"
holding three-places-needs-99 an-app '' '<domains enable_anywhere="true" enable_currentUserHome="true" enable_localSystem="true"/>'"$(limits 99.0)"
holding three-places-too-new an-app '' '<domains enable_anywhere="true" enable_currentUserHome="true" enable_localSystem="true"/>'"$(limits 10.9 12)"
holding two-places an-app '' '<domains enable_anywhere="false" enable_currentUserHome="true" enable_localSystem="true"/>'
holding two-places-2 an-app '' '<domains enable_anywhere="true" enable_currentUserHome="false" enable_localSystem="true"/>'
holding other-disk an-app '' '<domains enable_anywhere="true" enable_currentUserHome="false" enable_localSystem="false"/>'
holding two-places-needs-99 an-app '' '<domains enable_anywhere="false" enable_currentUserHome="true" enable_localSystem="true"/>'"$(limits 99.0)"
holding two-places-2-needs-99 an-app '' '<domains enable_anywhere="true" enable_currentUserHome="false" enable_localSystem="true"/>'"$(limits 99.0)"
holding other-disk-needs-99 an-app '' '<domains enable_anywhere="true" enable_currentUserHome="false" enable_localSystem="false"/>'"$(limits 99.0)"
holding home-only-needs-99 home-files '' '<domains enable_anywhere="false" enable_currentUserHome="true" enable_localSystem="false"/>'"$(limits 99.0)"
holding three-places-list an-app '' '<domains enable_anywhere="true" enable_currentUserHome="true" enable_localSystem="true"/><options customize="always"/>'
holding says-home an-app '' '<domains enable_currentUserHome="true"/>'
holding says-system an-app '' '<domains enable_localSystem="true"/>'
holding says-anywhere an-app '' '<domains enable_anywhere="true"/>'
needing part-needs-99-files 99.0 system-files
with_old two-parts-needs-99 part-needs-99
holding says-system-needs-99 an-app '' '<domains enable_localSystem="true"/>'"$(limits 99.0)"
holding system-only an-app '' '<domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>'
holding system-only-needs-99 an-app '' '<domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>'"$(limits 99.0)"
holding root-only an-app '' '<options customize="never" rootVolumeOnly="true"/>'
holding root-only-needs-26 an-app '' '<options customize="never" rootVolumeOnly="true"/>'"$(limits 26.0)"
holding root-only-needs-99 an-app '' '<options customize="never" rootVolumeOnly="true"/>'"$(limits 99.0)"
holding root-only-too-new an-app '' '<options customize="never" rootVolumeOnly="true"/>'"$(limits 10.9 12)"
holding root-and-system an-app '' '<options customize="never" rootVolumeOnly="true"/><domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>' # electron-builder from 26.17 on, when only this one place is allowed
holding root-and-system-needs-99 an-app '' '<options customize="never" rootVolumeOnly="true"/><domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>'"$(limits 99.0)"
holding nothing-active an-app ' active="false"'
holding nothing-selected an-app
sed -i '' 's|<choice id="all">|<choice id="all" selected="false">|' nothing-selected.xml && productbuild --distribution nothing-selected.xml --package-path src src/nothing-selected.pkg >/dev/null
holding root-says an-app '' '<options customize="never" rootVolumeOnly="true"/><domains enable_localSystem="true"/>' # the program Packages writes it this way
holding root-says-needs-99 an-app '' '<options customize="never" rootVolumeOnly="true"/><domains enable_localSystem="true"/>'"$(limits 99.0)"
holding root-says-too-new an-app '' '<options customize="never" rootVolumeOnly="true"/><domains enable_localSystem="true"/>'"$(limits 10.9 12)"
holding root-two-places an-app '' '<options customize="never" rootVolumeOnly="true"/><domains enable_localSystem="true" enable_anywhere="true" enable_currentUserHome="false"/>' # Windows App says it this way
holding root-two-places-needs-99 an-app '' '<options customize="never" rootVolumeOnly="true"/><domains enable_localSystem="true" enable_anywhere="true" enable_currentUserHome="false"/>'"$(limits 99.0)"
holding two-places-3 an-app '' '<domains enable_anywhere="true" enable_currentUserHome="true" enable_localSystem="false"/>'
holding two-places-3-needs-99 an-app '' '<domains enable_anywhere="true" enable_currentUserHome="true" enable_localSystem="false"/>'"$(limits 99.0)"
holding says-nothing an-app '' '<domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="false"/>'
holding says-empty an-app '' '<domains/>'
holding says-home-needs-99 an-app '' '<domains enable_currentUserHome="true"/>'"$(limits 99.0)"
holding says-anywhere-needs-99 an-app '' '<domains enable_anywhere="true"/>'"$(limits 99.0)"
holding nothing-active-2 an-app ' active="false"' '<options customize="never"/>'
holding nothing-selected-2 an-app '' '<options customize="never"/>'
sed -i '' 's|<choice id="all">|<choice id="all" selected="false">|' nothing-selected-2.xml && productbuild --distribution nothing-selected-2.xml --package-path src src/nothing-selected-2.pkg >/dev/null
holding nothing-started an-app
sed -i '' 's|<choice id="all">|<choice id="all" start_selected="false">|' nothing-started.xml && productbuild --distribution nothing-started.xml --package-path src src/nothing-started.pkg >/dev/null
# choice NAME PART ATTRIBUTES [OPTIONS]: the installer with this part, and its choice has these attributes.
choice() {
  holding "$1" "$2" '' "${4-}"
  sed -i '' "s|<choice id=\"all\">|<choice id=\"all\" $3>|" "$1.xml"
  productbuild --distribution "$1.xml" --package-path src "src/$1.pkg" >/dev/null
}
choice nothing-started-2 an-app 'start_selected="false"' '<options customize="never"/>'
choice nothing-started-3 an-app 'start_selected="false" start_enabled="false"'
choice nothing-started-4 an-app 'start_selected="false"' '<options customize="always"/>'
choice nothing-selected-3 an-app 'selected="false"' '<options customize="always"/>'
choice nothing-selected-4 an-app 'selected="false"' '<domains enable_anywhere="true" enable_currentUserHome="true" enable_localSystem="true"/>'
choice part-needs-99-required part-needs-99 'start_selected="true" start_enabled="false"'
always="system.compareVersions(my.target.systemVersion.ProductVersion, '10.9') >= 0"
choice question an-app "selected=\"$always\"" '<options customize="never"/>'
choice question-no-scripts an-app "selected=\"$always\"" '<options customize="never" require-scripts="false"/>' # productbuild writes this word when it makes the description by itself
holding question-no-scripts-2 an-app " active=\"$always\"" '<options customize="never" require-scripts="false"/>'
holding nothing-named an-app
sed -i '' 's|>an-app.pkg<|>an-ap.pkg<|' nothing-named.xml && productbuild --distribution nothing-named.xml --package-path src src/nothing-named.pkg >/dev/null
holding nothing-listed an-app
sed -i '' 's|<choices-outline>.*</choices-outline>|<choices-outline/>|' nothing-listed.xml && productbuild --distribution nothing-listed.xml --package-path src src/nothing-listed.pkg >/dev/null
# inside NAME OUTER-PART ATTRIBUTES INNER-PART ATTRIBUTES: one choice inside another one, each with a part of its own.
inside() {
  printf '%s' '<installer-gui-script minSpecVersion="2"><title>'"$1"'</title><choices-outline><line choice="outer"><line choice="inner"/></line></choices-outline><choice id="outer" title="Outer"'"$3"'><pkg-ref id="'"$2"'"/></choice><choice id="inner" title="Inner"'"$5"'><pkg-ref id="'"$4"'"/></choice><pkg-ref id="'"$2"'">'"$2"'.pkg</pkg-ref><pkg-ref id="'"$4"'">'"$4"'.pkg</pkg-ref></installer-gui-script>' > "$1.xml"
  productbuild --distribution "$1.xml" --package-path src "src/$1.pkg" >/dev/null
}
inside inside-off system-files ' selected="false" enabled="false" visible="false"' an-app ''
inside inside-started an-app '' a-tool ' start_selected="false"'
holding root-any-home an-app '' '<options customize="never" rootVolumeOnly="true"/><domains enable_anywhere="true" enable_currentUserHome="true" enable_localSystem="false"/>'
holding root-any-home-files system-files '' '<options customize="never" rootVolumeOnly="true"/><domains enable_anywhere="true" enable_currentUserHome="true" enable_localSystem="false"/>'
holding limit-in-check an-app '' '<installation-check><allowed-os-versions><os-version min="99.0"/></allowed-os-versions></installation-check>'
holding limit-in-choice an-app
sed -i '' 's|<choice id="all">|<choice id="all"><allowed-os-versions><os-version min="99.0"/></allowed-os-versions>|' limit-in-choice.xml && productbuild --distribution limit-in-choice.xml --package-path src src/limit-in-choice.pkg >/dev/null
# The words that decide what a Mac gets, for the program Installer itself: another part of macOS answers some of them in another way.
no_scripts='<options customize="never" require-scripts="false"/>'
own check-no-scripts "$no_scripts"'<installation-check script="check()"/><script>function check() { return true }</script>'
own check-no-scripts-2 "$no_scripts"'<installation-check script="check()"/><script>function check() { my.result.title = "No printer"; my.result.message = "This needs a printer."; my.result.type = "Fatal"; return false }</script>'
own disk-check-no-scripts "$no_scripts"'<volume-check script="check()"/><script>function check() { return true }</script>'
choice word-yes an-app 'selected="yes"' '<options customize="never"/>'
choice word-yes-no-scripts an-app 'selected="yes"' "$no_scripts"
choice word-both an-app 'start_selected="true" selected="false"' '<options customize="never"/>'
inside inside-hidden an-app ' selected="false"' a-tool ' visible="false"'
inside inside-hidden-2 system-files ' selected="false" visible="false"' an-app ' visible="false"'
# written NAME WHAT-IT-SAYS: the installer with this description.
written() {
  printf '%s' '<installer-gui-script minSpecVersion="2"><title>'"$1"'</title>'"$2"'</installer-gui-script>' > "$1.xml"
  productbuild --distribution "$1.xml" --package-path src "src/$1.pkg" >/dev/null
}
all='<choices-outline><line choice="all"/></choices-outline>'
app='<pkg-ref id="an-app">an-app.pkg</pkg-ref>'
written one-part-missing "$all"'<choice id="all"><pkg-ref id="an-app"/><pkg-ref id="a-tool"/></choice>'"$app"'<pkg-ref id="a-tool">a-tol.pkg</pkg-ref>'
# productbuild packs only what the usual list names, so the list for Installer comes in afterwards.
listed() { rm -rf opened && pkgutil --expand "src/$1.pkg" opened && sed -i '' "$2" opened/Distribution && pkgutil --flatten opened "src/$1.pkg"; }
written outline-installer '<choices-outline><line choice="all"/><line choice="other"/></choices-outline><choice id="all"><pkg-ref id="an-app"/></choice><choice id="other"><pkg-ref id="system-files"/></choice>'"$app"'<pkg-ref id="system-files">system-files.pkg</pkg-ref>'
listed outline-installer 's|<line choice="other"/>|</choices-outline><choices-outline ui="Installer"><line choice="other"/>|'
written outline-installer-only "$all"'<choice id="all"><pkg-ref id="an-app"/></choice>'"$app"
listed outline-installer-only 's|<choices-outline>|<choices-outline ui="Installer">|'
written active-twice "$all"'<choice id="all"><pkg-ref id="an-app"/></choice><pkg-ref id="an-app" active="false"/><pkg-ref id="an-app" active="true">an-app.pkg</pkg-ref>'
written active-twice-2 "$all"'<choice id="all"><pkg-ref id="an-app"/></choice><pkg-ref id="an-app" active="true"/><pkg-ref id="an-app" active="false">an-app.pkg</pkg-ref>'
written options-twice '<options customize="always"/><options customize="never"/>'"$all"'<choice id="all"><pkg-ref id="an-app"/></choice>'"$app"
own read-me '<readme file="page.txt"/>'
own license-page '<license file="page.txt"/>'
own both-pages '<readme file="page.txt"/><license file="page.txt"/>'
own customize-always '<options customize="always"/>'
own password ''
holding password-home home-files '' '<domains enable_anywhere="false" enable_currentUserHome="true" enable_localSystem="false"/>'
holding password-files system-files
own intel-32-bit '<options customize="never" hostArchitectures="i386"/>'
own intel-only '<options customize="never" hostArchitectures="x86_64"/>'
own apple-chips-only '<options customize="never" hostArchitectures="arm64"/>'
own needs-software '<volume-check><required-bundles description="This needs Paper Boat."><bundle id="test.paper.boat" CFBundleShortVersionString="1.0"/></required-bundles></volume-check>'
own needs-memory '<installation-check><ram min-gb="4000"/></installation-check>'
printf '%s' '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>SectionOrder</key><array><string>Introduction</string><string>Hello.bundle</string><string>Install</string></array></dict></plist>' > steps/InstallerSections.plist
printf '%s' '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>test.hello</string><key>CFBundleExecutable</key><string>Hello</string><key>CFBundlePackageType</key><string>BNDL</string><key>InstallerSectionTitle</key><string>Hello</string><key>NSPrincipalClass</key><string>InstallerSection</string></dict></plist>' > steps/Hello.bundle/Contents/Info.plist
echo 'int hello(void) { return 1; }' | clang -bundle -arch arm64 -arch x86_64 -framework InstallerPlugins -x c - -o steps/Hello.bundle/Contents/MacOS/Hello
productbuild --package src/unsigned.pkg --plugins steps src/plug-ins.pkg >/dev/null
rm -rf opened && pkgutil --expand src/plug-ins.pkg opened && mv opened/PlugIns opened/other && mv opened/other opened/Plugins && pkgutil --flatten opened src/plug-ins-2.pkg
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
security authorizationdb read system.install.software > password.plist 2>/dev/null
sudo security authorizationdb write system.install.software allow 2>/dev/null
installer() { osascript -e "tell application \"System Events\" to tell process \"Installer\" to $1" 2>/dev/null; }
# on_the_disk NAME: where people can choose the place, the page says nothing about their disk before they click on it.
on_the_disk() { { echo; echo "After a click on the disk:"; CLICK='Macintosh HD' ONLY_LOOK=1 limit 30 ./words 5 com.apple.installer com.apple.coreservices.uiagent; } >> "out/$1.txt" 2>&1 </dev/null; }
# The makers of electron-builder write that Installer on macOS 26 asks for the data of other apps, if an installer has the line domains. macOS writes down who asks and what comes of it.
DATA='subsystem == "com.apple.TCC" AND eventMessage CONTAINS "SystemPolicyAppData" AND eventMessage CONTAINS[c] "installer"'
for app in TextEdit Calculator Notes; do open -g -a "$app" 2>/dev/null; done
sleep 8
killall TextEdit Calculator Notes 2>/dev/null
echo "Apps with data of their own: $(ls ~/Library/Containers 2>/dev/null | wc -l | tr -d ' ')" >> out/mac.txt
# onwards NAME: clicks through the pages that still stand before the button Install, and writes each of them down.
onwards() {
  local turn key
  for turn in 2 3 4 5; do
    if [ "$(installer 'exists button "Agree" of sheet 1 of window 1')" = true ]; then
      key=Agree; installer 'click button "Agree" of sheet 1 of window 1' >/dev/null
    elif [ "$(installer 'enabled of button "Continue" of window 1')" = true ]; then
      key=Continue; installer 'click button "Continue" of window 1' >/dev/null
    else break; fi
    sleep 3
    { echo; echo "After a click on $key ($turn):"; ONLY_LOOK=1 limit 30 ./words 5 com.apple.installer com.apple.coreservices.uiagent; } >> "out/$1.txt" 2>&1 </dev/null
  done
}

while IFS=$'\t' read -r name _ _ <&3; do
  f="pkgs/$name.pkg"
  [ -f "$f" ] && [[ $wanted == '  ' || $wanted == *" $name "* || $name == attached || $name == unsigned ]] || continue
  # Our own packages are not signed. Without the mark of a download the Mac does not mind, and Installer goes on to what they ask for.
  case $name in own-check* | runs-program* | may-run-program | no-title | welcome-* | one-part-only | asks-* | scripts-required | title-* | plug-ins* | free-folders | too-new* | not-on-27 | restart* | logout | shutdown | system-files* | intel-* | apple-chips-only | needs-* | only-26 | not-on-26 | limit-and-files | own-place* | switched-off | old-part-* | home-only* | three-places* | two-places* | other-disk* | says-* | system-only* | root-* | nothing-* | question* | inside-* | limit-in-* | check-no-* | disk-check-* | word-* | one-part-missing | outline-* | active-* | options-* | part-needs-* | product-needs-99 | two-parts-* | read-me | license-page | both-pages | customize-always | password*) ;; *) false ;; esac || xattr -w com.apple.quarantine "0083;$(printf %x "$(date +%s)");Safari;$(uuidgen)" "$f"
  # These have to ask for the password, like a Mac at home.
  case $name in password*) sudo security authorizationdb write system.install.software < password.plist 2>/dev/null ;; *) sudo security authorizationdb write system.install.software allow 2>/dev/null ;; esac
  case $name in three-places | says-system | system-only | root-only | root-and-system) tccutil reset SystemPolicyAppData com.apple.installer >/dev/null 2>&1 ;; esac
  go_to "$day"
  open -F "$f" 2>> "out/$name.txt" &  # waits until somebody closes a warning, so it must not hold up the rest. >> because it may complain late, and must not write over the words then
  limit 90 ./words 60 com.apple.installer com.apple.coreservices.uiagent >> "out/$name.txt" 2>&1 </dev/null
  case $name in three-places-[nt]* | two-places*-needs-* | other-disk-needs-* | home-only-needs-* | says-*-needs-* | system-only-needs-* | root-*needs-* | root-*-too-new) on_the_disk "$name" ;; esac
  case $name in three-places* | two-places* | other-disk* | home-only* | says-* | system-only* | root-* | nothing-* | question* | inside-* | limit-in-* | check-no-* | disk-check-* | word-* | one-part-missing | outline-* | active-* | options-* | read-me | license-page | both-pages | customize-always) onwards "$name" ;; esac
  case $name in attached | changed-inside* | changed-newer-signature | changed-time-stamp | restart* | logout | shutdown | system-files* | free-folders | plug-ins* | needs-26* | only-26 | not-on-2* | limit-and-files | own-place* | switched-off | old-part-* | home-only* | three-places* | two-places* | other-disk* | says-* | system-only* | root-* | nothing-* | question* | inside-* | limit-in-* | check-no-* | disk-check-* | word-* | one-part-missing | outline-* | active-* | options-* | part-needs-* | product-needs-99 | two-parts-* | read-me | license-page | both-pages | customize-always | password*)
    osascript -e 'tell application "System Events" to tell process "Installer" to click button "Install" of window 1' >/dev/null 2>> "out/$name.txt" && sleep 25
    { echo; echo "After a click on Install:"; limit 30 ./words 5 com.apple.installer com.apple.coreservices.uiagent com.apple.SecurityAgent; } >> "out/$name.txt" 2>&1 </dev/null ;;
  esac
  case $name in runs-program* | may-run-program | asks-* | xquartz | changed-xquartz | plug-ins*)
    { echo; echo "After a click on Allow:"
      osascript -e 'tell application "System Events" to tell process "Installer" to click button "Allow" of sheet 1 of window 1' && sleep 3
      limit 30 ./words 5 com.apple.installer com.apple.coreservices.uiagent; } >> "out/$name.txt" 2>&1 </dev/null ;;
  esac
  case $name in three-places | says-system | system-only | root-only | root-and-system)
    { echo; echo "Windows of the program that asks for permissions:"; ONLY_LOOK=1 limit 20 ./words 3 com.apple.UserNotificationCenter | head -20
      echo; echo "\$ log show, who asked for the data of other apps"; sudo log show --last 3m --style compact --predicate "$DATA" | cut -c1-400 | head -30; } >> "out/$name.txt" 2>&1 </dev/null ;;
  esac
  killall -9 Installer CoreServicesUIAgent open 2>/dev/null
  case $name in password*) sudo killall -9 SecurityAgent 2>/dev/null ;; esac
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
