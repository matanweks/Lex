#!/bin/bash
# Builds Spotter for iPhone and installs it on the iPhone connected to this Mac:
#
#   scripts/install-spotter.sh
#
# Works like scripts/install-iphone.sh (Lex): it signs with the team Lex used, or your only
# "Apple Development" certificate, and installs on the iPhone that's unlocked and connected (a
# cable, or the same Wi-Fi once it's paired). To pick a team, run it with SPOTTER_TEAM=<team ID>;
# to pick a phone, SPOTTER_DEVICE=<its identifier from `xcrun devicectl list devices`>.
#
# With a free Apple developer account the app stops opening after 7 days: run this again to
# renew it. Free accounts can also only have 3 apps from Xcode on a phone at once.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build="$root/build/spotter"
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
bundle="${SPOTTER_BUNDLE:-dev.lex.spotter}"

bold() { printf "\033[1m%s\033[0m\n" "$1"; }
fail() { printf "%s\n" "$1" >&2; exit 1; }
epoch() { TZ=UTC date -j -f "%Y-%m-%dT%H:%M:%SZ" "$1" +%s 2>/dev/null || true; }
when() { date -r "$1" "+%A %-d %B, %H:%M"; }

mkdir -p "$root/build"
xcrun --find xcodebuild >/dev/null 2>&1 || fail "Building for iPhone needs Xcode."

# The page the app shows, from the design in Spotter/web-source.
python3 "$root/scripts/spotter-web.py" >/dev/null

# The team: asked for, or the one the last install used (Spotter's, then Lex's), or the one in
# Xcode's profiles for Lex or Spotter, or the only one there is.
team="${SPOTTER_TEAM:-$(cat "$build.team" 2>/dev/null || cat "$root/build/iphone.team" 2>/dev/null || true)}"
if [ -z "$team" ]; then
  for profile in "$profiles/"*; do
    [ -f "$profile" ] || continue
    id=$(security cms -D -i "$profile" 2>/dev/null | plutil -extract Entitlements.application-identifier raw -o - - 2>/dev/null || true)
    case "${id#*.}" in dev.lex.ios | "$bundle") team="${id%%.*}"; break ;; esac
  done
fi
if [ -z "$team" ]; then
  teams=$(security find-certificate -a -c "Apple Development" -p 2>/dev/null | awk '/BEGIN/ { cert = "" } { cert = cert $0 "\n" } /END/ { printf "%s", cert | "openssl x509 -noout -subject"; close("openssl x509 -noout -subject") }' \
    | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' | sort -u)
  [ -n "$teams" ] || fail "No Apple Development certificate. In Xcode › Settings › Accounts, add your Apple Account, then run this again."
  [ "$(printf "%s\n" "$teams" | wc -l | tr -d ' ')" = 1 ] || fail "You have more than one team ($(echo $teams)). Run it with SPOTTER_TEAM=<the one to use>."
  team="$teams"
fi

device="${SPOTTER_DEVICE:-${LEX_DEVICE:-}}"
if [ -z "$device" ]; then
  device=$(xcrun devicectl list devices 2>/dev/null \
    | awk '/physical/ && /(iPhone|iPad)[0-9]+,[0-9]+/ && /(^|[[:space:]])(available|connected)/ { for (i = 1; i <= NF; i++) if ($i ~ /^[0-9A-F]{8}-[0-9A-F]{16}$|^[0-9A-F-]{36}$/) { print $i; exit } }')
  [ -n "$device" ] || fail "No iPhone found. Connect it with a cable (or keep it on the same Wi-Fi), unlock it, and run this again."
fi

bold "Building Spotter (team $team)…"
build_spotter() {
  xcodebuild -project "$root/Spotter/Spotter.xcodeproj" -scheme Spotter -configuration Release -derivedDataPath "$build" \
    DEVELOPMENT_TEAM="$team" PRODUCT_BUNDLE_IDENTIFIER="$bundle" -allowProvisioningUpdates "$@" build >"$build.log" 2>&1
}
# For any iPhone first; if the team has no registered device yet, for this iPhone, which registers it.
if ! build_spotter -destination 'generic/platform=iOS' \
  && ! { grep -q "has no devices" "$build.log" && build_spotter -destination "id=$device" -allowProvisioningDeviceRegistration; }; then
  grep -E "error:" "$build.log" | head -5 >&2 || true
  if grep -qiE "maximum (number of )?(apps|app ids)" "$build.log"; then
    fail "Your free Apple account has reached its limit of apps from Xcode. Delete one you don't use from the iPhone, then run this again."
  fi
  fail "The build failed; the full log is in $build.log."
fi

app="$build/Build/Products/Release-iphoneos/Spotter.app"
bold "Installing on the iPhone…"
if ! out=$(xcrun devicectl device install app --device "$device" "$app" 2>&1); then
  printf "%s\n" "$out" | grep -iE "error|locked|trust|maximum" | head -3 >&2 || true
  fail "Couldn't install. Unlock the iPhone (and tap Trust if it asks), then run this again."
fi
echo "$team" >"$build.team"
xcrun devicectl device process launch --device "$device" "$bundle" >/dev/null 2>&1 || true

bold "Spotter is on your iPhone."
expires=$(epoch "$(security cms -D -i "$app/embedded.mobileprovision" 2>/dev/null | plutil -extract ExpirationDate raw -o - - 2>/dev/null || true)")
[ -n "$expires" ] && echo "This install works until $(when "$expires"). Run this again before then to renew it."
echo "The first time, trust the developer in Settings › General › VPN & Device Management, then open Spotter."
