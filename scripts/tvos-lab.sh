#!/bin/bash
set -euo pipefail
out="$PWD/results"; mkdir -p "$out"
if test -d /Applications/Xcode_27.2.app; then export DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer; fi
xcodebuild -version
xcrun simctl list runtimes
xcrun simctl list devices available | grep 'Apple TV'
df -h .
tv=$(xcrun simctl create "Silo Lab" com.apple.CoreSimulator.SimDeviceType.Apple-TV-4K-2nd-generation-4K com.apple.CoreSimulator.SimRuntime.tvOS-27-2 || xcrun simctl list devices available -j | python3 -c 'import json,sys; print([d["udid"] for r,ds in sorted(json.load(sys.stdin)["devices"].items(),reverse=True) if "tvOS" in r for d in ds if "Apple TV 4K" in d["name"] and "1080p" not in d["name"]][0])')
xcrun simctl boot "$tv"
python3 scripts/lab/prepare.py
cd iosApp
command -v xcodegen || HOMEBREW_NO_AUTO_UPDATE=1 brew install xcodegen
xcodegen generate
dd="$RUNNER_TEMP/Derived"
conf=Debug
args=(-scheme Lab -configuration "$conf" -project Silo.xcodeproj -destination "id=$tv" -derivedDataPath "$dd" CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- ONLY_ACTIVE_ARCH=YES -parallel-testing-enabled NO)
xcodebuild build-for-testing "${args[@]}" -quiet > "$RUNNER_TEMP/build.log" 2>&1 || { grep -C2 'error:' "$RUNNER_TEMP/build.log" | head -100; tail -30 "$RUNNER_TEMP/build.log"; exit 1; }
bash ../scripts/lab/check-ui.sh "$RUNNER_TEMP/proof" "$tv" "$dd" "$conf" || status=1
find "$RUNNER_TEMP/proof" -maxdepth 1 -type f -exec cp {} "$out/" \;
ls -lh "$out"
exit "${status:-0}"
