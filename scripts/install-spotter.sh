#!/bin/bash
# Builds Spotter for iPhone and installs it on the iPhone connected to this Mac:
#
#   scripts/install-spotter.sh                    build and install it now
#   scripts/install-spotter.sh --auto-renew on    keep it renewed by itself (off to stop)
#   scripts/install-spotter.sh --testflight       upload a build to TestFlight (a paid team)
#
# Works like scripts/install-iphone.sh (Lex). Apps signed with a free Apple developer account stop
# opening 7 days after Apple issued their signing profiles. When the profiles Xcode has for
# Spotter are more than a day old, this asks Apple for new ones first, so each install gives
# Spotter a full 7 days. The phone must be unlocked and connected: a cable, or the same Wi-Fi once
# it's paired.
#
# --auto-renew on adds a launchd job that runs this every two hours with --if-due: it does
# nothing until Spotter has less than four days left, then installs as soon as it finds the phone
# unlocked, and shows a notification when Spotter is about to stop working. It logs to
# ~/Library/Logs/Spotter-iPhone.log. The job runs this file and builds the code next to it, so
# keep this folder where it is (the main checkout on main works).
#
# It signs with the team Spotter or Lex used before, or your only "Apple Development"
# certificate. To pick a team, run it with SPOTTER_TEAM=<team ID>; to pick a phone,
# SPOTTER_DEVICE=<its identifier from `xcrun devicectl list devices`>. Free accounts can only
# have 3 apps from Xcode on a phone at once.
# Spotter's bundle ID is com.matanweks.spotter (its widgets add .widgets); if Apple says it isn't
# available to your team, run it with SPOTTER_BUNDLE=<your own, like com.yourname.spotter>.
#
# --testflight archives Spotter and uploads it to App Store Connect, for a team in the Apple
# Developer Program whose App Store Connect already has an app with this bundle ID. TestFlight
# then installs it, without the Mac, and it opens for 90 days.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build="$root/build/spotter"
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
bundle="${SPOTTER_BUNDLE:-com.matanweks.spotter}"
label="dev.lex.spotter-renew"
agent="$HOME/Library/LaunchAgents/$label.plist"
log="$HOME/Library/Logs/Spotter-iPhone.log"
day=86400
mode=install
left=0

if [ -t 1 ]; then
  bold() { printf "\033[1m%s\033[0m\n" "$1"; }
else
  bold() { printf "%s %s\n" "$(date "+%Y-%m-%d %H:%M")" "$1"; }
fi
notify() { osascript -e "display notification \"$1\" with title \"Spotter\"" >/dev/null 2>&1 || true; }
# A profile's dates are in UTC; this says them in local time.
epoch() { TZ=UTC date -j -f "%Y-%m-%dT%H:%M:%SZ" "$1" +%s 2>/dev/null || true; }
when() { date -r "$1" "+%A %-d %B, %H:%M"; }
expiry() { epoch "$(security cms -D -i "$1/embedded.mobileprovision" 2>/dev/null | plutil -extract ExpirationDate raw -o - - 2>/dev/null || true)"; }

fail() {
  printf "%s\n" "$1" >&2
  # Run by the job with less than a day left: say so, at most every 6 hours.
  if [ "$mode" = due ] && [ "$left" -lt "$day" ]; then
    last=$(cat "$build.notified" 2>/dev/null || echo 0)
    if [ $(( $(date +%s) - last )) -gt $(( 6 * 3600 )) ]; then
      if [ "$left" -gt 0 ]; then
        notify "Spotter on your iPhone stops working $(when "$(cat "$build.expires")"). Unlock the iPhone near this Mac to renew it."
      else
        notify "Spotter on your iPhone needs renewing. Unlock the iPhone near this Mac."
      fi
      date +%s >"$build.notified"
    fi
  fi
  exit 1
}

mkdir -p "$root/build"

case "${1:-}" in
  "") ;;
  --if-due) mode=due ;;
  --testflight) mode=testflight ;;
  --auto-renew)
    case "${2:-}" in
      on)
        mkdir -p "$(dirname "$agent")" "$(dirname "$log")"
        cat >"$agent" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$label</string>
	<key>ProgramArguments</key>
	<array>
		<string>/bin/bash</string>
		<string>$root/scripts/install-spotter.sh</string>
		<string>--if-due</string>
	</array>
	<key>StartInterval</key>
	<integer>7200</integer>
	<key>RunAtLoad</key>
	<true/>
	<key>ProcessType</key>
	<string>Background</string>
	<key>StandardOutPath</key>
	<string>$log</string>
	<key>StandardErrorPath</key>
	<string>$log</string>
</dict>
</plist>
PLIST
        launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
        launchctl bootstrap "gui/$(id -u)" "$agent"
        bold "Spotter will renew itself on your iPhone."
        if [ -f "$build.expires" ]; then
          echo "The install works until $(when "$(cat "$build.expires")"); from four days before, the Mac renews it the first time it finds the iPhone unlocked."
        fi
        echo "It checks every two hours while you're logged in, and builds the code in $root."
        echo "To stop: scripts/install-spotter.sh --auto-renew off"
        exit 0 ;;
      off)
        launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
        rm -f "$agent"
        bold "Automatic renewal is off."
        exit 0 ;;
      *) fail "Use --auto-renew on, or --auto-renew off." ;;
    esac ;;
  *) fail "Unknown option $1. Run it with no options to install, or with --testflight, or --auto-renew on|off." ;;
esac

if [ "$mode" = due ]; then
  left=$(( $(cat "$build.expires" 2>/dev/null || echo 0) - $(date +%s) ))
  # Quiet until four days are left, so any day you use the Mac in the second half of the week will do.
  [ "$left" -lt $(( 4 * day )) ] || exit 0
  bold "Spotter has $(( left / 3600 )) hours left on the iPhone; renewing."
fi

# One at a time (the job and a run by hand).
mkdir "$build.lock" 2>/dev/null || { echo "Another install is running."; exit 0; }
trap 'rmdir "$build.lock" 2>/dev/null || true' EXIT

xcrun --find xcodebuild >/dev/null 2>&1 || fail "Building for iPhone needs Xcode."

# The team: asked for, or the one the last install used (Spotter's, then Lex's), or the one in
# Xcode's profiles for Lex or Spotter, or the only one there is.
team="${SPOTTER_TEAM:-$(cat "$build.team" 2>/dev/null || cat "$root/build/iphone.team" 2>/dev/null || true)}"
if [ -z "$team" ]; then
  for profile in "$profiles/"*; do
    [ -f "$profile" ] || continue
    id=$(security cms -D -i "$profile" 2>/dev/null | plutil -extract Entitlements.application-identifier raw -o - - 2>/dev/null || true)
    case "${id#*.}" in com.matanweks.lex | "$bundle") team="${id%%.*}"; break ;; esac
  done
fi
if [ -z "$team" ]; then
  teams=$(security find-certificate -a -c "Apple Development" -p 2>/dev/null | awk '/BEGIN/ { cert = "" } { cert = cert $0 "\n" } /END/ { printf "%s", cert | "openssl x509 -noout -subject"; close("openssl x509 -noout -subject") }' \
    | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' | sort -u)
  [ -n "$teams" ] || fail "No Apple Development certificate. In Xcode › Settings › Accounts, add your Apple Account, then run this again."
  [ "$(printf "%s\n" "$teams" | wc -l | tr -d ' ')" = 1 ] || fail "You have more than one team ($(echo $teams)). Run it with SPOTTER_TEAM=<the one to use>."
  team="$teams"
fi

if [ "$mode" = testflight ]; then
  # Each upload needs a higher build number: the time, which only goes up.
  number=$(date +%Y%m%d%H%M)
  out="$build-testflight"
  rm -rf "$out"
  mkdir -p "$out"
  bold "Archiving Spotter, build $number (team $team)…"
  xcodebuild -project "$root/Spotter/Spotter.xcodeproj" -scheme Spotter -configuration Release -destination 'generic/platform=iOS' \
    -derivedDataPath "$build" -archivePath "$out/Spotter.xcarchive" DEVELOPMENT_TEAM="$team" SPOTTER_BUNDLE="$bundle" \
    CURRENT_PROJECT_VERSION="$number" -allowProvisioningUpdates archive >"$build.log" 2>&1 || {
    if grep -q "has no devices" "$build.log"; then
      fail "Apple wants an iPhone registered with team $team first. Connect and unlock it, run scripts/install-spotter.sh once (SPOTTER_TEAM=$team), then --testflight again."
    fi
    grep -E "error:" "$build.log" | head -5 >&2 || true
    fail "The archive failed; the full log is in $build.log. TestFlight needs a team in the Apple Developer Program: pick it with SPOTTER_TEAM=<team ID>."
  }
  cat >"$out/options.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key>
	<string>app-store-connect</string>
	<key>destination</key>
	<string>upload</string>
	<key>teamID</key>
	<string>$team</string>
	<key>signingStyle</key>
	<string>automatic</string>
	<key>manageAppVersionAndBuildNumber</key>
	<false/>
</dict>
</plist>
PLIST
  bold "Uploading to App Store Connect…"
  xcodebuild -exportArchive -archivePath "$out/Spotter.xcarchive" -exportOptionsPlist "$out/options.plist" -exportPath "$out" \
    -allowProvisioningUpdates >"$build.log" 2>&1 || {
    grep -iE "error" "$build.log" | grep -v "^\s*$" | head -8 >&2 || true
    fail "The upload failed; the full log is in $build.log."
  }
  echo "$team" >"$build.team"
  bold "Spotter build $number is uploaded."
  echo "Once Apple has processed it (5 to 30 minutes), it's in the TestFlight app on your iPhone. It opens for 90 days."
  exit 0
fi

device="${SPOTTER_DEVICE:-${LEX_DEVICE:-}}"
if [ -z "$device" ]; then
  # An iPhone or iPad that's reachable now ("available", not "unavailable"; not this Mac).
  device=$(xcrun devicectl list devices 2>/dev/null \
    | awk '/physical/ && /(iPhone|iPad)[0-9]+,[0-9]+/ && /(^|[[:space:]])(available|connected)/ { for (i = 1; i <= NF; i++) if ($i ~ /^[0-9A-F]{8}-[0-9A-F]{16}$|^[0-9A-F-]{36}$/) { print $i; exit } }')
  [ -n "$device" ] || fail "No iPhone found. Connect it with a cable (or keep it on the same Wi-Fi), unlock it, and run this again."
fi

app="$build/Build/Products/Release-iphoneos/Spotter.app"
built=$(expiry "$app")
if [ "$mode" = due ] && [ -n "$built" ] && [ $(( built - $(date +%s) )) -gt $(( 6 * day )) ]; then
  # The job tried earlier and the phone wasn't there: that build is still fresh.
  bold "Using the build from earlier."
else
  # Spotter's profiles (the app's and its Lock Screen widget's) that are more than a day old go
  # aside, so Xcode asks Apple for new ones and this install gets the full 7 days. They come back
  # if the build fails.
  aside="$build-old-profiles"
  rm -rf "$aside"
  mkdir -p "$aside"
  for profile in "$profiles/"*; do
    [ -f "$profile" ] || continue
    data=$(security cms -D -i "$profile" 2>/dev/null || true)
    id=$(printf "%s" "$data" | plutil -extract Entitlements.application-identifier raw -o - - 2>/dev/null || true)
    case "$id" in "$team.$bundle" | "$team.$bundle."*) ;; *) continue ;; esac
    expires=$(epoch "$(printf "%s" "$data" | plutil -extract ExpirationDate raw -o - - 2>/dev/null || true)")
    if [ -z "$expires" ] || [ $(( expires - $(date +%s) )) -lt $(( 6 * day )) ]; then mv "$profile" "$aside/"; fi
  done

  bold "Building Spotter (team $team)…"
  build_spotter() {
    xcodebuild -project "$root/Spotter/Spotter.xcodeproj" -scheme Spotter -configuration Release -derivedDataPath "$build" \
      DEVELOPMENT_TEAM="$team" SPOTTER_BUNDLE="$bundle" -allowProvisioningUpdates "$@" build >"$build.log" 2>&1
  }
  # For any iPhone first; if the team has no registered device yet, for this iPhone, which registers it.
  if ! build_spotter -destination 'generic/platform=iOS' \
    && ! { grep -q "has no devices" "$build.log" && build_spotter -destination "id=$device" -allowProvisioningDeviceRegistration; }; then
    for profile in "$aside/"*; do [ -f "$profile" ] && mv "$profile" "$profiles/"; done
    if grep -q "No Accounts" "$build.log"; then
      # Xcode is signed out of your Apple Account, so Apple can't give new profiles. The ones
      # Xcode has still sign Spotter until they run out; build with those.
      signedOut=1
      xcodebuild -project "$root/Spotter/Spotter.xcodeproj" -scheme Spotter -configuration Release -destination 'generic/platform=iOS' \
        -derivedDataPath "$build" DEVELOPMENT_TEAM="$team" SPOTTER_BUNDLE="$bundle" build >"$build.log" 2>&1 \
        || fail "Xcode is signed out of your Apple Account and Spotter's profiles have run out. Sign in at Xcode › Settings › Accounts, then run this again."
    else
      grep -E "error:" "$build.log" | head -5 >&2 || true
      if grep -qiE "maximum (number of )?(apps|app ids)" "$build.log"; then
        fail "Your free Apple account has reached its limit of apps from Xcode. Delete one you don't use from the iPhone, then run this again."
      fi
      fail "The build failed; the full log is in $build.log."
    fi
  fi
  rm -rf "$aside"
fi

if [ -n "${signedOut:-}" ]; then
  built=$(expiry "$app")
  echo "Xcode is signed out of your Apple Account, so this install can't last longer than $(when "$built"). Sign in at Xcode › Settings › Accounts to renew it for 7 days." >&2
  # The job: installing the same profiles again adds nothing; say what's needed instead (at
  # most every 6 hours).
  if [ "$mode" = due ] && [ "$built" -le "$(cat "$build.expires" 2>/dev/null || echo 0)" ]; then
    last=$(cat "$build.notified" 2>/dev/null || echo 0)
    if [ $(( $(date +%s) - last )) -gt $(( 6 * 3600 )) ]; then
      notify "Spotter on your iPhone stops working $(when "$built"). Sign in to Xcode (Settings › Accounts) on this Mac so it can be renewed."
      date +%s >"$build.notified"
    fi
    exit 1
  fi
fi

bold "Installing on the iPhone…"
if ! out=$(xcrun devicectl device install app --device "$device" "$app" 2>&1); then
  printf "%s\n" "$out" | grep -iE "error|locked|trust|maximum" | head -3 >&2 || true
  fail "Couldn't install. Unlock the iPhone (and tap Trust if it asks), then run this again."
fi
echo "$team" >"$build.team"
# Open it after an install by hand; a renewal leaves the phone alone.
[ "$mode" = install ] && { xcrun devicectl device process launch --device "$device" "$bundle" >/dev/null 2>&1 || true; }

bold "Spotter is on your iPhone."
expires=$(expiry "$app")
if [ -n "$expires" ]; then
  echo "$expires" >"$build.expires"
  rm -f "$build.notified"
  echo "This install works until $(when "$expires")."
  [ "$mode" = due ] && notify "Spotter is renewed on your iPhone until $(when "$expires")."
fi
if [ "$mode" = install ]; then
  if [ -f "$agent" ]; then
    echo "The Mac renews it by itself before then."
  else
    echo "Run this again before then, or turn on automatic renewal: scripts/install-spotter.sh --auto-renew on"
  fi
  echo "The first time, trust the developer in Settings › General › VPN & Device Management."
fi
