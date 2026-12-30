#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""به‌روزرسانی تست دسته‌های دانشنامه از ۸ به ۱۱ (yazatas/houses/concepts)."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "test" / "features_v5_test.dart"


def main() -> None:
    if not TARGET.is_file():
        print("  [=] features_v5_test.dart نیست — رد")
        return
    t = TARGET.read_text(encoding="utf-8")
    orig = t
    t = t.replace(
        "expect(kCharacterCategories.length, 8);",
        "expect(kCharacterCategories.length, 11);",
    )
    # برچسب دیوها: در دادهٔ فعلی «دیوان» است نه «دشمنان»
    t = t.replace(
        "expect(kCharacterCategories['demons'], contains('دشمنان'));",
        "expect(kCharacterCategories['demons'], contains('دیوان'));",
    )
    marker = "expect(kCharacterCategories['mythical'], contains('شگفت'));"
    extra = (
        marker
        + "\n      expect(kCharacterCategories['yazatas'], contains('امشاسپندان'));"
        + "\n      expect(kCharacterCategories['houses'], contains('خاندان'));"
        + "\n      expect(kCharacterCategories['concepts'], contains('مفاهیم'));"
    )
    if marker in t and "yazatas" not in t.split(marker, 1)[1][:200]:
        t = t.replace(marker, extra, 1)
    if t != orig:
        TARGET.write_text(t, encoding="utf-8")
        print("OK: features_v5_test.dart → 11 دسته")
    else:
        print("[=] features_v5_test.dart از قبل هماهنگ است")


if __name__ == "__main__":
    main()
