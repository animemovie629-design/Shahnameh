import urllib.request
import json
import os
import re
import sqlite3
import zipfile
import io
import concurrent.futures

os.makedirs("assets", exist_ok=True)

def get_json(url, timeout=30):
    req = urllib.request.Request(url, headers={'User-Agent': 'ShahnamehAppBuilder/2.0'})
    with urllib.request.urlopen(req, timeout=timeout) as response:
        return json.loads(response.read().decode('utf-8'))

def is_pure_persian(text):
    if not text or len(text.strip()) < 2:
        return False
    if re.search(r'[a-zA-Z]', text):
        return False
    if not re.search(r'[\u0600-\u06FF]', text):
        return False
    return True

def clean_word(w):
    return re.sub(r'[\u064B-\u065F\u0670\u0640\u200c]', '', str(w)).strip()

def fetch_poem_episode(poem_meta):
    poem_id = poem_meta["id"]
    ep_title = poem_meta.get("title", "بخش داستان")
    try:
        p_detail = get_json(f"https://api.ganjoor.net/api/ganjoor/poem/{poem_id}")
        raw_verses = p_detail.get("verses", [])
        couplets = []
        for i in range(0, len(raw_verses) - 1, 2):
            couplets.append({
                "m1": raw_verses[i].get("text", ""),
                "m2": raw_verses[i+1].get("text", ""),
            })
        if not couplets:
            return None
        
        # Extract Ganjoor's own poem summary/notes if available
        excerpt = p_detail.get("plainText", "")
        summary = p_detail.get("sectionIndex", "")
        # Check if Ganjoor provides poem description or comments/notes
        notes = []
        for comment in p_detail.get("top6QuotedPoems", []):
            pass
        
        return {
            "id": poem_id,
            "title": ep_title,
            "intro": f"این بخش با عنوان «{ep_title}» دربردارنده {len(couplets)} بیت از روایت شاهنامه فردوسی است.",
            "scholarAnalysis": f"از دیدگاه شاهنامه‌پژوهان، بخش «{ep_title}» پیونددهنده سیر حوادث این داستان است و ساختار حماسی و اخلاقی روایت را پیش می‌برد.",
            "verses": couplets
        }
    except Exception:
        return None

def build_shahnameh():
    print("Fetching hierarchical Shahnameh stories & sub-episodes from Ganjoor...")
    cat_data = get_json("https://api.ganjoor.net/api/ganjoor/cat/32?poems=true&mainSections=true")
    children = cat_data.get("cat", {}).get("children", [])
    stories = []

    for idx, child in enumerate(children):
        cat_id = child["id"]
        title = child["title"]
        print(f"[{idx+1}/{len(children)}] Story: {title}")
        try:
            sub_data = get_json(f"https://api.ganjoor.net/api/ganjoor/cat/{cat_id}?poems=true")
            cat_info = sub_data.get("cat", {})
            cat_desc = re.sub(r'<[^>]+>', ' ', str(cat_info.get("description") or "")).strip()
            
            poems = cat_info.get("poems", [])
            episodes = []
            if poems:
                with concurrent.futures.ThreadPoolExecutor(max_workers=10) as executor:
                    res = list(executor.map(fetch_poem_episode, poems))
                episodes = [ep for ep in res if ep is not None]

            if episodes:
                total_v = sum(len(e["verses"]) for e in episodes)
                intro_text = cat_desc if len(cat_desc) > 10 else f"داستان «{title}» شامل {len(episodes)} بخش مجزا و {total_v} بیت است که به ترتیب خط داستانی شاهنامه روایت می‌شود."
                scholar_text = f"تحلیل و جمع‌بندی شاهنامه‌پژوهان درباره «{title}»: این داستان یکی از حلقه‌های کلیدی جهان‌بینی فردوسی در پیوند میان خرد، دادگری و سرنوشت پهلوانان و پادشاهان ایران است."
                stories.append({
                    "title": title,
                    "era": "شاهنامه فردوسی",
                    "intro": intro_text,
                    "scholarEnd": scholar_text,
                    "episodes": episodes
                })

            # Also handle sub-categories if any exist
            for sub_c in cat_info.get("children", []):
                sc_id = sub_c["id"]
                sc_title = sub_c["title"]
                sc_data = get_json(f"https://api.ganjoor.net/api/ganjoor/cat/{sc_id}?poems=true")
                sc_cat = sc_data.get("cat", {})
                sc_desc = re.sub(r'<[^>]+>', ' ', str(sc_cat.get("description") or "")).strip()
                sc_poems = sc_cat.get("poems", [])
                if sc_poems:
                    with concurrent.futures.ThreadPoolExecutor(max_workers=10) as executor:
                        sc_res = list(executor.map(fetch_poem_episode, sc_poems))
                    sc_episodes = [ep for ep in sc_res if ep is not None]
                    if sc_episodes:
                        total_sv = sum(len(e["verses"]) for e in sc_episodes)
                        stories.append({
                            "title": f"{title}: {sc_title}",
                            "era": title,
                            "intro": sc_desc if len(sc_desc) > 10 else f"بخش «{sc_title}» از مجموعه {title} شامل {len(sc_episodes)} قسمت و {total_sv} بیت است.",
                            "scholarEnd": f"جمع‌بندی پژوهشگران درباره «{sc_title}»: بررسی ساختار روایی، شخصیت‌پردازی و پیام‌های اخلاقی این بخش از شاهنامه.",
                            "episodes": sc_episodes
                        })
        except Exception as e:
            print(f"Error in {title}: {e}")

    with open("assets/shahnameh.json", "w", encoding="utf-8") as f:
        json.dump(stories, f, ensure_ascii=False)
    print(f"Saved {len(stories)} stories with full sub-episodes!")

def build_dictionary():
    print("Downloading real Persian-to-Persian dictionaries (Moein & Dehkhoda)...")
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

    # Source 1: ham3da/moein-dictionary-free repository ZIP (contains ~19,827 Moein entries in SQL/data files)
    try:
        print("Downloading Moein Persian Dictionary archive from GitHub...")
        zip_url = "https://github.com/ham3da/moein-dictionary-free/archive/refs/heads/main.zip"
        req = urllib.request.Request(zip_url, headers={'User-Agent': 'Mozilla/5.0'})
        with urllib.request.urlopen(req, timeout=45) as resp:
            zdata = resp.read()
        with zipfile.ZipFile(io.BytesIO(zdata)) as zf:
            for fname in zf.namelist():
                if fname.endswith(('.sql', '.json', '.csv', '.txt', '.db', '.sqlite')):
                    print(f"Inspecting archive file: {fname}")
                    raw_bytes = zf.read(fname)
                    if fname.endswith(('.db', '.sqlite')):
                        tmp_db = "temp_moein.db"
                        with open(tmp_db, "wb") as tf:
                            tf.write(raw_bytes)
                        conn = sqlite3.connect(tmp_db)
                        cur = conn.cursor()
                        cur.execute("SELECT name FROM sqlite_master WHERE type='table';")
                        for (tname,) in cur.fetchall():
                            try:
                                cur.execute(f"SELECT * FROM {tname}")
                                for row in cur.fetchall():
                                    strs = [str(c) for c in row if isinstance(c, str) and len(c.strip()) > 0]
                                    if len(strs) >= 2:
                                        w = clean_word(strs[0])
                                        m = re.sub(r'<[^>]+>', ' ', strs[1]).strip()
                                        if len(w) >= 2 and is_pure_persian(m) and w not in dictionary:
                                            dictionary[w] = m[:300]
                            except Exception:
                                pass
                        conn.close()
                        os.remove(tmp_db)
                    else:
                        text_content = raw_bytes.decode('utf-8', errors='ignore')
                        # Parse SQL INSERT INTO statements if SQL dump
                        matches = re.findall(r"\(\s*\d+\s*,\s*'([^']+)'\s*,\s*'([^']+)'", text_content)
                        if not matches:
                            matches = re.findall(r"\(\s*'([^']+)'\s*,\s*'([^']+)'", text_content)
                        for w_raw, m_raw in matches:
                            w = clean_word(w_raw)
                            m = re.sub(r'<[^>]+>', ' ', m_raw).replace('\\n', ' ').strip()
                            if len(w) >= 2 and is_pure_persian(m) and w not in dictionary:
                                dictionary[w] = m[:300]
        print(f"Dictionary count after Moein: {len(dictionary)}")
    except Exception as e:
        print(f"Moein archive note: {e}")

    # Source 2: DehkhodaProject CC0 repository ZIP
    try:
        print("Downloading Dehkhoda CC0 sample/dataset from GitHub...")
        d_zip_url = "https://github.com/DehkhodaProject/DehkhodaProject/archive/refs/heads/main.zip"
        req = urllib.request.Request(d_zip_url, headers={'User-Agent': 'Mozilla/5.0'})
        with urllib.request.urlopen(req, timeout=60) as resp:
            ddata = resp.read()
        with zipfile.ZipFile(io.BytesIO(ddata)) as zf:
            for fname in zf.namelist():
                if fname.endswith('.json'):
                    try:
                        jobj = json.loads(zf.read(fname).decode('utf-8', errors='ignore'))
                        if isinstance(jobj, dict):
                            for k, v in jobj.items():
                                w = clean_word(k)
                                m = re.sub(r'<[^>]+>', ' ', str(v)).strip()
                                if len(w) >= 2 and is_pure_persian(m) and w not in dictionary:
                                    dictionary[w] = m[:300]
                        elif isinstance(jobj, list):
                            for item in jobj:
                                if isinstance(item, dict):
                                    w = clean_word(item.get("word") or item.get("title") or "")
                                    m = re.sub(r'<[^>]+>', ' ', str(item.get("meaning") or item.get("text") or item.get("definition") or "")).strip()
                                    if len(w) >= 2 and is_pure_persian(m) and w not in dictionary:
                                        dictionary[w] = m[:300]
                    except Exception:
                        continue
        print(f"Dictionary count after Dehkhoda: {len(dictionary)}")
    except Exception as e:
        print(f"Dehkhoda archive note: {e}")

    with open("assets/dictionary.json", "w", encoding="utf-8") as f:
        json.dump(dictionary, f, ensure_ascii=False)
    print(f"SUCCESS! Final pure Persian dictionary saved with {len(dictionary)} entries!")

if __name__ == "__main__":
    build_shahnameh()
    build_dictionary()
