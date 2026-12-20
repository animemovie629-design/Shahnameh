import urllib.request
import json
import os
import concurrent.futures

os.makedirs("assets", exist_ok=True)

def get_json(url):
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
    with urllib.request.urlopen(req, timeout=30) as response:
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

    print("Fetching Shahnameh structure from Ganjoor API (Fast Parallel Mode)...")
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
    if os.path.exists("assets/dictionary.json") and os.path.getsize("assets/dictionary.json") > 500000:
        print("Dictionary cache found! Skipping download.")
        return

    print("Downloading comprehensive Persian Dictionary (Moein/Amid open dataset)...")
    # Base core Shahnameh terms
    base_dict = {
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
        "ترنج": "میوه‌ای خوشبو شبیه بالنگ (در ادبیات کنایه از جوانی و زیبایی)"
    }

    # Try fetching open-source Persian dictionary JSON from GitHub
    dict_urls = [
        "https://raw.githubusercontent.com/mhbashari/persian-dictionary/master/dictionary.json",
        "https://raw.githubusercontent.com/aminb/persian-words/master/words.json"
    ]
    
    for url in dict_urls:
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
            with urllib.request.urlopen(req, timeout=25) as resp:
                data = json.loads(resp.read().decode('utf-8'))
                if isinstance(data, dict):
                    for k, v in data.items():
                        clean_k = str(k).strip()
                        if len(clean_k) > 1 and isinstance(v, str) and len(v) > 2:
                            base_dict[clean_k] = v[:350]
                elif isinstance(data, list):
                    for item in data:
                        if isinstance(item, dict):
                            w = item.get("word") or item.get("title") or item.get("key")
                            m = item.get("meaning") or item.get("definition") or item.get("value")
                            if w and m:
                                base_dict[str(w).strip()] = str(m).strip()[:350]
            print(f"Loaded dictionary from {url}, total words: {len(base_dict)}")
            if len(base_dict) > 5000:
                break
        except Exception as e:
            print(f"Could not fetch from {url}: {e}")

    with open("assets/dictionary.json", "w", encoding="utf-8") as f:
        json.dump(base_dict, f, ensure_ascii=False)
    print(f"Final dictionary saved with {len(base_dict)} words.")

if __name__ == "__main__":
    build_shahnameh()
    build_dictionary()
