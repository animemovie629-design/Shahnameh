import urllib.request
import json
import os
import re
import gzip
import concurrent.futures

os.makedirs("assets", exist_ok=True)

def get_json(url, timeout=30):
    req = urllib.request.Request(url, headers={'User-Agent': 'ShahnamehAppBuilder/1.0'})
    with urllib.request.urlopen(req, timeout=timeout) as response:
        return json.loads(response.read().decode('utf-8'))

def is_pure_persian_meaning(text):
    if not text or len(text.strip()) < 2:
        return False
    # Reject any definition containing English/Latin letters
    if re.search(r'[a-zA-Z]', text):
        return False
    # Must contain Persian characters
    if not re.search(r'[\u0600-\u06FF]', text):
        return False
    return True

def fetch_poem(poem_id):
    try:
        p_detail = get_json(f"https://api.ganjoor.net/api/ganjoor/poem/{poem_id}")
        raw_verses = p_detail.get("verses", [])
        couplets = []
        for i in range(0, len(raw_verses) - 1, 2):
            couplets.append({
                "m1": raw_verses[i].get("text", ""),
                "m2": raw_verses[i+1].get("text", ""),
                "meaning": ""
            })
        return couplets
    except Exception:
        return []

def build_shahnameh():
    if os.path.exists("assets/shahnameh.json") and os.path.getsize("assets/shahnameh.json") > 500000:
        print("Shahnameh cache found! Skipping download.")
        return

    print("Fetching Shahnameh structure from Ganjoor API...")
    cat_data = get_json("https://api.ganjoor.net/api/ganjoor/cat/32?poems=true&mainSections=true")
    children = cat_data.get("cat", {}).get("children", [])
    stories = []

    for idx, child in enumerate(children):
        cat_id = child["id"]
        title = child["title"]
        print(f"[{idx+1}/{len(children)}] Processing: {title}")
        try:
            sub_data = get_json(f"https://api.ganjoor.net/api/ganjoor/cat/{cat_id}?poems=true")
            poems = sub_data.get("cat", {}).get("poems", [])
            
            if poems:
                poem_ids = [p["id"] for p in poems]
                with concurrent.futures.ThreadPoolExecutor(max_workers=10) as executor:
                    results = list(executor.map(fetch_poem, poem_ids))
                verses_list = [v for sublist in results for v in sublist]
                if verses_list:
                    stories.append({
                        "title": title,
                        "era": "شاهنامه فردوسی",
                        "scholarNote": f"بخش «{title}» بر اساس متن تصحیح شده شاهنامه فردوسی. این بخش شامل {len(verses_list)} بیت است.",
                        "verses": verses_list
                    })

            sub_children = sub_data.get("cat", {}).get("children", [])
            for sub_c in sub_children:
                sc_id = sub_c["id"]
                sc_title = sub_c["title"]
                sc_data = get_json(f"https://api.ganjoor.net/api/ganjoor/cat/{sc_id}?poems=true")
                sc_poems = sc_data.get("cat", {}).get("poems", [])
                if sc_poems:
                    sc_ids = [p["id"] for p in sc_poems]
                    with concurrent.futures.ThreadPoolExecutor(max_workers=10) as executor:
                        sc_results = list(executor.map(fetch_poem, sc_ids))
                    sc_verses = [v for sublist in sc_results for v in sublist]
                    if sc_verses:
                        stories.append({
                            "title": f"{title} - {sc_title}",
                            "era": title,
                            "scholarNote": f"بخش «{sc_title}» از مجموعه داستان‌های {title} در شاهنامه فردوسی.",
                            "verses": sc_verses
                        })
        except Exception as e:
            print(f"Error in {title}: {e}")

    with open("assets/shahnameh.json", "w", encoding="utf-8") as f:
        json.dump(stories, f, ensure_ascii=False)
    print(f"Saved {len(stories)} sections!")

def build_dictionary():
    print("Building 100% Pure Persian-to-Persian Dictionary...")
    
    # Curated Shahnameh literary definitions (highest accuracy for Ferdowsi's vocabulary)
    dictionary = {
        "دهقان": "در شاهنامه به معنی نجیب‌زاده ایرانی، تاریخ‌دان و راوی داستان‌های کهن است",
        "دیهیم": "تاج پادشاهی، افسر شاهی",
        "افسر": "تاج پادشاهی، کلاه شاهی",
        "خداوند": "صاحب، مالک، آفریننده جهان",
        "خرد": "عقل، دانش، اندیشه، بینش",
        "سپهر": "آسمان، فلک، روزگار",
        "کیوان": "سیاره زحل (بلندترین فلک در نجوم قدیم)",
        "ناهید": "سیاره زهره",
        "مهر": "خورشید؛ همچنین به معنی محبت و پیمان",
        "یل": "پهلوان، دلاور، شجاع",
        "گرد": "پهلوان، دلاور، جنگجو",
        "خفتان": "جامه جنگی ضخیم که زیر زره می‌پوشیدند",
        "گبر": "زره جنگی، جوشن",
        "تیغ": "شمشیر برنده",
        "سنان": "سرنیزه",
        "گرز": "سلاح سنگین و سرگرد پهلوانان",
        "رخش": "اسب وفادار و بی‌همتای رستم",
        "سیمرغ": "پرنده افسانه‌ای و خردمند البرزکوه",
        "فر": "شکوه و جلال ایزدی که به پادشاهان دادگر می‌رسد",
        "ایزد": "خداوند، آفریدگار",
        "اهریمن": "شیطان، نماد بدی و تاریکی",
        "موبد": "دانشمند و روحانی زرتشتی، مشاور خردمند شاه",
        "درفش": "پرچم، علم سپاه",
        "رزم": "جنگ، نبرد",
        "بزم": "مجلس جشن، شادی و مهمانی",
        "گیتی": "جهان، دنیا، روزگار",
        "ترنج": "میوه‌ای خوشبو شبیه بالنگ (کنایه از جوانی)",
        "نهاد": "سرشت، طبیعت؛ همچنین به معنی گذاشت و قرار داد",
        "جست": "جستجو کرد، طلب کرد",
        "نخست": "اول، ابتدا، آغاز",
        "کز": "مخفف «که از»",
        "وز": "مخفف «و از»",
        "زو": "مخفف «از او»",
        "بدو": "مخفف «به او»",
        "همی": "نشانه استمرار فعل (معادل «می» امروزی)",
        "ایدون": "این‌چنین، این‌گونه، اکنون",
        "ایدر": "اینجا، در این مکان",
        "اندر": "در، داخل، درون",
        "ابا": "با، به همراه",
        "بیار": "مخفف «بیاور»",
        "بداد": "داد، بخشید، عطا کرد",
        "بشد": "رفت، حرکت کرد",
        "نیوشنده": "شنونده، گوش‌دهنده، پندپذیر",
        "برخورد": "بهره ببرد، سود ببرد"
    }

    # Candidate open Persian-to-Persian JSON/SQL datasets on GitHub
    persian_sources = [
        "https://raw.githubusercontent.com/Amir-H-S/Persian-Dictionary/master/moein.json",
        "https://raw.githubusercontent.com/Amir-H-S/Persian-Dictionary/master/amid.json",
        "https://raw.githubusercontent.com/Amir-H-S/Persian-Dictionary/master/dehkhoda.json",
        "https://raw.githubusercontent.com/m-hoseini/Persian-Dictionary/master/dictionary.json",
        "https://raw.githubusercontent.com/reza-n/Persian-Dictionary/main/data.json",
        "https://raw.githubusercontent.com/baktash/persian-dictionary/master/dict.json",
    ]

    for url in persian_sources:
        try:
            print(f"Checking Persian dataset: {url}")
            data = get_json(url, timeout=20)
            added = 0
            if isinstance(data, dict):
                for k, v in data.items():
                    ck = re.sub(r'[\u064B-\u065F\u0670\u0640]', '', str(k)).strip()
                    cv = re.sub(r'<[^>]+>', ' ', str(v)).strip()
                    if len(ck) >= 2 and is_pure_persian_meaning(cv) and ck not in dictionary:
                        dictionary[ck] = cv[:320]
                        added += 1
            elif isinstance(data, list):
                for item in data:
                    if isinstance(item, dict):
                        ck = str(item.get("word") or item.get("title") or item.get("key") or "").strip()
                        cv = str(item.get("meaning") or item.get("definition") or item.get("value") or item.get("text") or "").strip()
                        ck = re.sub(r'[\u064B-\u065F\u0670\u0640]', '', ck)
                        cv = re.sub(r'<[^>]+>', ' ', cv)
                        if len(ck) >= 2 and is_pure_persian_meaning(cv) and ck not in dictionary:
                            dictionary[ck] = cv[:320]
                            added += 1
            print(f"Added {added} pure Persian entries from source.")
        except Exception as e:
            print(f"Source skipped: {e}")

    # Also check Persian Wiktionary JSONL dump (only entries with Persian glosses!)
    try:
        print("Checking Persian Wiktionary pure Persian glosses...")
        fawikt_url = "https://kaikki.org/dictionary/Persian/kaikki.org-dictionary-Persian.jsonl"
        req = urllib.request.Request(fawikt_url, headers={'User-Agent': 'Mozilla/5.0'})
        with urllib.request.urlopen(req, timeout=30) as resp:
            for line in resp:
                try:
                    entry = json.loads(line.decode('utf-8'))
                    word = re.sub(r'[\u064B-\u065F\u0670\u0640]', '', entry.get("word", "")).strip()
                    senses = entry.get("senses", [])
                    persian_glosses = []
                    for s in senses:
                        for g in s.get("glosses", []):
                            if is_pure_persian_meaning(g):
                                persian_glosses.append(g.strip())
                    if word and persian_glosses and word not in dictionary:
                        dictionary[word] = " ؛ ".join(persian_glosses[:2])[:300]
                except Exception:
                    continue
    except Exception as e:
        print(f"Wiktionary note: {e}")

    with open("assets/dictionary.json", "w", encoding="utf-8") as f:
        json.dump(dictionary, f, ensure_ascii=False)
    print(f"SUCCESS! Pure Persian dictionary saved with {len(dictionary)} entries!")

if __name__ == "__main__":
    build_shahnameh()
    build_dictionary()
