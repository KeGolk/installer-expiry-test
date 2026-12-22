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
- Old installers that Apple never checked (not notarized). All six were checked.
- Every installer there is. Six are a small sample.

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
