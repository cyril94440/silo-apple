"""Summarize SwiftUI work and compare ordered observations from the same scenario."""

import json
import math
import sys
from pathlib import Path


def ordered_matches(observed, expected):
    """Length of the longest common subsequence, allowing skipped and extra IDs."""
    previous = [0] * (len(expected) + 1)
    for key in observed:
        current = [0]
        for i, other in enumerate(expected):
            if key == other:
                current.append(1 + previous[i])
            else:
                current.append(max(previous[i + 1], current[-1]))
        previous = current
    return previous[-1]


def report(path, first):
    result = json.loads(path.read_text())
    focus = result["focus"]
    counts = result["counts"]
    frames = sorted(result["us"].get("frame", []))
    print(path)
    print(len(focus), "focus events", counts)
    if first is not None:
        print("Same ordered focus events as the first file", first == focus)
    if path.parent.name == "Sweep":
        lap = list(range(1, 13)) + list(range(11, -1, -1))
        expected = [
            f"id-{start + step}" for start in (0, 20, 40) for step in [0] + lap * 2
        ]
        if not focus or focus[0] != expected[0]:
            raise ValueError("Sweep should start on the first card")
        matches = ordered_matches(focus[1:], expected[1:])
        print(
            f"{matches}/146 matched positions after initial focus, "
            f"{len(focus) - 1 - matches} extra events, last card {focus[-1]}"
        )
        print(counts.get("thumb", 0) + counts.get("poster", 0), "card evaluations")
    if path.parent.name == "Steady":
        # The first three Right presses move between already visible cards.
        events = result["events"][:4]
        if [event["key"] for event in events] == ["id-0", "id-1", "id-2", "id-3"]:
            before, after = events[0]["counts"], events[3]["counts"]
            delta = {
                name: after.get(name, 0) - before.get(name, 0)
                for name in ("row", "thumb", "caption")
            }
            print("First three moves, evaluations since initial focus", delta)
        else:
            print("The initial sequence differs, skipping the three-move comparison")
    if frames:
        p95 = frames[math.ceil(len(frames) * 0.95) - 1]
        print(
            f"{len(frames)} display link intervals, "
            f"{sum(t > 25000 for t in frames)} above 25 ms, p95 {p95 / 1000:.2f} ms"
        )
    return focus


if __name__ == "__main__":
    if not sys.argv[1:]:
        sys.exit("Pass one or more result files for the same scenario.")
    initial = None
    for name in sys.argv[1:]:
        observed = report(Path(name), initial)
        if initial is None:
            initial = observed
