# Do old Mac installers still install after 1 February 2027?

**In this test, yes.** We tried six old installers on macOS 15, 26 and 27 with the clock on 2 February 2027. All six opened with a double-click, without a warning, and all six installed with Apple's `installer` command. [Every result of 22 December 2026](https://github.com/KeGolk/installer-expiry-test/actions/runs/51024377313).

On 1 February 2027 at 22:12:15 UTC, the authority that signed many Mac installers (.pkg files) ends. Apple calls it the "Developer ID Certification Authority". What happens then is not clear from Apple's own pages:

- [The notice](https://developer.apple.com/news/?id=w4atic4c) says installers signed under it "will no longer install", and names no exception.
- [The certificates page](https://developer.apple.com/help/account/certificates/certificates-overview) says people can still install them if they carry a trusted time stamp.
- [In Apple's developer forum](https://developer.apple.com/forums/thread/854453), an Apple engineer tried one installer on macOS 27.0 with the network off and the date moved ahead. It installed. The engineer adds that one test does not settle it.

## Results

Each cell counts the three systems, macOS 15.8.3, 26.7.3 and 27.0.1.

| Installer | Time stamp | Maker's certificate ends | Today | 2 February 2027 | 6 April 2027 |
|---|---|---|---|---|---|
| BlackHole 2ch 0.7.1 | 2026-07-03 | 2027-02-01 | fine on 3 of 3 | fine on 3 of 3 | fine on 3 of 3 |
| Git Credential Manager 3.0.2 | 2026-10-26 | 2027-02-01 | fine on 3 of 3 | fine on 3 of 3 | fine on 3 of 3 |
| ZeroTier One 1.16.2 | 2026-05-21 | 2026-08-12 | fine on 3 of 3 | fine on 3 of 3 | fine on 1 of 3, could not tell on 2 |
| diskspace 1 | 2021-11-02 | 2023-12-13 | fine on 3 of 3 | fine on 3 of 3 | fine on 3 of 3 |
| Foxit PDF Reader 2026.2.0 | none | 2027-02-01 | fine on 3 of 3 | fine on 3 of 3 | could not tell on 3 of 3 |
| Trezor Bridge 2.0.27 | none | 2023-05-18 | fine on 3 of 3 | fine on 3 of 3 | fine on 3 of 3 |
| New: AWS Session Manager plugin 1.2.936.0 | 2026-12-11 | 2030-09-26 | fine on 3 of 3 | fine on 3 of 3 | fine on 3 of 3 |
| New: Tailscale 1.106.7 | 2026-12-16 | 2028-12-12 | fine on 3 of 3 | fine on 3 of 3 | fine on 3 of 3 |
| Made in the run, signed by nobody | none | no certificate | stopped on 3 of 3 | stopped on 3 of 3 | stopped on 3 of 3 |

"Fine" means two things: a double-click opens Apple's Installer, which goes on after a click on Continue and says nothing about the signature, and the `installer` command installs the file.

What we learned:

- **No time stamp, and still fine.** Two of the six carry none, and one of those has a certificate that ended in 2023. By both of Apple's pages they should stop.
- **The `installer` command does not look at end dates.** It installs even a package that nobody signed. So a script that works tells you nothing about what a person sees.
- **An attached ticket matters when the Mac cannot reach Apple.** In April, Foxit was stopped, and ZeroTier One was stopped on some Macs and opened on others; another run gave a different mix. Neither carries a ticket. `spctl` calls both notarized today and not notarized in April, so the Mac got no answer from Apple. We think our moved clock is the reason: the web certificate of Apple's ticket server ends on 25 February 2027, and a Mac with a later date cannot ask it. We call those "could not tell".

## What this does not show

- What Apple changes on its own servers by then. A moved clock cannot show that, so we run the test once more on the real 2 February 2027.
- What happens after the click on Install in the window, because it asks for a password there. The installing itself was tried with the command.
- Old installers that Apple never checked (not notarized). All six were checked. The ones that Apple never saw are stopped already today, see the next part.
- Every installer there is. Six are a small sample.

## What people see when something is wrong with an installer

On 22 December 2026 the same three systems also opened 171 files, most of them broken, unsigned, unknown to Apple or unusual in another way, with the clock on the real day. A script wrote down every word and every button, in English. All three systems gave the same answers, except where a table says something else. [Every run](https://github.com/KeGolk/installer-expiry-test/actions/workflows/others.yml).

| The file | What a double-click brings up |
|---|---|
| Signed, and checked by Apple | Installer, without a warning |
| Signed by nobody, or with a certificate that does not come from Apple | A warning: "NAME" Not Opened |
| Signed with a Developer ID, but never seen by Apple: four release candidates of Node.js, signed between December 2018 and January 2020 | The same warning, whatever the age |
| One byte changed in its list of contents | The same warning |
| Only its first 2,000 bytes, a web page, a ZIP archive or an empty file, each called .pkg | The same warning |
| Only its first half | A message from Installer: Couldn't open "NAME" |
| One byte changed inside | Installer, without a warning. After the click on Install: The installation failed |
| One byte changed in the newer of its two signatures, or in the time stamp | The same, and then: The package "NAME" has an invalid signature |
| One byte changed in the older of its two signatures | Installer, without a warning |
| Apple's ticket is missing, damaged or belongs to another file | Installer, without a warning, as long as the Mac can ask Apple |
| Its Distribution file says `allow-external-scripts="yes"` | Installer, and a question first: This package will run a program to determine if the software can be installed |

An installer can also open without any warning and then not install, or ask for something. We built 122 files for that. Nobody signed them, so the script opened them without the mark that a browser puts on a download. Otherwise the warning comes first.

| What the installer brings or asks for | What people see |
|---|---|
| Installer plug-ins, in a part called `PlugIns` | The same question first. A part called `Plugins` asks nothing |
| macOS 10.9 or later, but before 12: `<os-version min="10.9" before="12"/>` | After the click on Continue: "NAME" can't be installed on this disk. The version of macOS is too new. A line with `before` and without `min` stops nobody |
| macOS 10.13 or later, but before 27 | The same on macOS 27. The other two go on to the button Install |
| macOS 26 or later: `<os-version min="26"/>` | The same on macOS 15, with other words: macOS version 26 or later is required. The other two install it |
| A choice of places, in the line `domains`: `enable_anywhere`, `enable_currentUserHome`, `enable_localSystem`. electron-builder always writes it | One page more after the click on Continue: How do you want to install this software? |
| The same line, and a macOS that does not fit | Continue stays grey on that page. If people may choose a disk, the reason comes only when they click it. If they may choose only between themselves and everybody, macOS 27 gives the reason, and macOS 15 and 26 say: You cannot install "NAME" in this location. If the line names only one of those two and nothing else, no reason comes at all |
| A part that needs a newer macOS: `minimumSystemVersion` in its PackageInfo | After the click on Install: The installation failed. The package "NAME" requires a newer system version |
| Parts that are all switched off | A last page where the button Install stays grey. No reason comes |
| Parts that people have to switch on themselves | The list of the parts, and a grey button Install. No word says that they have to tick one first |
| A part that its Distribution file names and that is not in the file | After the click on Install: The installation failed. The Installer can't locate the data it needs to install the software |
| A check of its own that says no | A message in the maker's own words, right after the double-click, with the button Close |
| A read me and a license | One page each. After the license, people have to click Agree |
| The home folder, and no other place | It goes into that folder, and the Mac asks for no password |
| A file for /usr/bin or /System/Library/Extensions, a file or a folder next to /Applications, an empty folder for /usr/share | After the click on Install: This package is incompatible with this version of macOS. The only button is Quit |
| Files for /Applications, /Library, /usr/local, /opt or /etc | It installs |
| A restart, to log out or to shut down | The last page says so and has one button for it. Nothing tells people before |
| More memory than any Mac has | A message right after the double-click, with the button Close |
| Intel Macs only, or Macs with Apple chips only | Nothing special, up to the button Install. All three are Macs with Apple chips |

Three things that surprised us:

- `spctl` says "accepted" for a file that was changed inside after signing. `pkgutil --check-signature` says "package is invalid".
- In the warning, the blue button is Move to Trash. So the Return key throws the file away.
- A Mac that cannot reach Apple stops some checked installers without a ticket and opens others.

The script switches the question for the password off, because nobody can type one there. For three files it left it on. Then macOS 15 and 26 ask after the click on Install: Installer is trying to install new software. Enter your password to allow this. macOS 27 says: Enter your password to continue with "Installer".

What we did not see: what comes after the password, because the script types none, systems in other languages, Macs that a company manages, and Intel Macs. GitHub has an Intel Mac, but our script could not read any window there, not even the one of a good installer.

Users of electron-builder [report](https://github.com/electron-userland/electron-builder/issues/10179) one more question on macOS 26: whether Installer may access data from other apps. It did not come up on these Macs.

## How the test works

Each run starts on fresh Macs lent by GitHub. On each Mac a script

1. downloads the installers from their makers and marks them as downloads,
2. sets the clock to one date,
3. asks macOS what it thinks of each file (`pkgutil` and `spctl`),
4. installs it with Apple's `installer` command, or opens it the way a double-click does and writes down the words on the screen.

The dates are today, 2 February 2027 and 6 April 2027. The last one is there because the authority behind Apple's time stamps ends on 5 April 2027.

Some answers are known before the test. If one of them comes out differently, the run says that it proves nothing:

- The clock shows the wanted date before and after each check.
- Two installers signed under Apple's new authority (AWS Session Manager plugin 1.2.936.0, Tailscale 1.106.7) are fine on every date.
- A package made during the run, signed by nobody, is stopped with a warning when somebody opens it.
- A text file with the ending .pkg does not install.

We first expected the command to refuse an ended certificate without a time stamp, because its manual says so. It does not, so this is a result now and no longer a known answer.

The downloaded files are not kept. Every run, including the ones that failed while we built this, is under "Actions".

The installers were picked because they are public and cover the cases. Being on this list says nothing bad about a program, and its maker may have a newer installer by now. The full list with addresses is in `installers.tsv`.

## Please note

Do not run the scripts on your own Mac. They change the clock and install software, and they refuse to start anywhere but on a Mac lent by GitHub.

Not connected to Apple or to the makers of these programs.
