"""
Seed screen-wise ABCD (A-Z), Hindi Varnamala (अ-न), Age-Graded Counting (1-100),
and enrich all 52 Stories with screen-by-screen `screens_json` + `ai_persona_hint`.
"""
import json
import subprocess

IMG = {
    "apple": "https://images.unsplash.com/photo-1560806887-1e4cd0b6cbd6?w=600",
    "ball": "https://images.unsplash.com/photo-1575361204480-aadea25e6e68?w=600",
    "cat": "https://images.unsplash.com/photo-1514888286974-6c03e2ca1dba?w=600",
    "dog": "https://images.unsplash.com/photo-1543466835-00a7907e9de1?w=600",
    "elephant": "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600",
    "fish": "https://images.unsplash.com/photo-1522069169874-c58ec4b76be5?w=600",
    "cow": "https://images.unsplash.com/photo-1546445317-29f4545e9d53?w=600",
    "house": "https://images.unsplash.com/photo-1518780664697-55e3ad937233?w=600",
    "clouds": "https://images.unsplash.com/photo-1534088568595-a066f410bcda?w=600",
    "forest": "https://images.unsplash.com/photo-1448375240586-882707db888b?w=600",
    "lion": "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600",
    "mango": "https://images.unsplash.com/photo-1553279768-865429fa0078?w=600",
    "moon": "https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e1/FullMoon2010.jpg/960px-FullMoon2010.jpg",
    "ocean": "https://images.unsplash.com/photo-1524704654690-b56c05c78a00?w=600",
    "peacock": "https://images.unsplash.com/photo-1536514498073-50e69d39c6cf?w=600",
    "rabbit": "https://images.unsplash.com/photo-1585110396000-c9ffd4e4b308?w=600",
    "sun": "https://thumb.wikimedia.org/wikipedia/commons/thumb/8/83/The_Sun_in_white_light.jpg/960px-The_Sun_in_white_light.jpg",
    "tiger": "https://images.unsplash.com/photo-1561731216-c3a4d99437d5?w=600",
    "rainbow": "https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5c/Double-alaskan-rainbow.jpg/960px-Double-alaskan-rainbow.jpg",
    "plane": "https://images.unsplash.com/photo-1436491865332-7a61a109cc05?w=600",
    "stars": "https://images.unsplash.com/photo-1506703719100-a0f3a48c0f86?w=600",
    "lotus": "https://thumb.wikimedia.org/wikipedia/commons/thumb/e/ed/Sacred_lotus_Nelumbo_nucifera.jpg/960px-Sacred_lotus_Nelumbo_nucifera.jpg",
    "butterfly": "https://thumb.wikimedia.org/wikipedia/commons/thumb/7/73/Monarch_Butterfly_Danaus_plexippus_Male_2664px.jpg/960px-Monarch_Butterfly_Danaus_plexippus_Male_2664px.jpg",
    "monkey": "https://images.unsplash.com/photo-1540573133985-87b6da6d54a9?w=600",
    "turtle": "https://images.unsplash.com/photo-1437622368342-7a3d73a34c8f?w=600",
    "plant": "https://images.unsplash.com/photo-1485955900006-10f4d324d411?w=600",
    "leaf": "https://images.unsplash.com/photo-1518531933037-91b2f5f229cc?w=600",
    "coconut": "https://thumb.wikimedia.org/wikipedia/commons/thumb/3/32/Cocos_nucifera_-_K%C3%B6hler%E2%80%93s_Medizinal-Pflanzen-187.jpg/960px-Cocos_nucifera_-_K%C3%B6hler%E2%80%93s_Medizinal-Pflanzen-187.jpg",
    "pigeon": "https://thumb.wikimedia.org/wikipedia/commons/thumb/1/10/Columba_livia_%28Rock_Dove%2C_wild%29%2C_Duncansby_Head%2C_Caithness%2C_Scotland_1.jpg/960px-Columba_livia_%28Rock_Dove%2C_wild%29%2C_Duncansby_Head%2C_Caithness%2C_Scotland_1.jpg",
    "crow": "https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c9/Corvus_splendens.jpg/960px-Corvus_splendens.jpg",
    "dino": "https://thumb.wikimedia.org/wikipedia/commons/thumb/9/94/Tyrannosaurus_Rex_Holotype.jpg/960px-Tyrannosaurus_Rex_Holotype.jpg",
    "taj": "https://images.unsplash.com/photo-1564507592333-c60657eea523?w=600",
    "palace": "https://images.unsplash.com/photo-1590073242678-70ee3fc28e8e?w=600",
    "space": "https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=600",
}

def sql_str(v: str) -> str:
    return "'" + v.replace("'", "''") + "'"

def build_alphabets():
    items = [
        ("A", "Apple", "Seb", "A-a-Apple!", "apple"), ("B", "Ball", "Gend", "B-b-Ball!", "ball"),
        ("C", "Cat", "Billi", "C-c-Cat!", "cat"), ("D", "Dog", "Kutta", "D-d-Dog!", "dog"),
        ("E", "Elephant", "Haathi", "E-e-Elephant!", "elephant"), ("F", "Fish", "Machhli", "F-f-Fish!", "fish"),
        ("G", "Green Leaf", "Hara Patta", "G-g-Green!", "leaf"), ("H", "House", "Ghar", "H-h-House!", "house"),
        ("I", "India Taj", "Taj Mahal", "I-i-India!", "taj"), ("J", "Jungle", "Jungle", "J-j-Jungle!", "forest"),
        ("K", "King Lion", "Sher Raja", "K-k-King!", "lion"), ("L", "Lotus", "Kamal", "L-l-Lotus!", "lotus"),
        ("M", "Mango", "Aam", "M-m-Mango!", "mango"), ("N", "Night Moon", "Chanda", "N-n-Night!", "moon"),
        ("O", "Ocean", "Samundar", "O-o-Ocean!", "ocean"), ("P", "Peacock", "Mor", "P-p-Peacock!", "peacock"),
        ("Q", "Queen Palace", "Rani Mahal", "Q-q-Queen!", "palace"), ("R", "Rabbit", "Khargosh", "R-r-Rabbit!", "rabbit"),
        ("S", "Sun", "Sooraj", "S-s-Sun!", "sun"), ("T", "Tiger", "Baagh", "T-t-Tiger!", "tiger"),
        ("U", "Up Clouds", "Baadal", "U-u-Up!", "clouds"), ("V", "Vibrant Rainbow", "Indradhanush", "V-v-Vibrant!", "rainbow"),
        ("W", "Wings Plane", "Hawai Jahaz", "W-w-Wings!", "plane"), ("X", "X-Ray Space", "Space Star", "X-x-Xray!", "space"),
        ("Y", "Yellow Sun", "Peela Sooraj", "Y-y-Yellow!", "sun"), ("Z", "Zoo Monkey", "Bandar", "Z-z-Zoo!", "monkey"),
    ]
    rows = []
    for idx, (ltr, word, hin, ph, ikey) in enumerate(items, 1):
        screens = [{"screen": 1, "letter": ltr, "word": word, "hindi": hin, "phonics": ph, "image_url": IMG[ikey]}]
        rows.append((
            f"alpha_{ltr.lower()}", "alphabet", "Alphabet", "Nursery", "age_3_5", 3, 6, "english", "Easy",
            "alphabet,series_first,random_after", "Playful Phonics Teacher",
            f"{ltr} for {word} ({hin})", f"Bolo mere saath! {ltr} for {word}! {ph}",
            json.dumps([word]), "[]", "{}", json.dumps(screens), json.dumps([ltr.lower(), word.lower()]), 0,
            ph, f"{ltr} for {word} ({hin})! Shabash!", "", "", IMG[ikey], "🔤", 2, "school", idx
        ))
    return rows

def build_varnamala():
    items = [
        ("अ", "अनार / Amrit", "Pomegranate", "apple"), ("आ", "आम", "Mango", "mango"),
        ("इ", "इंद्रधनुष", "Rainbow", "rainbow"), ("ई", "ईश्वर प्रकृति", "Nature", "forest"),
        ("उ", "उड़ान (जहाज़)", "Airplane", "plane"), ("ऊ", "ऊँची मीनार", "Tall Tower", "taj"),
        ("ए", "एक तारा", "One Star", "stars"), ("ऐ", "ऐतिहासिक महल", "Palace", "palace"),
        ("ओ", "ओस की बूंद", "Dew Leaf", "leaf"), ("औ", "औषधि पौधा", "Plant", "plant"),
        ("अं", "अंतरिक्ष", "Space", "space"), ("अः", "अः प्रातः सूरज", "Morning Sun", "sun"),
        ("क", "कमल", "Lotus", "lotus"), ("ख", "खरगोश", "Rabbit", "rabbit"),
        ("ग", "गाय", "Cow", "cow"), ("घ", "घर", "House", "house"),
        ("च", "चंदा मामा", "Moon", "moon"), ("ज", "जंगल", "Forest", "forest"),
        ("त", "तितली", "Butterfly", "butterfly"), ("न", "नारियल", "Coconut", "coconut"),
        ("ब", "बंदर", "Monkey", "monkey"), ("म", "मोर", "Peacock", "peacock"),
        ("श", "शेर", "Lion", "lion"), ("ह", "हाथी", "Elephant", "elephant"),
    ]
    rows = []
    for idx, (ltr, word, eng, ikey) in enumerate(items, 1):
        screens = [{"screen": 1, "letter": ltr, "word": word, "english": eng, "image_url": IMG[ikey]}]
        rows.append((
            f"varn_{idx:02d}", "varnamala", "Hindi", "LKG", "age_3_5", 3, 7, "hindi", "Easy",
            "varnamala,hindi,series_first,random_after", "Warm Hindi Didi Teacher",
            f"{ltr} से {word} ({eng})", f"मेरे साथ बोलो! {ltr} से {word}!",
            json.dumps([word]), "[]", "{}", json.dumps(screens), json.dumps([ltr, word.lower(), eng.lower()]), 0,
            f"{ltr} से {word}", f"शाबाश! {ltr} से {word} ({eng})!", "", "", IMG[ikey], "🪷", 2, "school", idx
        ))
    return rows

def build_counting():
    hin_nums = [
        (1, "Ek", "One", "apple"), (2, "Do", "Two", "ball"), (3, "Teen", "Three", "cat"),
        (4, "Chaar", "Four", "dog"), (5, "Paanch", "Five", "mango"), (6, "Chhah", "Six", "fish"),
        (7, "Saat", "Seven", "rainbow"), (8, "Aath", "Eight", "stars"), (9, "Nau", "Nine", "butterfly"),
        (10, "Das", "Ten", "sun"), (11, "Gyaarah", "Eleven", "moon"), (12, "Baarah", "Twelve", "clouds"),
        (13, "Terah", "Thirteen", "lion"), (14, "Chaudah", "Fourteen", "elephant"), (15, "Pandrah", "Fifteen", "tiger"),
        (16, "Solah", "Sixteen", "rabbit"), (17, "Satrah", "Seventeen", "monkey"), (18, "Athaarah", "Eighteen", "peacock"),
        (19, "Unnees", "Nineteen", "turtle"), (20, "Bees", "Twenty", "lotus"),
        (25, "Pachchees", "Twenty-Five", "plant"), (30, "Tees", "Thirty", "forest"),
        (40, "Chaalees", "Forty", "ocean"), (50, "Pachaas", "Fifty", "plane"),
        (60, "Saath", "Sixty", "taj"), (70, "Sattar", "Seventy", "palace"),
        (80, "Assi", "Eighty", "dino"), (90, "Nabbe", "Ninety", "space"),
        (99, "Ninyaanve", "Ninety-Nine", "stars"), (100, "Sau", "One Hundred", "sun"),
    ]
    rows = []
    for idx, (num, hin, eng, ikey) in enumerate(hin_nums, 1):
        ag = "age_3_5" if num <= 20 else ("age_5_8" if num <= 60 else "age_9_12")
        amin, amax = (3, 6) if num <= 20 else ((5, 9) if num <= 60 else (8, 12))
        diff = "Easy" if num <= 20 else ("Medium" if num <= 60 else "Hard")
        screens = [{"screen": 1, "number": num, "hindi": hin, "english": eng, "image_url": IMG[ikey]}]
        rows.append((
            f"cnt_{num:03d}", "counting", "Math", "Nursery" if num <= 20 else "Class 2", ag, amin, amax,
            "hinglish", diff, "counting,numbers,series_first,random_after", "Energetic Number Coach",
            f"{num} — {eng} ({hin})", f"Ginti bolo champ! {num} yaani {eng} ({hin})!",
            json.dumps([str(num), eng, hin]), "[]", "{}", json.dumps(screens),
            json.dumps([str(num), eng.lower(), hin.lower()]), 0,
            f"{num} = {eng} ({hin})", f"Superstar! {num} ko {eng} aur Hindi mein {hin} kehte hain!",
            "", "", IMG[ikey], "🔢", 2, "school", idx
        ))
    return rows

def main():
    rows = build_alphabets() + build_varnamala() + build_counting()
    lines = [
        "BEGIN;",
        "ALTER TABLE kids_learning_resource ADD COLUMN IF NOT EXISTS ai_persona_hint TEXT NOT NULL DEFAULT '';",
        "ALTER TABLE kids_learning_resource ADD COLUMN IF NOT EXISTS screens_json JSONB NOT NULL DEFAULT '[]'::jsonb;",
    ]
    for r in rows:
        (rid, rtype, cat, cls, ag, amin, amax, lang, diff, tags, persona, title, prompt,
         opts, opt_imgs, puz_cfg, screens, acc, cidx, hint, exp, story, moral, img, emo, stars, wtag, sort_o) = r
        lines.append(
            "INSERT INTO kids_learning_resource "
            "(id, resource_type, category, class_level, age_group_id, age_min, age_max, language, difficulty, tags, ai_persona_hint, "
            "title, prompt_text, options_json, option_images_json, puzzle_config_json, screens_json, accepted_answers_json, correct_index, "
            "hint_text, explanation, story_content, moral_text, image_url, emoji, reward_stars, world_tag, sort_order, is_active, updated_at) "
            f"VALUES ({sql_str(rid)}, {sql_str(rtype)}, {sql_str(cat)}, {sql_str(cls)}, {sql_str(ag)}, {amin}, {amax}, "
            f"{sql_str(lang)}, {sql_str(diff)}, {sql_str(tags)}, {sql_str(persona)}, {sql_str(title)}, {sql_str(prompt)}, "
            f"{sql_str(opts)}::jsonb, {sql_str(opt_imgs)}::jsonb, {sql_str(puz_cfg)}::jsonb, {sql_str(screens)}::jsonb, "
            f"{sql_str(acc)}::jsonb, {cidx}, {sql_str(hint)}, {sql_str(exp)}, {sql_str(story)}, {sql_str(moral)}, "
            f"{sql_str(img)}, {sql_str(emo)}, {stars}, {sql_str(wtag)}, {sort_o}, TRUE, now()) "
            "ON CONFLICT (id) DO UPDATE SET "
            "ai_persona_hint=EXCLUDED.ai_persona_hint, screens_json=EXCLUDED.screens_json, "
            "title=EXCLUDED.title, prompt_text=EXCLUDED.prompt_text, image_url=EXCLUDED.image_url, updated_at=now();"
        )

    # Auto-enrich ALL stories with screen-by-screen scenes (Scene 1 -> Scene 2 -> Moral) + Expressive Storyteller persona
    lines.append("""
UPDATE kids_learning_resource
SET ai_persona_hint = CASE
        WHEN ai_persona_hint = '' AND resource_type = 'story' THEN 'Expressive Moral Storyteller'
        WHEN ai_persona_hint = '' AND resource_type = 'puzzle' THEN 'Playful Puzzle Guide'
        WHEN ai_persona_hint = '' AND resource_type = 'question' THEN 'Smart Quiz Master'
        ELSE ai_persona_hint
    END,
    screens_json = CASE
        WHEN resource_type = 'story' AND jsonb_array_length(screens_json) = 0 THEN
            jsonb_build_array(
                jsonb_build_object('screen', 1, 'title', title || ' — Shuruat', 'text', COALESCE(NULLIF(split_part(story_content, '.', 1), ''), story_content), 'image_url', image_url),
                jsonb_build_object('screen', 2, 'title', title || ' — Aage Kya Hua?', 'text', COALESCE(NULLIF(trim(substr(story_content, length(split_part(story_content, '.', 1)) + 2)), ''), story_content), 'image_url', image_url),
                jsonb_build_object('screen', 3, 'title', 'Seekh (Moral) 🌟', 'text', COALESCE(NULLIF(moral_text, ''), 'Hamesha achha bano aur seekhte raho!'), 'image_url', image_url)
            )
        ELSE screens_json
    END
WHERE resource_type IN ('story', 'puzzle', 'question');
COMMIT;
SELECT resource_type, COUNT(*) FROM kids_learning_resource WHERE is_active = TRUE GROUP BY resource_type ORDER BY resource_type;
""")
    sql = "\n".join(lines)
    proc = subprocess.run(
        ["docker", "exec", "-i", "puruva_postgres", "psql", "-U", "pruva", "-d", "pruva_voice"],
        input=sql, text=True, capture_output=True, encoding="utf-8"
    )
    print(proc.stdout[-800:])
    if proc.returncode != 0:
        print("ERR:", proc.stderr)
        raise SystemExit(proc.returncode)

if __name__ == "__main__":
    main()
