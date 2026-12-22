#!/bin/bash
# Run from a checkout of the lab branch. Only instrument an exported copy.
set -euo pipefail
cd "$(dirname "$0")"/..
revision=$(git rev-parse --verify --end-of-options "${1:?Pass a commit or branch name}^{commit}")
out=${2:-"$PWD/output/tvos-lab/$revision"}
mkdir -p "$out"
out=$(cd "$out" && pwd)
if [[ -n "$(find "$out" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
    echo "Choose a fresh output directory." >&2
    exit 2
fi
base=$(mktemp -d "${TMPDIR:-/tmp}/silo-tv.XXXXXXXX")
tv=''
function remove_lab_resources() {
    if [[ -n "$tv" ]]; then
        xcrun simctl shutdown "$tv" >/dev/null 2>&1 || true
        xcrun simctl delete "$tv"
    fi
    rm -rf "$base"
}
trap remove_lab_resources EXIT
xcodebuild -version | tee "$out/toolchain.txt"
echo "$revision" | tee "$out/revision.txt"
git archive "$revision" | tar -x -C "$base"
touch "$base/.silo-test-copy"
scripts="$PWD/scripts/lab"
cd "$base"
python3 "$scripts/prepare.py"
cd iosApp
xcodegen generate
device=${DEVICE:-com.apple.CoreSimulator.SimDeviceType.Apple-TV-4K-3rd-generation-4K}
runtime=${RUNTIME:-com.apple.CoreSimulator.SimRuntime.tvOS-27-2}
tv=$(xcrun simctl create "Silo temporary lab" "$device" "$runtime")
xcrun simctl boot "$tv"
echo "$device $runtime" >>"$out/toolchain.txt"
dd="$base/DerivedData"
args=(-scheme Lab -configuration Release -project Silo.xcodeproj -destination "id=$tv"
      -derivedDataPath "$dd" CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=-
      ONLY_ACTIVE_ARCH=YES -parallel-testing-enabled NO -jobs "${JOBS:-4}")
if [[ -n "${PACKAGES:-}" ]]; then args+=(-clonedSourcePackagesDirPath "$PACKAGES"); fi
if ! xcodebuild build-for-testing "${args[@]}" > "$out/build.log" 2>&1; then
    tail -30 "$out/build.log"
    exit 1
fi
bash "$scripts/check-ui.sh" "$out" "$tv" "$dd"
