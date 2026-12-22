#!/bin/bash
set -eo pipefail
out="$1"; tv="$2"; dd="$3"; conf="$4"
mkdir -p "$out"
args=(-project Silo.xcodeproj -scheme Lab -configuration "$conf" -destination "id=$tv" -derivedDataPath "$dd" -parallel-testing-enabled NO -testLanguage en -testRegion US CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- ONLY_ACTIVE_ARCH=YES)
if [[ -n "${PACKAGES:-}" ]]; then args+=(-clonedSourcePackagesDirPath "$PACKAGES"); fi
xcrun simctl bootstatus "$tv" -b
status=0
for test in ${TESTS:-Rows Grid}; do
    bundle="$out/$test.xcresult"
    if [[ -n "${RECORD:-}" ]]; then
        xcrun simctl io "$tv" recordVideo --codec=h264 "$out/$test.mp4" > "$out/record.log" 2>&1 &
        pid=$!
    fi
    xcodebuild test-without-building "${args[@]}" -resultBundlePath "$bundle" -only-testing:LabUI/LabUI/test"$test" > "$out/$test.log" 2>&1 || status=1
    if [[ -n "${RECORD:-}" ]]; then kill -INT "$pid" || true; wait "$pid" || true; fi
    tail -18 "$out/$test.log"
    container=$(xcrun simctl get_app_container "$tv" org.siloserver.silo data || true)
    cp "$container/Library/Caches/lab.json" "$out/$test.json" || status=1
    xcrun xcresulttool export attachments --path "$bundle" --output-path "$out/$test-shots" --filter "proof-*" || true
    if [[ -f "$out/$test-shots/manifest.json" ]]; then
        python3 - "$out/$test-shots" <<'PY'
import sys,json,pathlib
p=pathlib.Path(sys.argv[1])
for group in json.loads((p/'manifest.json').read_text()):
    for a in group['attachments']:
        name=a['suggestedHumanReadableName']
        if 'proof-' in name:
            (p/a['exportedFileName']).rename(p.parent/(name.split('_')[0].removesuffix('.png')+'.png'))
PY
    fi
done
exit "$status"
