#!/bin/bash
set -euo pipefail
out=$1
tv=$2
dd=$3
xcrun simctl bootstatus "$tv" -b
args=(-xctestrun "$dd"/Build/Products/*.xctestrun -destination "id=$tv"
      -parallel-testing-enabled NO -testLanguage en -testRegion US)
for name in ${TESTS:-Sweep Steady Collections}; do
    [[ "$name" =~ ^[a-zA-Z0-9]+$ ]]
    folder="$out/$name"
    mkdir "$folder"
    if ! xcodebuild test-without-building "${args[@]}" -resultBundlePath "$folder/run.xcresult" \
        -only-testing:LabUI/LabUI/test"$name" >"$folder/test.log" 2>&1; then
        tail -24 "$folder/test.log"
        exit 1
    fi
    grep '^Test Case .* passed (' "$folder/test.log"
    container=$(xcrun simctl get_app_container "$tv" org.siloserver.silo data)
    # MenuActions starts the app once per card type. Keep both launches.
    results=()
    while IFS= read -r file; do
        results+=("$container/Library/Caches/$file")
    done < <(grep -Eo 'lab-[0-9A-F-]{36}\.json' "$folder/test.log" | awk '!seen[$0]++')
    expected=1
    if [[ "$name" = MenuActions ]]; then expected=2; fi
    if [[ ${#results[@]} != "$expected" ]]; then
        echo "Expected $expected lab launches for $name." >&2
        exit 1
    fi
    if [[ "$name" = MenuActions ]]; then
        cp "${results[0]}" "$folder/posters.json"
        python3 "$(dirname "$0")/report.py" "$folder/posters.json"
    fi
    cp "${results[$((expected-1))]}" "$folder/results.json"
    if [[ ! "$name" =~ ^(Sweep|FastRow|FastVertical|Discovery)$ ]]; then
        xcrun xcresulttool export attachments --path "$folder/run.xcresult" \
            --output-path "$folder/images" --filter 'proof-*' >/dev/null
    fi
    python3 "$(dirname "$0")/report.py" "$folder/results.json"
done
