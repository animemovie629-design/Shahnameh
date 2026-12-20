import urllib.request
import urllib.parse
import json
import os
import re
import concurrent.futures

os.makedirs("assets", exist_ok=True)

def get_json(url, timeout=30):
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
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

def clean_wikitext(text):
    # Remove wiki markup like [[word|display]] -> display, {{...}}, HTML tags
    text = re.sub(r'\{\{[^}]+\}\}', '', text)
    text = re.sub(r'\[\[(?:[^|\]]*\|)?([^\]]+)\]\]', r'\1', text)
    text = re.sub(r'<[^>]+>', '', text)
    text = text.replace("'''", "").replace("''", "")
    lines = [l.strip(' #*:؛،') for l in text.splitlines() if l.strip()]
    # Filter out section headers
    clean_lines = [l for l in lines if not l.startswith('=') and len(l) > 2]
    return ' ؛ '.join(clean_lines[:3])[:300]

def fetch_fawiktionary_batch(titles):
    results = {}
    try:
        joined = "|".join(titles)
        encoded = urllib.parse.quote(joined)
        url = f"https://fa.wiktionary.org/w/api.php?action=query&prop=revisions&rvprop=content&format=json&titles={encoded}"
        data = get_json(url, timeout=20)
        pages = data.get("query", {}).get("pages", {})
        for pid, pinfo in pages.items():
            if int(pid) > 0:
                title = pinfo.get("title", "").strip()
                revs = pinfo.get("revisions", [])
                if revs:
                    content = revs[0].get("*", "")
                    # Extract Persian section definitions (# lines)
                    defs = []
                    in_persian = False
                    for line in content.splitlines():
                        if "== فارسی ==" in line or "==فارسی==" in line:
                            in_persian = True
                        elif line.startswith("==") and in_persian:
                            break
                        elif in_persian and line.startswith("#") and not line.startswith("#*") and not line.startswith("#:"):
                            cleaned = clean_wikitext(line)
                            if cleaned and len(cleaned) > 1:
                                defs.append(cleaned)
                    if not defs:
                        # Fallback to any # definition line on page
                        for line in content.splitlines():
                            if line.startswith("#") and not line.startswith("#*") and not line.startswith("#:"):
                                cleaned = clean_wikitext(line)
                                if cleaned and len(cleaned) > 1:
                                    defs.append(cleaned)
                    if defs:
                        results[title] = " | ".join(defs[:3])[:320]
    except Exception:
        pass
    return results

def build_dictionary():
    if os.path.exists("assets/dictionary.json") and os.path.getsize("assets/dictionary.json") > 200000:
        print("Dictionary cache found! Skipping download.")
        return

    print("Building comprehensive Shahnameh & Persian Dictionary from Wiktionary + Dehkhoda...")
    
    # Core Shahnameh curated dictionary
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

    # 1. Extract all unique words directly from Shahnameh so we look up the EXACT words used in Shahnameh!
    shahnameh_words = set()
    if os.path.exists("assets/shahnameh.json"):
        with open("assets/shahnameh.json", "r", encoding="utf-8") as f:
            stories = json.load(f)
        word_freq = {}
        for s in stories:
            for v in s.get("verses", []):
                text = f"{v.get('m1', '')} {v.get('m2', '')}"
                for w in text.split():
                    clean = re.sub(r'[،؛.؟!«»:()ـ\d]', '', w).strip()
                    if len(clean) >= 2:
                        word_freq[clean] = word_freq.get(clean, 0) + 1
        # Sort by frequency so the most important Shahnameh words are fetched first (top 15,000 words)
        sorted_words = sorted(word_freq.items(), key=lambda x: x[1], reverse=True)
        shahnameh_words = [w for w, _ in sorted_words[:15000]]
        print(f"Extracted {len(shahnameh_words)} most frequent Shahnameh words to define!")

    # 2. Fetch definitions from official Persian Wiktionary API (50 words per request -> 300 requests = ~15 seconds!)
    batches = [shahnameh_words[i:i+50] for i in range(0, len(shahnameh_words), 50)]
    with concurrent.futures.ThreadPoolExecutor(max_workers=12) as executor:
        batch_results = list(executor.map(fetch_fawiktionary_batch, batches))
    
    for res in batch_results:
        dictionary.update(res)

    print(f"Fetched {len(dictionary)} definitions from Persian Wiktionary!")

    # 3. Also try DehkhodaProject GitHub dataset files if accessible
    for idx in range(1, 5):
        try:
            url = f"https://raw.githubusercontent.com/DehkhodaProject/DehkhodaProject/master/dataset/dehkhoda_{idx}.json"
            data = get_json(url, timeout=15)
            if isinstance(data, dict):
                for k, v in data.items():
                    if k not in dictionary and isinstance(v, str):
                        dictionary[k.strip()] = v.strip()[:300]
        except Exception:
            pass

    with open("assets/dictionary.json", "w", encoding="utf-8") as f:
        json.dump(dictionary, f, ensure_ascii=False)
    print(f"Final dictionary saved with {len(dictionary)} exact Shahnameh words!")

if __name__ == "__main__":
    build_shahnameh()
    build_dictionary()
