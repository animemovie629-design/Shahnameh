#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""\u0627\u0641\u0632\u0648\u062f\u0646 \u0634\u0646\u0627\u0633\u0647\u0654 \u062b\u0627\u0628\u062a \u06af\u0646\u062c\u0648\u0631 (cats) \u0628\u0647 \u0627\u0631\u062c\u0627\u0639\u200c\u0647\u0627\u06cc \u062f\u0627\u0633\u062a\u0627\u0646\u0650 \u0645\u06a9\u0627\u0646\u200c\u0647\u0627\u06cc \u0646\u0642\u0634\u0647.

\u0647\u0631 \u0639\u0636\u0648 \u00ab\u0633\u062a\u0648\u0631\u06cc\u0633\u00bb \u0627\u0632 \u0631\u0634\u062a\u0647\u0654 \u0633\u0627\u062f\u0647 \u0628\u0647 \u0634\u06cc\u0621 {\"t\": \u0639\u0646\u0648\u0627\u0646 \u062a\u0648\u0635\u06cc\u0641\u06cc, \"cats\": [catId]} \u062a\u0628\u062f\u06cc\u0644
\u0645\u06cc\u200c\u0634\u0648\u062f\u061b \u0627\u0633\u06a9\u06cc\u0645\u0627\u06cc \u0642\u062f\u06cc\u0645\u06cc \u0647\u0645 \u0627\u0646\u062a\u0632\u0627\u0645\u06cc \u067e\u0634\u062a\u06cc\u0628\u0627\u0646\u06cc \u0645\u06cc\u200c\u0634\u0648\u062f. \u0634\u0646\u0627\u0633\u0647\u200c\u0647\u0627 \u0627\u0632 \u0641\u0647\u0631\u0633\u062a \u0648\u0627\u0642\u0639\u06cc \u0641\u0631\u0632\u0646\u062f\u0627\u0646
\u062f\u0633\u062a\u0647\u0654 \u06f3\u06f3 \u06af\u0646\u062c\u0648\u0631 \u06af\u0631\u0641\u062a\u0647 \u0634\u062f\u0647\u200c\u0627\u0646\u062f (api.ganjoor.net/api/ganjoor/cat/33).
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "map_places.json")

# \u0646\u06af\u0627\u0634\u062a: \u0634\u0646\u0627\u0633\u0647\u0654 \u0645\u06a9\u0627\u0646 \u2192 [catId \u0628\u0631\u0627\u06cc \u0647\u0631 \u0639\u0646\u0648\u0627\u0646 \u0628\u0647 \u062a\u0631\u062a\u06cc\u0628 \u0645\u0648\u062c\u0648\u062f \u062f\u0631 \u0641\u0627\u06cc\u0644]
# 45=کیقباد، 46=کیکاووس/مازندران (هفت‌خوان)، 41=منوچهر (ولادت رستم)
MAPPING = {
    "iranvij": [35, 36, 38],
    "alborz": [41, 41, 45],
    "damavand": [40, 40],
    "mazandaran_myth": [46, 46],
    "zabolestan": [41, 41, 62],
    "kabolestan": [41, 62],
    "samangan": [48, 48],
    "jayhoon": [41, 49, 50],
    "siyavashgerd": [49, 49, 57],
    "hamoun": [45, 62],
    "balkh": [58, 59, 59],
    "toos": [55, 34],
    "estakhr": [38, 66, 69],
    "ray": [88, 88],
    "tisfoon": [86, 86, 88],
    "jondishapur": [77, 77],
}

VALID_GANJOOR_IDS = {
    34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50,
    51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67,
    68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 79, 80, 81, 82, 83, 84, 85,
    86, 87, 88, 89, 90, 92, 93, 94,
}


def main() -> None:
    with open(SRC, "r", encoding="utf-8") as f:
        data = json.load(f)

    used = set()
    for place in data["places"]:
        pid = place["id"]
        raw_stories = place.get("stories") or []
        cats = MAPPING.get(pid)
        if cats is None:
            raise SystemExit(f"\u0647\u06cc\u0686 \u0646\u06af\u0627\u0634\u062a\u06cc \u0628\u0631\u0627\u06cc {pid} \u062a\u0639\u0631\u06cc\u0641 \u0646\u0634\u062f\u0647")
        if len(cats) != len(raw_stories):
            raise SystemExit(
                f"{pid}: \u062a\u0639\u062f\u0627\u062f \u0646\u06af\u0627\u0634\u062a ({len(cats)}) \u0628\u0627 \u0639\u0646\u0627\u0648\u06cc\u0646 ({len(raw_stories)}) \u06cc\u06a9\u06cc \u0646\u06cc\u0633\u062a")
        refs = []
        for i, item in enumerate(raw_stories):
            cat = cats[i]
            if cat not in VALID_GANJOOR_IDS:
                raise SystemExit(f"{pid}: catId \u0646\u0627\u0645\u0639\u062a\u0628\u0631 {cat} \u062f\u0631 \u062c\u0627\u06cc\u06af\u0627\u0647 {i}")
            if isinstance(item, dict):
                # idempotent: \u0627\u0631\u062c\u0627\u0639 \u0634\u06cc\u0621\u200c\u0627\u06cc\u0650 \u0645\u0648\u062c\u0648\u062f \u0641\u0642\u0637 \u0628\u0627 \u0634\u0646\u0627\u0633\u0647\u0654 \u062f\u0631\u0633\u062a \u0647\u0645\u200c\u0633\u0627\u0646\u06cc \u0645\u06cc\u200c\u0634\u0648\u062f
                item.setdefault("t", "")
                item["cats"] = [cat]
                title = item["t"]
            else:
                title = str(item)
                item = {"t": title, "cats": [cat]}
            refs.append(item)
            used.add(cat)
        place["stories"] = refs
        place["storyCats"] = sorted(set(cats))
        print(f"{pid}: {list(zip([r['t'] for r in refs], cats))}")

    unknown = used - VALID_GANJOOR_IDS
    if unknown:
        raise SystemExit(f"\u0634\u0646\u0627\u0633\u0647\u200c\u0647\u0627\u06cc \u0628\u06cc\u0631\u0648\u0646 \u0627\u0632 \u0641\u0647\u0631\u0633\u062a \u06af\u0646\u062c\u0648\u0631: {unknown}")

    with open(SRC, "w", encoding="utf-8", newline="") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(f"OK \u2014 {len(used)} \u062f\u0633\u062a\u0647\u0654 \u06af\u0646\u062c\u0648\u0631 \u0628\u0647 \u0646\u0642\u0634\u0647 \u06af\u0631\u0647 \u062e\u0648\u0631\u062f.")


if __name__ == "__main__":
    main()
