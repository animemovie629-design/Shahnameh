#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
ویراستار املایی شاهنامه — اسکن و اصلاح خودکار غلط‌های رایج املایی.

فایل‌های هدف: assets/characters.json، updates.json و lib/main.dart
غلط‌های پوشش‌داده‌شده: سوهراب←سهراب، اسفندایر←اسفندیار، افرسایاب←افراسیاب،
طهمینه←تهمینه، گشتاسب←گشتاسپ، لهراسب←لهراسپ + یکسان‌سازی «ي/ك» عربی با «ی/ک» فارسی.

استفاده:
    python fix_typos.py            # اصلاح همهٔ فایل‌های هدف
    python fix_typos.py --check    # فقط گزارش؛ اگر غلطی باشد کد خروج ۱ می‌شود
"""
import json
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent

TARGETS = [
    REPO / "assets" / "characters.json",
    REPO / "updates.json",
    REPO / "lib" / "main.dart",
]

TYPO_FIXES = [
    ("سوهراب", "سهراب"),
    ("اسفندایر", "اسفندیار"),
    ("افرسایاب", "افراسیاب"),
    ("طهمینه", "تهمینه"),
    ("گشتاسب", "گشتاسپ"),
    ("لهراسب", "لهراسپ"),
    ("ي", "ی"),  # ی عربی
    ("ك", "ک"),  # ک عربی
]


def fix_text(text: str):
    total = 0
    for bad, good in TYPO_FIXES:
        total += text.count(bad)
        text = text.replace(bad, good)
    return text, total


def main() -> int:
    check_only = "--check" in sys.argv
    any_fix = False
    for path in TARGETS:
        if not path.exists():
            print(f"MISSING: {path}")
            continue
        raw = path.read_text(encoding="utf-8")
        fixed, count = fix_text(raw)
        if count:
            any_fix = True
            if not check_only:
                path.write_text(fixed, encoding="utf-8")
                # صحت JSON بعد از نوشتن
                if path.suffix == ".json":
                    json.loads(path.read_text(encoding="utf-8"))
            print(f"{'[check]' if check_only else '[fixed]'} {path.name}: {count} مورد")
        else:
            print(f"[ok] {path.name}: پاک")
    if check_only and any_fix:
        print("غلط املایی یافت شد — با اجرای «python fix_typos.py» اصلاح کنید.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
