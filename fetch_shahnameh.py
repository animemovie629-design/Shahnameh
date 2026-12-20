import urllib.request
import json
import os
import time

os.makedirs("assets", exist_ok=True)

def get_json(url):
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
    with urllib.request.urlopen(req, timeout=30) as response:
        return json.loads(response.read().decode('utf-8'))

print("Fetching Shahnameh structure from Ganjoor API...")
# Cat ID 32 is Ferdowsi's Shahnameh on Ganjoor
cat_data = get_json("https://api.ganjoor.net/api/ganjoor/cat/32?poems=true&mainSections=true")

stories = []
children = cat_data.get("cat", {}).get("children", [])

for idx, child in enumerate(children):
    cat_id = child["id"]
    title = child["title"]
    print(f"[{idx+1}/{len(children)}] Fetching: {title}")
    try:
        sub_data = get_json(f"https://api.ganjoor.net/api/ganjoor/cat/{cat_id}?poems=true")
        poems = sub_data.get("cat", {}).get("poems", [])
        
        verses_list = []
        # If there are direct poems in this section
        for p in poems[:15]: # Limiting per sub-chapter if huge, or fetch poem details
            poem_id = p["id"]
            p_detail = get_json(f"https://api.ganjoor.net/api/ganjoor/poem/{poem_id}")
            raw_verses = p_detail.get("verses", [])
            
            # Group hemistichs (vOrder) into couplets (Beyt)
            for i in range(0, len(raw_verses) - 1, 2):
                v1 = raw_verses[i].get("text", "")
                v2 = raw_verses[i+1].get("text", "")
                verses_list.append({
                    "m1": v1,
                    "m2": v2,
                    "meaning": ""
                })
        
        # Also check nested sub-categories (for long stories like Rostam & Sohrab)
        sub_children = sub_data.get("cat", {}).get("children", [])
        for sub_c in sub_children:
            sc_id = sub_c["id"]
            sc_title = sub_c["title"]
            sc_data = get_json(f"https://api.ganjoor.net/api/ganjoor/cat/{sc_id}?poems=true")
            sc_poems = sc_data.get("cat", {}).get("poems", [])
            sc_verses = []
            for p in sc_poems:
                p_detail = get_json(f"https://api.ganjoor.net/api/ganjoor/poem/{p['id']}")
                raw_verses = p_detail.get("verses", [])
                for i in range(0, len(raw_verses) - 1, 2):
                    sc_verses.append({
                        "m1": raw_verses[i].get("text", ""),
                        "m2": raw_verses[i+1].get("text", ""),
                        "meaning": ""
                    })
            if sc_verses:
                stories.append({
                    "title": f"{title} - {sc_title}",
                    "era": title,
                    "scholarNote": f"بخش «{sc_title}» از مجموعه داستان‌های {title} در شاهنامه فردوسی. (برای افزودن تحلیل اختصاصی پژوهشگران این بخش قابل ویرایش است).",
                    "verses": sc_verses
                })

        if verses_list:
            stories.append({
                "title": title,
                "era": "شاهنامه فردوسی",
                "scholarNote": f"بخش «{title}» بر اساس متن تصحیح شده شاهنامه فردوسی.",
                "verses": verses_list
            })
            
    except Exception as e:
        print(f"Error fetching {title}: {e}")

with open("assets/shahnameh.json", "w", encoding="utf-8") as f:
    json.dump(stories, f, ensure_ascii=False)

print(f"Done! Saved {len(stories)} story sections to assets/shahnameh.json")
