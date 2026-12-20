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
    print("Building massive Persian Dictionary (Moein + Dehkhoda + Kaikki)...")
    
    dictionary = {
        "خداوند": "صاحب، مالک، آفریننده جهان",
        "خرد": "عقل، دانش، اندیشه، بینش",
        "سپهر": "آسمان، فلک، روزگار",
        "کیوان": "سیاره زحل",
        "ناهید": "سیاره زهره",
        "مهر": "خورشید، محبت، پیمان",
        "یل": "پهلوان، دلاور، شجاع",
        "خفتان": "جامه جنگی، زره",
        "گبر": "زره جنگی، خفتان",
        "تیغ": "شمشیر برنده",
        "سنان": "سرنیزه",
        "رخش": "اسب وفادار و بی‌همتای رستم",
        "سیمرغ": "پرنده افسانه‌ای و خردمند البرزکوه",
        "فر": "شکوه و جلال ایزدی که به پادشاهان دادگر می‌رسد",
        "ایزد": "خداوند، آفریدگار",
        "اهریمن": "شیطان، نماد بدی و تاریکی",
        "موبد": "دانشمند و روحانی زرتشتی، مشاور شاه",
        "درفش": "پرچم، علم",
        "رزم": "جنگ، نبرد",
        "بزم": "مهمانی، جشن و سرور",
        "گیتی": "جهان، دنیا",
        "ترنج": "میوه‌ای خوشبو شبیه بالنگ (کنایه از جوانی)"
    }

    # Source 1: Moein Persian Dictionary SQL/JSON dataset from ham3da/moein-dictionary-free (19,827 words!)
    try:
        print("Downloading Moein Dictionary dataset (19,827 words)...")
        moein_url = "https://raw.githubusercontent.com/ham3da/moein-dictionary-free/main/data/moein.sql"
        req = urllib.request.Request(moein_url, headers={'User-Agent': 'Mozilla/5.0'})
        with urllib.request.urlopen(req, timeout=30) as resp:
            sql_text = resp.read().decode('utf-8', errors='ignore')
            # Parse SQL INSERT tuples: ('word', 'meaning')
            matches = re.findall(r"\(\s*(?:\d+\s*,\s*)?'([^']+)'\s*,\s*'([^']+)'", sql_text)
            for w, m in matches:
                clean_w = w.strip()
                clean_m = re.sub(r'<[^>]+>', ' ', m).replace('\\n', ' ').replace('\\r', '').strip()
                if len(clean_w) >= 2 and len(clean_m) >= 2:
                    dictionary[clean_w] = clean_m[:350]
        print(f"After Moein Dictionary: {len(dictionary)} words!")
    except Exception as e:
        print(f"Moein source note: {e}")

    # Source 2: DehkhodaProject Release ZIP / JSON chunks (Allameh Dehkhoda Lexicon)
    try:
        print("Downloading Dehkhoda Lexicon chunks...")
        def fetch_dehkhoda_chunk(i):
            chunk_dict = {}
            url = f"https://raw.githubusercontent.com/DehkhodaProject/DehkhodaProject/master/dataset/dehkhoda_{i}.json"
            try:
                data = get_json(url, timeout=20)
                if isinstance(data, dict):
                    for k, v in data.items():
                        ck = str(k).strip()
                        cv = str(v).strip()
                        if len(ck) >= 2 and len(cv) >= 2:
                            chunk_dict[ck] = cv[:350]
                elif isinstance(data, list):
                    for item in data:
                        if isinstance(item, dict):
                            ck = str(item.get("word") or item.get("title") or "").strip()
                            cv = str(item.get("meaning") or item.get("text") or "").strip()
                            if len(ck) >= 2 and len(cv) >= 2:
                                chunk_dict[ck] = cv[:350]
            except Exception:
                pass
            return chunk_dict

        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as executor:
            chunks = list(executor.map(fetch_dehkhoda_chunk, range(1, 25)))
        for c in chunks:
            for k, v in c.items():
                if k not in dictionary:
                    dictionary[k] = v
        print(f"After Dehkhoda Lexicon: {len(dictionary)} words!")
    except Exception as e:
        print(f"Dehkhoda source note: {e}")

    # Source 3: Kaikki.org Machine-Readable Persian Dictionary (17,651+ Persian words with definitions)
    if len(dictionary) < 15000:
        try:
            print("Downloading Kaikki Persian Dictionary dump...")
            kaikki_url = "https://kaikki.org/dictionary/Persian/kaikki.org-dictionary-Persian.jsonl"
            req = urllib.request.Request(kaikki_url, headers={'User-Agent': 'Mozilla/5.0'})
            with urllib.request.urlopen(req, timeout=45) as resp:
                for line in resp:
                    try:
                        entry = json.loads(line.decode('utf-8'))
                        word = entry.get("word", "").strip()
                        senses = entry.get("senses", [])
                        glosses = []
                        for s in senses:
                            for g in s.get("glosses", []):
                                glosses.append(g)
                        if word and glosses and word not in dictionary:
                            dictionary[word] = " ؛ ".join(glosses[:2])[:300]
                    except Exception:
                        continue
            print(f"After Kaikki Dictionary: {len(dictionary)} words!")
        except Exception as e:
            print(f"Kaikki source note: {e}")

    with open("assets/dictionary.json", "w", encoding="utf-8") as f:
        json.dump(dictionary, f, ensure_ascii=False)
    print(f"SUCCESS! Final dictionary saved with {len(dictionary)} words!")

if __name__ == "__main__":
    build_shahnameh()
    build_dictionary()
