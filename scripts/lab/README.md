# Compare SiloTV browsing on a simulator

This branch holds an optional test fixture for the tvOS browsing patch. The app branches contain no benchmark data, fixture, instrumentation or generated project.

## Run a comparison

I used Xcode 27.2 (27B52), the tvOS 27.2 simulator runtime on Apple silicon, XcodeGen 2.45.4 and Python 3. Use a full checkout so both app revisions are available. The first run downloads the project's Swift packages.

```sh
git clone --branch lab/tvos-simulator https://github.com/cyril94440/silo-apple.git silo-tv-comparison
cd silo-tv-comparison
out=$(mktemp -d)
export TESTS="Sweep Steady Collections Scope"
bash scripts/tvos-lab.sh 52d71443 "$out/before"
bash scripts/tvos-lab.sh 36bcd860 "$out/after"
for test in Sweep Steady Collections Scope; do
    python3 scripts/lab/report.py "$out/before/$test/results.json" "$out/after/$test/results.json"
done
```

Both revisions include [#1517](https://github.com/Silo-Server/silo-apple/pull/1517) and [#1528](https://github.com/Silo-Server/silo-apple/pull/1528). Commit `52d71443` is the parent of the patch. The two hardware builds used `f3337d0d` and `a39c6e6d`. The latter precedes the correction to the backdrop in right-to-left layouts. You can substitute those revisions to run them on the simulator. The fixture bypasses sign-in and profile selection.

The runner uses `git archive`, injects counters into the exported copy, generates the project and builds Release for a new Apple TV 4K simulator. It removes that simulator and the temporary source copy on exit. Each output folder retains the revision, build and test logs, JSON measurements and XCTest results. The `images` directory in each captured scenario contains a manifest that maps attachments to named steps.

Use a new output directory for each run. You can set `DEVICE` and `RUNTIME` to identifiers from `xcrun simctl list`, and `PACKAGES` to an absolute Swift package cache path. The default build runs up to four jobs. Set `JOBS` to change this limit. The injection points target these revisions. A missing source anchor stops setup.

## Scenarios

The fixture creates twelve rows of twenty films or episodes, three rows of collections, and a separate grid of 601 items. It supplies generated JPEGs through a URL protocol for `fixtures.invalid`. The app needs no account or media server.

Set `TESTS` to the space-separated names you want before running each revision. The full comparison used this set.

```sh
export TESTS="Sweep Steady Collections Scope MenuActions French Mutation ThumbMutation Grid Long FastRow FastVertical Episodes Discovery Refresh Panes"
```

| Test | What to check |
| --- | --- |
| Sweep | Two passes of 12 right and 12 left per row, then down to the next of three rows. There are 146 directional presses and one initial focus event. No screenshots during motion. |
| Steady | Paced remote input, vertical moves, long Select and menu dismissal. Compare 14 checkpoints and the ordered focus events. |
| FastRow, FastVertical | Two passes of 14 right and 14 left, or two of 10 down and 10 up. The vertical test adds 130 ms between presses. |
| Collections, Scope | Traverse three collection rows. On one unchanged collection, check the routes for movies, series and no filter. |
| Mutation, ThumbMutation, MenuActions | Change the action under stable IDs, update progress, remove and reorder items, recover focus and use the watched menu. MenuActions writes both `posters.json` and `results.json`. |
| Grid, Long, French, Rows | Browse the grid, reach both ends of a longer feed, open a French menu, or repeat the row checks without the extra per-press pauses. |
| Episodes | Move through a 50-episode season. Select and Play show the chosen episode ID in the heading. |
| Discovery, Refresh | Traverse the Requests feed with repeated IDs in different rows. Refresh changes the displayed titles and removes a row. |
| Panes | Traverse playback and subtitle controls. The fixture skips account and diagnostics loading. |

## Read the measurements

`counts` records evaluations of SwiftUI view bodies. For Home, add `poster` and `thumb` for the card total and inspect `row` separately. Other scenarios use `collectionCard`, `episodeCard`, `requestCard`, `playback` and `subtitles`. Each total includes the initial render.

`focus` contains observations from the selection handler, including the first focused card. The same final card can hide skipped intermediate positions. Compare the full sequence. A missing observation alone does not establish a lost remote event. The report checks Sweep against all expected positions. For Steady it also shows the change in row, thumbnail and caption counts from the initial selection to the third Right press. These counters omit work after the fourth focus observation.

`us.frame` contains intervals between display link timestamps in microseconds, sampled for 320 ms after each focus event. These callbacks can run late. Use Instruments on hardware for presentation timing. Simulator timing varies with the host and the instrumentation itself adds work. The runner does not access or modify a paired Apple TV.
