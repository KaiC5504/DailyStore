#!/usr/bin/env python3
"""Build DailyStore on a Mac over SSH (the `mac` host in ~/.ssh/config) and run it on a simulator or the iPhone.

    python scripts/mac.py sim [--demo-tab today|bundles|matches|wishlist|settings] [--arg Key=Value ...]
                              [--wait 12] [--name shot] [--wip]
                                  # build HEAD for the simulator, launch it with demo data, screenshot to
                                  # build/mac-shots/ (each --arg becomes a `-Key Value` launch argument, as DemoNight=YES)
    python scripts/mac.py shots [--only 02-today,11-matches] [--wip]
                                  # one build, then the same screens the compile check takes, to build/mac-shots/
    python scripts/mac.py build [--debug] [--wip]
                                  # compile only, for the iPhone: no signing, nothing installed
    python scripts/mac.py phone [--debug] [--wip]
                                  # build, development-sign the widget and the app, install on the iPhone over Wi-Fi
                                  # (--debug installs the Debug build, the one with demo data)
    python scripts/mac.py stop    # shut the DailyStore simulator down

Everything runs headless. HEAD is pushed to the Mac's own bare repo (the `mac` remote), never through GitHub, so
uncommitted changes are left out; `--wip` sends the working tree as it is instead, as a commit on no branch. Each
script goes through the Mac's own `~/.mac-dev/bin/mac-run`, which every project shares: it sets up that Mac's tools
and signing values, refuses `sim` and `stop` on a Mac that runs no simulator and any build on a low battery, and
keeps the Mac awake for the run. Only DailyStore's own steps are here; the Mac itself is described in the global
mac-mini skill.

Simulator launches pass `-previewSound NO`: skin previews play sound by default, and the Mac must stay silent.

Signing stays on the Mac, outside the repo, and is never printed: the two development profiles,
`app.mobileprovision` and `widget.mobileprovision`, are in `~/.mac-dev/dailystore/profiles/`. The app is built
unsigned and signed afterwards with the Mac's `mac-sign`.
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "build" / "mac-shots"
BUNDLE_ID = "com.kaichuan.dailystore"
SIMULATOR = ("DailyStore iPhone", "com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max")
DEMO_TABS = ("today", "bundles", "matches", "wishlist", "settings")
QUIET = "-previewSound NO"

# The compile check's screens (.github/workflows/ios-compile.yml): name, seconds to wait, launch arguments.
CHECK_SHOTS = (
    ("02-today", 40, "-DemoTab today"),
    ("03-night-hidden", 12, "-DemoTab today -DemoNight YES"),
    ("04-night-revealed", 12, "-DemoTab today -DemoNight YES -DemoReveal YES"),
    ("05-bundles", 10, "-DemoTab bundles"),
    ("06-detail", 12, "-DemoTab today -DemoDetail 3"),
    ("07-wishlist", 10, "-DemoTab wishlist"),
    ("08-settings", 8, "-DemoTab settings"),
    ("10-wishlist-owned", 10, "-DemoTab wishlist -DemoSearch Reaver"),
    ("11-matches", 20, "-DemoTab matches"),
    ("12-match-detail", 14, "-DemoTab matches -DemoMatch 1"),
    ("13-round", 14, "-DemoTab matches -DemoMatch 1 -DemoRound 7"),
    ("14-player", 14, "-DemoTab matches -DemoMatch 1 -DemoPlayer 6"),
    ("15-deathmatch", 14, "-DemoTab matches -DemoMatch 6"),
    ("16-overview", 14, "-DemoTab matches -DemoSection overview"),
    ("17-agents", 14, "-DemoTab matches -DemoSection agents"),
    ("18-maps", 14, "-DemoTab matches -DemoSection maps"),
    ("19-guns", 14, "-DemoTab matches -DemoSection guns"),
    ("20-rounds", 14, "-DemoTab matches -DemoSection rounds"),
    ("21-agent", 14, "-DemoTab matches -DemoSection agents -DemoAgent 1"),
    ("22-map", 14, "-DemoTab matches -DemoSection maps -DemoMap 1"),
    ("23-match-scoreboard", 14, "-DemoTab matches -DemoMatch 1 -DemoMatchTab scoreboard"),
    ("24-match-duels", 14, "-DemoTab matches -DemoMatch 1 -DemoMatchTab duels"),
    ("25-match-economy", 14, "-DemoTab matches -DemoMatch 1 -DemoMatchTab economy"),
    ("26-bundle-detail", 12, "-DemoTab bundles -DemoBundle 1"),
    ("27-agent-maps", 14, "-DemoTab matches -DemoSection agents -DemoAgent 1 -DemoPageTab Maps"),
    ("28-map-sites", 14, "-DemoTab matches -DemoSection maps -DemoMap 1 -DemoPageTab Sites"),
    ("09-widgets", 8, "-DemoWidgets YES"),
)

PREPARE = r"""
set -euo pipefail
export PATH="$TOOLS/xcodegen-2.46.0/bin:$PATH"
HERE=~/.mac-dev/dailystore
LOGS=$HERE/logs
mkdir -p "$LOGS"
cd $HERE/DailyStore
git fetch -q origin build
git checkout -q -f --detach FETCH_HEAD
git log --oneline -1
cd ios
xcodegen generate --quiet > "$LOGS/xcodegen.log" 2>&1 || { tail -5 "$LOGS/xcodegen.log"; exit 1; }

xbuild() {
  local config=$1 dest=$2; shift 2
  if ! nice -n 10 xcodebuild -project DailyStore.xcodeproj -scheme DailyStore -configuration "$config" \
      -destination "$dest" -derivedDataPath "$HERE/DerivedData" COMPILER_INDEX_STORE_ENABLE=NO "$@" build \
      > "$LOGS/xcodebuild.log" 2>&1; then
    # pipefail would end the script here, silently, when nothing matches.
    grep -E "error:" "$LOGS/xcodebuild.log" | sed -E 's#^.*/DailyStore/ios/##' | sort -u | head -60 || true
    echo "build failed: $LOGS/xcodebuild.log on the Mac"
    exit 1
  fi
  echo "built"
}
"""

PHONE = r"""
for name in app widget; do
  [ -s "$HERE/profiles/$name.mobileprovision" ] \
    || { echo "no $HERE/profiles/$name.mobileprovision: make it first (mac-mini skill, A new app's development profile)"; exit 1; }
done
# The decoded profiles list the team's devices; nothing of them outlives the run.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# The profile's own entitlements, with its wildcard keychain groups (TEAM.*, com.apple.token) narrowed to the one
# group the TestFlight build keeps the Riot session in, so an install over it still finds the login.
entitlements() {
  security cms -D -i "$1" > "$tmp/profile.plist"
  plutil -extract Entitlements xml1 -o "$2" "$tmp/profile.plist"
  rm "$tmp/profile.plist"
  plutil -replace keychain-access-groups -json "[\"$TEAM_ID.com.kaichuan.dailystore.shared\"]" "$2"
}

entitlements "$HERE/profiles/widget.mobileprovision" "$tmp/widget.plist"
entitlements "$HERE/profiles/app.mobileprovision" "$tmp/app.plist"

# A build number from the clock (yymmddHHMM), so the phone shows which install it runs.
build=$(date +%y%m%d%H%M)
# A Debug build keeps its code in one binary, so there is no extra library to sign.
xbuild "$CONFIG" generic/platform=iOS CODE_SIGNING_ALLOWED=NO DEVELOPMENT_TEAM= ENABLE_DEBUG_DYLIB=NO \
  CURRENT_PROJECT_VERSION="$build"
app="$HERE/DerivedData/Build/Products/$CONFIG-iphoneos/DailyStore.app"
appex="$app/PlugIns/DailyStoreWidget.appex"

: > "$LOGS/sign.log"
sign() { mac-sign "$@" >> "$LOGS/sign.log" 2>&1 || { tail -5 "$LOGS/sign.log"; exit 1; }; }
for item in "$appex"/Frameworks/* "$app"/Frameworks/* "$appex"/*.dylib "$app"/*.dylib; do
  [ -e "$item" ] || continue
  sign "$item"
done
# Inside out: the app's signature seals the extension, so the extension is signed first, with its own profile.
cp "$HERE/profiles/widget.mobileprovision" "$appex/embedded.mobileprovision"
sign --entitlements "$tmp/widget.plist" "$appex"
cp "$HERE/profiles/app.mobileprovision" "$app/embedded.mobileprovision"
sign --entitlements "$tmp/app.plist" "$app"
codesign --verify --deep --strict "$app" >> "$LOGS/sign.log" 2>&1 || { tail -5 "$LOGS/sign.log"; exit 1; }
echo "signed"

if ! xcrun devicectl device install app --device "$PHONE_UDID" "$app" > "$LOGS/install.log" 2>&1; then
  tail -5 "$LOGS/install.log" | sed "s/$PHONE_UDID/<iPhone>/g"
  echo "install failed: is the iPhone unlocked and on the Mac's Wi-Fi?"
  exit 1
fi
installed=$(xcrun devicectl device info apps --device "$PHONE_UDID" --bundle-id "$BUNDLE" 2>/dev/null \
  | grep -oE "[0-9]+\.[0-9]+(\.[0-9]+)? +[0-9]+" | head -1 || true)
echo "installed on the iPhone: $installed (this build: $build, $CONFIG)"
[ "${installed##* }" = "$build" ] || { echo "the iPhone doesn't report this build"; exit 1; }
"""

COMPILE = r"""
xbuild "$CONFIG" generic/platform=iOS CODE_SIGNING_ALLOWED=NO DEVELOPMENT_TEAM= ENABLE_DEBUG_DYLIB=NO
"""

SIM = r"""
name="__NAME__"
# simctl boots the device without Simulator.app, so nothing shows on the Mac's screen; a window that appears anyway
# is closed again, unless the app was already open before this run.
gui_before=$(pgrep -x Simulator || true)
udid=$(xcrun simctl list devices available | sed -nE "s/^ *$name \(([0-9A-F-]+)\).*/\1/p" | head -1)
if [ -z "$udid" ]; then
  runtime=$(xcrun simctl list runtimes | sed -nE 's/^iOS .* - (com\.apple\.CoreSimulator\.SimRuntime\.iOS-[0-9-]+)$/\1/p' | tail -1)
  udid=$(xcrun simctl create "$name" "__TYPE__" "$runtime")
fi
xcrun simctl bootstatus "$udid" -b > /dev/null
xcrun simctl status_bar "$udid" override --time 9:41 --batteryLevel 100 --batteryState charged \
  --cellularBars 4 --wifiBars 3 > /dev/null 2>&1 || true
# Ad-hoc signed rather than unsigned, so the keychain group the app reads still embeds.
xbuild Debug "id=$udid" CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=YES
xcrun simctl terminate "$udid" __BUNDLE__ > /dev/null 2>&1 || true
xcrun simctl install "$udid" "$HERE/DerivedData/Build/Products/Debug-iphonesimulator/DailyStore.app"
mkdir -p "$HERE/shots"
rm -f "$HERE/shots"/*.png
shoot() {
  local shot=$1 wait=$2; shift 2
  xcrun simctl terminate "$udid" __BUNDLE__ > /dev/null 2>&1 || true
  xcrun simctl launch "$udid" __BUNDLE__ -DemoData YES __QUIET__ "$@" > /dev/null
  sleep "$wait"
  xcrun simctl io "$udid" screenshot "$HERE/shots/$shot.png" > /dev/null 2>&1
  echo "  $shot"
}
__SHOOTS__
xcrun simctl terminate "$udid" __BUNDLE__ > /dev/null 2>&1 || true
if [ -z "$gui_before" ] && pgrep -x Simulator > /dev/null; then
  killall Simulator > /dev/null 2>&1 || true
  echo "warning: Simulator.app opened on the Mac's screen during the run; closed it"
fi
echo "shot on $name"
"""

STOP = r"""
set -euo pipefail
udid=$(xcrun simctl list devices | sed -nE "s/^ *__NAME__ \(([0-9A-F-]+)\) \(Booted\).*/\1/p" | head -1)
if [ -n "$udid" ]; then
  xcrun simctl shutdown "$udid"
  echo "__NAME__ shut down"
else
  echo "__NAME__ is not running"
fi
"""


def git(*args: str, env: dict[str, str] | None = None) -> str:
    return subprocess.run(["git", *args], cwd=ROOT, env=env, capture_output=True, text=True, check=True).stdout.strip()


def working_tree() -> str:
    """The working tree as it is, new files included, as a tree object."""
    with tempfile.TemporaryDirectory() as tmp:
        index = Path(tmp) / "index"
        shutil.copyfile(ROOT / git("rev-parse", "--git-path", "index"), index)
        env = {**os.environ, "GIT_INDEX_FILE": str(index)}
        git("add", "-A", env=env)
        return git("write-tree", env=env)


def push(wip: bool = False) -> None:
    if wip:
        tree, label = working_tree(), "working tree"
        print("building the working tree, not HEAD", file=sys.stderr)
    else:
        tree, label = git("rev-parse", "HEAD^{tree}"), git("rev-parse", "--short", "HEAD")
        if git("status", "--porcelain", "--untracked-files=no"):
            print("note: uncommitted changes are not in this build", file=sys.stderr)
    # The Mac builds files, not history: a parentless snapshot keeps the push to one commit, and keeps history that
    # the pre-push hook would refuse off a second remote.
    commit = git("commit-tree", tree, "-m", f"build of {label}")
    subprocess.run(["git", "push", "-q", "--force", "mac", f"{commit}:refs/heads/build"], cwd=ROOT, check=True)


def launch_args(parser: argparse.ArgumentParser, args: argparse.Namespace) -> str:
    text = f"-DemoTab {args.demo_tab}" if args.demo_tab else ""
    for pair in args.arg:
        key, _, value = pair.partition("=")
        # The values go into a bash script unquoted.
        if not key.isalnum() or not value or not all(c.isalnum() or c in ".,_-:" for c in value):
            parser.error(f"--arg {pair}: KEY=VALUE with letters and digits (value also '.,_-:')")
        text += f" -{key} {value}"
    return text.strip()


def fetch_shots(names: list[str]) -> None:
    SHOTS.mkdir(parents=True, exist_ok=True)
    remote = " ".join(f"mac:.mac-dev/dailystore/shots/{name}.png" for name in names)
    subprocess.run(["scp", "-q", "-o", "BatchMode=yes", *remote.split(), str(SHOTS)], check=True)
    for name in names:
        print(SHOTS / f"{name}.png")


def on_mac(script: str, kind: str = "build") -> None:
    # Bytes, not text: on Windows a text pipe sends \r\n, and bash then reads `set -e\r`.
    result = subprocess.run(["ssh", "-o", "BatchMode=yes", "mac", "~/.mac-dev/bin/mac-run", kind],
                            input=script.encode())
    if result.returncode:
        sys.exit(result.returncode)


def run_sim(shots: list[tuple[str, int, str]], wip: bool) -> None:
    # Asked before HEAD is pushed, so a Mac that runs no simulator turns it down at once.
    on_mac("true", "sim")
    push(wip)
    name, device_type = SIMULATOR
    shoots = "\n".join(f"shoot {shot} {wait} {launch}" for shot, wait, launch in shots)
    script = (SIM.replace("__NAME__", name).replace("__TYPE__", device_type).replace("__BUNDLE__", BUNDLE_ID)
              .replace("__QUIET__", QUIET).replace("__SHOOTS__", shoots))
    on_mac(PREPARE + script, "sim")
    fetch_shots([shot for shot, _, _ in shots])


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    sim = commands.add_parser("sim")
    sim.add_argument("--demo-tab", choices=DEMO_TABS, help="open on this screen")
    sim.add_argument("--arg", action="append", default=[], metavar="KEY=VALUE", help="an extra -KEY VALUE launch argument")
    sim.add_argument("--wait", type=int, default=40,
                     help="seconds between launch and the screenshot (the first launch downloads the catalog)")
    sim.add_argument("--name", help="the screenshot's file name, without .png")
    sim.add_argument("--wip", action="store_true", help="the working tree as it is, not the committed HEAD")
    shots = commands.add_parser("shots")
    shots.add_argument("--only", help="comma-separated screen names, as 02-today,11-matches")
    shots.add_argument("--wip", action="store_true", help="the working tree as it is, not the committed HEAD")
    for command in ("build", "phone"):
        made = commands.add_parser(command)
        made.add_argument("--debug", action="store_true", help="the Debug build, which has the demo data")
        made.add_argument("--wip", action="store_true", help="the working tree as it is, not the committed HEAD")
    commands.add_parser("stop")
    args = parser.parse_args()

    if args.command == "stop":
        on_mac(STOP.replace("__NAME__", SIMULATOR[0]), "sim")
    elif args.command in ("build", "phone"):
        push(args.wip)
        config = "Debug" if args.debug else "Release"
        steps = PHONE if args.command == "phone" else COMPILE
        on_mac(PREPARE + f"BUNDLE={BUNDLE_ID}\nCONFIG={config}\n" + steps)
    elif args.command == "shots":
        chosen = list(CHECK_SHOTS)
        if args.only:
            wanted = set(args.only.split(","))
            unknown = wanted - {shot for shot, _, _ in CHECK_SHOTS}
            if unknown:
                parser.error(f"--only: no screen named {', '.join(sorted(unknown))}")
            chosen = [entry for entry in CHECK_SHOTS if entry[0] in wanted]
        # The first launch after an install also downloads the catalog, hence the longer first wait.
        first, wait, launch = chosen[0]
        chosen[0] = (first, max(wait, 40), launch)
        run_sim(chosen, args.wip)
    else:
        shot = args.name or args.demo_tab or "launch"
        if not all(c.isalnum() or c in "._-" for c in shot):
            parser.error("--name: letters, digits, '.', '_' and '-' only")
        run_sim([(shot, args.wait, launch_args(parser, args))], args.wip)


if __name__ == "__main__":
    main()
