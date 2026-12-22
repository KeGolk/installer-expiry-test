# Do old Mac installers still install after 1 February 2027?

On 1 February 2027 at 22:12:15 UTC, the authority that signed many Mac installers (.pkg files) ends. Apple calls it the "Developer ID Certification Authority".

Apple's own pages do not agree on what happens then to an installer that was signed before that day and carries a trusted time stamp:

- [The notice](https://developer.apple.com/news/?id=w4atic4c) says installers signed under it "will no longer install", and names no exception.
- [The certificates page](https://developer.apple.com/help/account/certificates/certificates-overview) says people can still install them if they carry a trusted time stamp.
- [In Apple's developer forum](https://developer.apple.com/forums/thread/854453), an Apple engineer tried one installer on macOS 27.0 with the network off and the date moved ahead. It installed. The engineer adds that one test does not settle it.

This repository tries eight public installers on macOS 15, 26 and 27, with the network on.

## How the test works

Each run starts on fresh Macs lent by GitHub. On each Mac a script

1. downloads the installers from their makers and marks them as downloads,
2. sets the clock to one date,
3. asks macOS what it thinks of each file (`pkgutil` and `spctl`),
4. installs it with Apple's `installer` command, or opens it the way a double-click does and writes down the words on the screen.

The dates are today, 2 February 2027 and 6 April 2027. The last one is there because the authority behind Apple's time stamps ends on 5 April 2027.

The downloaded files are not kept.

## The installers and what we expect

| Installer | Signed by | Time stamp | What we expect |
|---|---|---|---|
| BlackHole 2ch 0.7.1 | old authority | yes | **this is the question** |
| Git Credential Manager 3.0.2 | old authority | yes | **this is the question** |
| ZeroTier One 1.16.2 | old authority, maker's certificate ended in August 2026 | yes | **this is the question** |
| diskspace 1 | old authority, maker's certificate ended in December 2023 | yes | **this is the question** |
| Foxit PDF Reader 2026.2.0 | old authority | no | fine today, refused after the end |
| Trezor Bridge 2.0.27 | old authority, maker's certificate ended in May 2023 | no | refused today as well |
| AWS Session Manager plugin 1.2.936.0 | new authority | yes | fine on every date |
| Tailscale 1.106.7 | new authority | yes | fine on every date |
| a package made during the run | nobody | no | Gatekeeper refuses it |
| a text file with the ending .pkg | nobody | no | does not install |

The last six have an answer that is known before the test. When one of them comes out differently, the run says that it proves nothing.

These programs were picked because they are public and cover the cases. Being on this list says nothing bad about a program, and its maker may have a newer installer by now.

## Results

None yet. Every run, including the ones that fail, is under "Actions".

## Please note

Do not run the scripts on your own Mac. They change the clock and install software, and they refuse to start anywhere but on a Mac lent by GitHub.

Not connected to Apple or to the makers of these programs.
