#!/bin/bash
set -euo pipefail
out="$PWD/results"; mkdir -p "$out"
xcodebuild -version
xcrun simctl list runtimes
xcrun simctl list devices available | grep 'Apple TV'
df -h .
tv=$(xcrun simctl list devices available -j | python3 -c 'import json,sys; print([d["udid"] for r,ds in sorted(json.load(sys.stdin)["devices"].items(),reverse=True) if "tvOS" in r for d in ds if d["name"]=="Apple TV 4K (3rd generation)"][0])')
xcrun simctl boot "$tv"
cd iosApp
command -v xcodegen || HOMEBREW_NO_AUTO_UPDATE=1 brew install xcodegen
xcodegen generate
args=(-scheme SiloTV -project Silo.xcodeproj -destination "id=$tv" -derivedDataPath "$RUNNER_TEMP/Derived" CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- -parallel-testing-enabled NO)
xcodebuild build-for-testing "${args[@]}" -quiet 2>&1 | tee "$out/build.log" | grep -E 'error:|failed|BUILD |TEST ' || { tail -30 "$out/build.log"; test -f "$RUNNER_TEMP/Derived/Build/Products/Debug-appletvsimulator/SiloTV.app/SiloTV"; }
app="$RUNNER_TEMP/Derived/Build/Products/Debug-appletvsimulator/SiloTV.app"
xcrun simctl bootstatus "$tv" -b
xcrun simctl install "$tv" "$app"
xcrun simctl launch "$tv" org.siloserver.silo
for i in 1 2 3; do
  sleep 4
  xcrun simctl io "$tv" screenshot "$out/setup-$i.png"
done
xcrun simctl terminate "$tv" org.siloserver.silo || true
xcodebuild test-without-building "${args[@]}" -resultBundlePath "$RUNNER_TEMP/tvos.xcresult" > "$out/test.log" 2>&1 || { tail -50 "$out/test.log"; exit 1; }
tail -10 "$out/test.log"
