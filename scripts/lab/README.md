# SiloTV browsing comparison

This branch holds an optional simulator fixture for the tvOS browsing patch. The app branches contain no benchmark data, fixture, instrumentation or generated project.

## Run a comparison

I tested with Xcode 27.2 (27B52), the tvOS 27.2 simulator runtime on Apple silicon, XcodeGen 2.45.4 and Python 3. Use a full checkout so both app revisions are available. The first run downloads the project's Swift packages.

```sh
git clone --branch lab/tvos-simulator https://github.com/cyril94440/silo-apple.git silo-tv-comparison
cd silo-tv-comparison
out=$(mktemp -d)
export TESTS="Sweep Steady Collections Scope"
bash scripts/tvos-lab.sh f3337d0d "$out/before"
bash scripts/tvos-lab.sh d66af3af "$out/after"
for test in Sweep Steady Collections Scope; do
    python3 scripts/lab/report.py "$out/before/$test/results.json" "$out/after/$test/results.json"
done
```

The runner uses `git archive`, injects counters into the exported copy, generates the project and builds Release for a new Apple TV 4K simulator. It removes that simulator and the temporary source copy on exit. Each output folder retains the revision, build and test logs, JSON measurements and XCTest results. Captures are in the test's `images` directory. Its manifest maps the generated filenames to the named steps.

Use a new output directory for each run. You can set `DEVICE` and `RUNTIME` to identifiers from `xcrun simctl list`, and `PACKAGES` to an absolute Swift package cache path. The injection points target these two revisions. A missing source anchor stops setup.

## Scenarios

The fixture creates twelve rows of twenty films or episodes, three rows of collections, and a separate grid of 601 items. It supplies generated JPEGs through a URL protocol for `fixtures.invalid`. The app needs no account or media server.

| Test | What to check |
| --- | --- |
| Sweep | Two passes of 12 right and 12 left per row, then down to the next of three rows. There are 146 directional presses and one initial focus event. No screenshots during motion. |
| Steady | Paced remote input, vertical moves, long Select and menu dismissal. Compare 14 checkpoints and the ordered focus events. |
| Collections, Scope | Traverse three collection rows. On one unchanged collection, check the routes for movies, series and no filter. |
| Mutation, ThumbMutation, MenuActions | Change the action under stable IDs, update progress, remove and reorder items, recover focus and use the watched menu. |
| Grid, Long, French, Rows | Browse the grid, reach both ends of a longer feed, open a French menu, or repeat the row checks without the extra per-press pauses. |

## Read the measurements

`counts` records evaluations of SwiftUI view bodies. Add `poster` and `thumb` for the card total. `focus` contains observations from the row handler, including the first focused card. The same final card can hide skipped intermediate positions. Compare the full sequence. A missing observation alone does not establish a lost remote event.

`us.frame` contains intervals between display link timestamps in microseconds, sampled for 320 ms after each focus event. These callbacks can run late. Use Instruments on hardware for presentation timing. Simulator timing varies with the host and the instrumentation itself adds work. The runner does not access or modify a paired Apple TV.
