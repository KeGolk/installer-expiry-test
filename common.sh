# Shared by collect.sh and look.sh.

if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "This changes the clock and installs software. It only runs on a machine lent by GitHub." >&2
  exit 2
fi

# limit SECONDS COMMAND... stops a command that hangs.
limit() { perl -e 'alarm shift; exec @ARGV or exit 127' "$@"; }

# Fetch every installer from its maker, add two files of our own, and mark all of them as downloads.
fetch_all() {
  local name kind url f
  mkdir -p pkgs out empty
  while IFS=$'\t' read -r name kind url <&3; do
    [ "$name" = name ] && continue
    curl -fsSL --retry 2 --max-time 400 -o "pkgs/$name.pkg" "$url" </dev/null || echo "could not fetch $name"
  done 3< installers.tsv
  pkgbuild --root empty --identifier test.unsigned --version 1 pkgs/unsigned.pkg >/dev/null
  echo "This is not a package." > pkgs/not-a-package.pkg
  for f in pkgs/*.pkg; do
    xattr -w com.apple.quarantine "0083;$(printf %x "$(date +%s)");Safari;$(uuidgen)" "$f"
  done
}

# go_to 2027-02-02 moves the clock to noon UTC on that day. go_to today leaves it alone.
go_to() {
  [ "$1" = today ] && return
  real=$(date +%s)
  sudo systemsetup -setusingnetworktime off >/dev/null 2>&1
  sudo date -u "${1:5:2}${1:8:2}1200${1:0:4}" >/dev/null
  moved=$(date +%s)
}

# Back to the real time: what it was, plus the seconds that passed since.
back_to_now() {
  [ "$1" = today ] && return
  local now
  now=$(date +%s)
  [ "$now" -ge "$moved" ] && sudo date -u "$(date -j -u -f %s $((real + now - moved)) +%m%d%H%M%Y.%S)" >/dev/null
  sudo systemsetup -setusingnetworktime on >/dev/null 2>&1
}
