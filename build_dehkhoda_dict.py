# -*- coding: utf-8 -*-
"""
build_dehkhoda_dict.py — لایهٔ لغت‌نامه دهخدا برای شاهنامه
=====================================================================
این اسکریپت بعد از fetch_shahnameh.py در CI اجرا می‌شود و واژه‌نامهٔ
آفلاین اپ را با لایهٔ «لغت‌نامه دهخدا» (دیتاست SQLite آزاد) غنی می‌کند.

منبع داده: github.com/M-Rajabi-dev/persian-dictionaries-sqlite (رلیز رسمی)
  جدول: words(id, word, meaning) — ۳۱۲٬۵۰۷ مدخل

لایه‌بندی نهایی واژه‌نامه:
  ۱) مدخل‌های دستی شاهنامه‌ای داخل fetch_shahnameh.py (اولویت مطلق)
  ۲) معانی دهخدا برای واژگان واقعی متن شاهنامه
  ۳) معانی فرهنگ معین (خروجی fetch_shahnameh.py) برای بقیهٔ واژه‌ها

هر خطا فقط باعث می‌شود این لایه رد شود و واژه‌نامهٔ معین سر جایش بماند؛
بیلد CI هرگز به خاطر این اسکریپت نمی‌شکند.
"""
import ast
import hashlib
import json
import re
import sqlite3
import time
import urllib.request

DEHKHODA_URL = (
    "https://github.com/M-Rajabi-dev/persian-dictionaries-sqlite/"
    "releases/download/latest/dehkhoda.sqlite"
)
DEHKHODA_SHA256 = "ac4530e3283c93a029c1401d009bec7c6fc9498d619b10b0ec9e7cef5ffe95b1"
DB_PATH = "/tmp/dehkhoda.sqlite"
MAXLEN = 550

STOPWORDS = {
    "از", "به", "با", "در", "بر", "تا", "را", "که", "چه", "چون", "اگر", "ار", "هر",
    "همه", "این", "آن", "او", "من", "تو", "ما", "شما", "ایشان", "خود", "خویش",
    "است", "هست", "بود", "شد", "شود", "کرد", "کند", "گفت", "گوید", "آمد", "رفت",
    "یک", "دو", "سه", "پدر", "مادر", "پسر", "دختر", "سر", "دست", "دل", "جان",
    "روز", "شب", "سال", "ماه", "کار", "نام", "جای", "راه", "روی", "پیش", "پس",
    "زیر", "زبر", "میان", "نزد", "سوی", "هم", "نیز", "ولی", "اما", "یا",
    "نه", "نی", "بی", "باش", "دارد", "داری", "داد", "دید", "باز", "رفته", "نشد",
    "بشد", "شدن", "بودن", "کردن", "گفتن", "آمدن", "رفتن", "کس", "کسی", "چیز",
    "داشت", "دارم", "دارند", "داشتند", "باید", "نباید", "شاید", "نشاید",
    "همی", "مر", "اندر", "وی", "اینان", "آنان", "بدین", "بدان", "چنان", "چنین",
    "دگر", "دیگر", "بوده", "شده", "کرده", "گفته", "خواست", "خواهد"
}


def strip_token(tok):
    """نرمال‌سازی واژه — هماهنگ با stripDiacritics داخل اپ (main.dart)."""
    t = re.sub(r"[\u064B-\u065F\u0670\u0640\u200c،؛.؟!«»:()\[\]«»/\\\-–—]", " ", tok)
    return " ".join(t.split())


def is_word(t):
    if len(t) < 2 or len(t) > 30:
        return False
    if not re.search(r"[\u0600-\u06FF]", t):
        return False
    if re.fullmatch(r"[\u06F0-\u06F9\u0660-\u0669]+", t):
        return False
    return t not in STOPWORDS


def clean_dehkhoda(raw):
    """تبدیل متن HTML دار مدخل دهخدا به متن سادهٔ فارسی."""
    s = str(raw)
    s = re.sub(r'<span dir="rtl">\s*([^<]*?)\s*</span>', r"\1", s)
    s = re.sub(r'<font color="DarkGreen">.*?</font>', " ", s, flags=re.S | re.I)
    s = re.sub(r"<span[^>]*>[^<]{0,80}?</span>", " ", s)
    s = re.sub(r"<font[^>]*>", " ", s)
    s = s.replace("</font>", " ")
    s = re.sub(r"<br\s*/?\s*>", " ", s, flags=re.I)
    s = re.sub(r"<[^>]+>", " ", s)
    s = s.replace("&nbsp;", " ").replace("&amp;", "&")
    s = s.replace("\n", " ").replace("\\n", " ")
    s = re.sub(r"[ \t]+", " ", s)
    s = re.sub(r"[♦◄►▪▶◆]", "؛", s)
    s = re.sub(r"؛\s*؛+", "؛", s)
    s = re.sub(r"(ه) ٔ", r"\1ٔ", s)
    s = re.sub(r"\s+([،؛.:])", r"\1", s)
    s = re.sub(r"\( ", "(", s)
    s = re.sub(r" \)", ")", s)
    s = re.sub(r"»\s*«", "» «", s)
    return s.strip()


def truncate_sentence(text, maxlen):
    """برش در مرز جمله/منبع دهخدا، نه وسط کلمه."""
    if len(text) <= maxlen:
        return text
    cut = text[:maxlen]
    best = -1
    for sep in (".", "؛"):
        idx = cut.rfind(sep)
        if idx > best:
            best = idx
    if best > maxlen * 0.45:
        return cut[:best + 1]
    return cut.rstrip(" ،؛") + "…"


def is_proper_noun(cleaned):
    head = cleaned[:14]
    return "(اِخ" in head or "(اخ" in head


def pick_dehkhoda_meaning(rows, maxlen, ref_meaning=None, allow_proper=False):
    """بهترین مدخل دهخدا برای واژه — انتخاب هم‌نامِ درست با معنی مرجع."""
    ref_words = set()
    if ref_meaning:
        for t in re.findall(r"[\u0600-\u06FF]{3,}", ref_meaning):
            if t not in STOPWORDS and len(t) >= 3:
                ref_words.add(t)
    cands = []
    for raw in rows:
        t = clean_dehkhoda(raw)
        if len(t) < 20 or len(t) > 25000:
            continue
        if not re.search(r"[\u0600-\u06FF]", t):
            continue
        if re.search(r"[a-zA-Z]{4,}", t):
            continue
        proper = is_proper_noun(t)
        score = 0
        if proper:
            score -= 4
        if "شاهنامه" in t:
            score += 3
        if "فردوسی" in t:
            score += 1
        if 60 <= len(t) <= 900:
            score += 1
        if len(t) > 4000:
            score -= 1
        if "رجوع به" in t[:120] and len(t) < 170:
            score -= 5
        if ref_words:
            t_words = set(re.findall(r"[\u0600-\u06FF]{3,}", t))
            ov = len(ref_words & t_words)
            if ov:
                score += min(2 * ov, 6)
        cands.append((score, len(t), proper, t))
    if not cands:
        return None
    cands.sort(key=lambda x: (-x[0], x[1]))
    chosen = None
    for sc, ln, proper, t in cands:
        if not proper:
            chosen = t
            break
    if chosen is None and allow_proper:
        chosen = cands[0][3]
    if chosen is None:
        return None
    chosen = truncate_sentence(chosen, maxlen)
    if len(chosen) < 110:
        for sc, ln, proper, t in cands:
            t2 = truncate_sentence(t, maxlen - len(chosen) - 3)
            if t2 and t2 not in chosen and len(chosen) + len(t2) + 3 <= maxlen:
                chosen = chosen.rstrip(".") + "؛ " + t2
                break
    return chosen


def download_dehkhoda():
    """دانلود دیتابیس دهخدا با تلاش مجدد و کنترل sha256."""
    for attempt in range(3):
        try:
            req = urllib.request.Request(
                DEHKHODA_URL, headers={"User-Agent": "ShahnamehAppBuilder/5.0"})
            with urllib.request.urlopen(req, timeout=300) as resp, open(DB_PATH, "wb") as f:
                while True:
                    chunk = resp.read(1 << 20)
                    if not chunk:
                        break
                    f.write(chunk)
            h = hashlib.sha256()
            with open(DB_PATH, "rb") as f:
                for chunk in iter(lambda: f.read(1 << 20), b""):
                    h.update(chunk)
            if h.hexdigest() != DEHKHODA_SHA256:
                raise RuntimeError("sha256 mismatch")
            return True
        except Exception as e:
            print(f"  dehkhoda download retry {attempt + 1}: {e}")
            time.sleep(4)
    return False


def extract_curated():
    """استخراج مدخل‌های دستی شاهنامه‌ای از سورس fetch_shahnameh.py."""
    src = open("fetch_shahnameh.py", encoding="utf-8").read()
    m = re.search(r"def build_dictionary\(\):.*?dictionary = (\{.*?\n    \})\n", src, re.S)
    if not m:
        raise RuntimeError("curated glossary not found in fetch_shahnameh.py")
    return ast.literal_eval(m.group(1))


def build_vocab():
    """واژگان واقعی متن شاهنامه با فراوانی — از shahnameh.json تازه‌ساخته."""
    data = json.load(open("assets/shahnameh.json", encoding="utf-8"))
    freq = {}
    for s in data:
        for e in s["episodes"]:
            for v in e["verses"]:
                for part in (v.get("m1", ""), v.get("m2", "")):
                    for tok in part.split():
                        t = strip_token(tok)
                        if is_word(t):
                            freq[t] = freq.get(t, 0) + 1
    return sorted(freq.items(), key=lambda x: -x[1])


def main():
    t0 = time.time()
    print("== Dehkhoda layer for Shahnameh dictionary ==")

    curated = extract_curated()
    cur_dict = json.load(open("assets/dictionary.json", encoding="utf-8"))
    vocab = build_vocab()
    print(f"curated: {len(curated)} | current dictionary: {len(cur_dict)} | "
          f"shahnameh vocab: {len(vocab)} unique words")

    if not download_dehkhoda():
        print("Dehkhoda dataset unavailable — keeping current dictionary untouched.")
        return

    con = sqlite3.connect(DB_PATH)
    deh = {}
    for w, c in vocab:
        if w in curated:
            continue
        rows = [r[0] for r in con.execute(
            "SELECT meaning FROM words WHERE word = ?", (w,)).fetchall()]
        if not rows:
            rows = [r[0] for r in con.execute(
                "SELECT meaning FROM words WHERE word = ?",
                (w.replace("\u200c", ""),)).fetchall()]
        if rows:
            ref = curated.get(w) or cur_dict.get(w)
            m = pick_dehkhoda_meaning(rows, maxlen=MAXLEN, ref_meaning=ref,
                                      allow_proper=(c >= 4 and len(w) >= 4))
            if m:
                deh[w] = m
    con.close()
    print(f"Dehkhoda meanings matched: {len(deh)} "
          f"({time.time() - t0:.0f}s total)")

    final = {}
    final.update(curated)
    for w, _ in vocab:
        if w in final:
            continue
        if w in deh:
            final[w] = deh[w]
    for w, m in cur_dict.items():
        if w not in final:
            final[w] = m

    with open("assets/dictionary.json", "w", encoding="utf-8") as f:
        json.dump(final, f, ensure_ascii=False)
    size = len(open("assets/dictionary.json", "rb").read())
    print(f"Dictionary upgraded: {len(final)} entries, {size / 1e6:.2f} MB "
          f"(dehkhoda layer: {len(deh)})")


if __name__ == "__main__":
    main()
