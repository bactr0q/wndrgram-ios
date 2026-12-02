#!/bin/bash
#
# WndrGram for iOS — one-shot setup + build on macOS.
#
# This tree does not include the git submodules (webrtc, td, mtproto-engine,
# rules_apple, …). The script fetches upstream Telegram-iOS at the commit
# WndrGram is based on, pulls every submodule, copies the WndrGram sources from
# this folder on top, and builds for the simulator.
#
# Needs Apple Silicon and the Xcode of versions.json. Bazel and the Rust, Go,
# Lean and wasi-sdk toolchains are downloaded by the build itself.
#
# Usage (from this folder):
#   ./wndrgram-mac-build.sh            # set up (first run) + simulator build
#   ./wndrgram-mac-build.sh --device   # build for a real iPhone (see guide)
#
set -euo pipefail

UPSTREAM_URL="https://github.com/TelegramMessenger/Telegram-iOS.git"
UPSTREAM_COMMIT="4334a025cfdfcbf10ed5d98d5f07914797e7c19f" # 13.5
SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
WORK_DIR="${WNDRGRAM_WORK_DIR:-$HOME/WndrGram-iOS}"
CACHE_DIR="$HOME/telegram-bazel-cache"
MODE="sim"
if [ "${1:-}" = "--device" ]; then
    MODE="device"
fi

echo "==> Checking tools"
command -v git >/dev/null || { echo "git not found: install Xcode Command Line Tools (xcode-select --install)"; exit 1; }
command -v python3 >/dev/null || { echo "python3 not found"; exit 1; }
command -v xcodebuild >/dev/null || { echo "Xcode not found: install Xcode from the App Store"; exit 1; }
xcodebuild -version | sed -n 1p

EXPECTED_XCODE="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["xcode"])' "$SRC_DIR/versions.json")"
if [ "$(xcodebuild -version | sed -n 1p)" != "Xcode $EXPECTED_XCODE" ]; then
    echo "==> WARNING: this source expects Xcode $EXPECTED_XCODE (versions.json); building with another version anyway"
fi

if [ ! -d "$WORK_DIR/.git" ]; then
    echo "==> Creating $WORK_DIR"
    mkdir -p "$WORK_DIR"
    git -C "$WORK_DIR" init -q
    # `origin` must point at upstream: .gitmodules has a relative submodule URL.
    git -C "$WORK_DIR" remote add origin "$UPSTREAM_URL"
fi

echo "==> Fetching upstream Telegram-iOS $UPSTREAM_COMMIT (large on the first run)"
git -C "$WORK_DIR" fetch --depth 1 origin "$UPSTREAM_COMMIT"
# A previous run left the overlay (and maybe an older upstream) here: start
# from clean upstream sources. Build outputs are kept.
git -C "$WORK_DIR" checkout -q -f --detach "$UPSTREAM_COMMIT"
git -C "$WORK_DIR" clean -q -fd -e out -e build-input

echo "==> Fetching submodules"
git -C "$WORK_DIR" submodule sync -q --recursive
git -C "$WORK_DIR" submodule update --init --recursive --force --depth 1 --jobs 8

echo "==> Copying WndrGram sources on top"
# Submodule folders are empty in this tree, so they are excluded to keep the
# freshly fetched ones intact.
RSYNC_EXCLUDES=(--exclude '.git' --exclude '/bazel-*' --exclude '/build-input' --exclude '/out')
while IFS= read -r submodule; do
    RSYNC_EXCLUDES+=(--exclude "/$submodule")
done < <(git config -f "$WORK_DIR/.gitmodules" --get-regexp '\.path$' | awk '{ print $2 }')
rsync -a "${RSYNC_EXCLUDES[@]}" "$SRC_DIR/" "$WORK_DIR/"

cd "$WORK_DIR"

# Own api_id/api_hash from my.telegram.org. Telegram's official iOS keys
# require App Store-only app verification, so a re-signed build can't log in.
CONFIGURATION_PATH="build-system/appstore-configuration.json"
if [ -n "${WNDRGRAM_API_ID:-}" ] && [ -n "${WNDRGRAM_API_HASH:-}" ]; then
    # The key is kept out of the tree: a private temporary file, removed on exit
    # together with the copy Make.py generates from it.
    CONFIGURATION_PATH="$(mktemp -t wndrgram-configuration)"
    trap 'rm -f "$CONFIGURATION_PATH" "$WORK_DIR/build-input/configuration-repository/variables.bzl"' EXIT
    python3 - "$CONFIGURATION_PATH" <<'PY'
import json, os, sys
with open("build-system/appstore-configuration.json") as f:
    config = json.load(f)
config["api_id"] = os.environ["WNDRGRAM_API_ID"]
config["api_hash"] = os.environ["WNDRGRAM_API_HASH"]
with open(sys.argv[1], "w") as f:
    json.dump(config, f, indent=4)
PY
    echo "==> Using WndrGram api_id"
else
    echo "==> WARNING: WNDRGRAM_API_ID/WNDRGRAM_API_HASH not set, using the stock configuration"
fi

echo "==> Restoring executable bits and symlinks"
# This tree came from a zip made on Windows, so the copy above strips the
# executable bit from every build script; take the modes from upstream git.
git ls-files -s | awk '$1 == "100755" { print $4 }' | while IFS= read -r f; do
    if [ -f "$f" ]; then chmod +x "$f"; fi
done
# A Windows checkout also turns symlinks into text files.
git ls-files -s | awk '$1 == "120000" { print $4 }' | while IFS= read -r f; do
    git checkout -q -- "$f"
done

echo "==> Importing Telegram's test signing certificates into the keychain"
python3 build-system/Make/ImportCertificates.py --path build-system/fake-codesigning/certs

if [ "$MODE" = "sim" ]; then
    CONFIGURATION="debug_sim_arm64"
    echo "==> Building for the iOS Simulator (first build: 30-90 minutes)"
else
    CONFIGURATION="release_arm64"
    echo "==> Building an IPA for a real iPhone (first build: 30-90 minutes)"
fi

python3 -u build-system/Make/Make.py --overrideXcodeVersion     --cacheDir "$CACHE_DIR"     build     --continueOnError     --configurationPath "$CONFIGURATION_PATH"     --codesigningInformationPath build-system/fake-codesigning     --buildNumber=1     --configuration="$CONFIGURATION"

IPA="$(find -L bazel-out -path '*/bin/Telegram/Telegram.ipa' -newer "$SRC_DIR/wndrgram-mac-build.sh" 2>/dev/null | sed -n 1p || true)"
if [ -z "$IPA" ]; then
    IPA="$(find -L bazel-out -path "*/bin/Telegram/Telegram.ipa" 2>/dev/null | sed -n 1p || true)"
fi
if [ -z "$IPA" ]; then
    echo "Build finished but no Telegram.ipa was found under bazel-out"
    exit 1
fi
mkdir -p "$WORK_DIR/out"
cp "$IPA" "$WORK_DIR/out/WndrGram-$MODE.ipa"
echo
echo "==> Done: $WORK_DIR/out/WndrGram-$MODE.ipa"
if [ "$MODE" = "sim" ]; then
    echo "    Install into the booted simulator:"
    echo "      cd /tmp && rm -rf Payload && unzip -o \"$WORK_DIR/out/WndrGram-sim.ipa\" >/dev/null && xcrun simctl install booted /tmp/Payload/Telegram.app"
else
    echo "    Sign and install it on the iPhone with Sideloadly or AltStore (see the guide)."
fi
