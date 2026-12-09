"""
Upgrade ALL 52 Kids Stories in PostgreSQL `kids_learning_resource` to rich 10-screen cinematic storyboards
(`screens_json`) with distinct verified images per screen, varied motion effects
(zoom_in, zoom_out, slide_left, slide_right, fixed), and Screen 10 dedicated to Moral of the Story.
"""
import json
import subprocess

# Verified HD scene images grouped by story atmosphere so every 10-screen story has 10 distinct visual frames
STORY_BACKDROPS = {
    "jungle": [
        "https://images.unsplash.com/photo-1448375240586-882707db888b?w=600",
        "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600",
        "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600",
        "https://images.unsplash.com/photo-1540573133985-87b6da6d54a9?w=600",
        "https://images.unsplash.com/photo-1561731216-c3a4d99437d5?w=600",
        "https://images.unsplash.com/photo-1585110396000-c9ffd4e4b308?w=600",
        "https://images.unsplash.com/photo-1536514498073-50e69d39c6cf?w=600",
        "https://images.unsplash.com/photo-1518531933037-91b2f5f229cc?w=600",
        "https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5c/Double-alaskan-rainbow.jpg/960px-Double-alaskan-rainbow.jpg",
        "https://images.unsplash.com/photo-1506703719100-a0f3a48c0f86?w=600",
    ],
    "nature": [
        "https://thumb.wikimedia.org/wikipedia/commons/thumb/8/83/The_Sun_in_white_light.jpg/960px-The_Sun_in_white_light.jpg",
        "https://images.unsplash.com/photo-1534088568595-a066f410bcda?w=600",
        "https://images.unsplash.com/photo-1485955900006-10f4d324d411?w=600",
        "https://thumb.wikimedia.org/wikipedia/commons/thumb/7/73/Monarch_Butterfly_Danaus_plexippus_Male_2664px.jpg/960px-Monarch_Butterfly_Danaus_plexippus_Male_2664px.jpg",
        "https://images.unsplash.com/photo-1524704654690-b56c05c78a00?w=600",
        "https://images.unsplash.com/photo-1522069169874-c58ec4b76be5?w=600",
        "https://images.unsplash.com/photo-1437622368342-7a3d73a34c8f?w=600",
        "https://thumb.wikimedia.org/wikipedia/commons/thumb/e/ed/Sacred_lotus_Nelumbo_nucifera.jpg/960px-Sacred_lotus_Nelumbo_nucifera.jpg",
        "https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f6/Full_cycle_of_a_Sunset_on_the_high_plains_of_the_Mojave_Desert.jpg/960px-Full_cycle_of_a_Sunset_on_the_high_plains_of_the_Mojave_Desert.jpg",
        "https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e1/FullMoon2010.jpg/960px-FullMoon2010.jpg",
    ],
    "india_space": [
        "https://images.unsplash.com/photo-1564507592333-c60657eea523?w=600",
        "https://images.unsplash.com/photo-1587474260584-136574528ed5?w=600",
        "https://images.unsplash.com/photo-1548013146-72479768bada?w=600",
        "https://images.unsplash.com/photo-1590073242678-70ee3fc28e8e?w=600",
        "https://images.unsplash.com/photo-1436491865332-7a61a109cc05?w=600",
        "https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=600",
        "https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e1/FullMoon2010.jpg/960px-FullMoon2010.jpg",
        "https://images.unsplash.com/photo-1506703719100-a0f3a48c0f86?w=600",
        "https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5c/Double-alaskan-rainbow.jpg/960px-Double-alaskan-rainbow.jpg",
        "https://thumb.wikimedia.org/wikipedia/commons/thumb/8/83/The_Sun_in_white_light.jpg/960px-The_Sun_in_white_light.jpg",
    ],
}

MOTIONS = [
    "zoom_in", "slide_left", "zoom_out", "slide_right", "zoom_in",
    "fixed", "slide_left", "zoom_out", "zoom_in", "fixed"
]

def sql_str(v: str) -> str:
    return "'" + v.replace("'", "''") + "'"

def fetch_stories():
    proc = subprocess.run(
        [
            "docker", "exec", "puruva_postgres", "psql", "-U", "pruva", "-d", "pruva_voice",
            "-t", "-A", "-F", "\t", "-c",
            "SELECT id, title, COALESCE(story_content,''), COALESCE(moral_text,''), COALESCE(image_url,'') FROM kids_learning_resource WHERE resource_type = 'story' ORDER BY sort_order, id;"
        ],
        capture_output=True, text=True, encoding="utf-8"
    )
    rows = []
    for line in proc.stdout.splitlines():
        if not line.strip():
            continue
        parts = line.split("\t")
        if len(parts) >= 5:
            rows.append(parts[:5])
    return rows

def build_10_screens(sid: str, title: str, body: str, moral: str, hero_img: str):
    low = (title + " " + body).lower()
    if any(w in low for w in ["taj", "qila", "qutub", "birbal", "space", "chanda", "taare", "jahaz", "dinosaur"]):
        pool = list(STORY_BACKDROPS["india_space"])
    elif any(w in low for w in ["paani", "baadal", "sooraj", "titli", "machhli", "kamal", "paudha", "rainbow", "sunset"]):
        pool = list(STORY_BACKDROPS["nature"])
    else:
        pool = list(STORY_BACKDROPS["jungle"])

    # Put hero_img on Screen 1 and ensure all 10 screens have distinct images
    imgs = []
    if hero_img:
        imgs.append(hero_img)
    for u in pool:
        if u not in imgs:
            imgs.append(u)
    while len(imgs) < 10:
        imgs.append(STORY_BACKDROPS["jungle"][len(imgs) % 10])
    imgs = imgs[:10]

    sentences = [s.strip() for s in body.replace("।", ".").split(".") if s.strip()]
    s1 = sentences[0] + "." if len(sentences) > 0 else f"Ek baar ki baat hai, '{title}' ki pyari kahani shuru hoti hai!"
    s2 = sentences[1] + "." if len(sentences) > 1 else "Us sundar jagah par sabhi dost khushi-khushi saath rehte the."
    s3 = sentences[2] + "." if len(sentences) > 2 else "Ek din achanak ek mazedaar aur bada mod aa gaya!"
    s4 = sentences[3] + "." if len(sentences) > 3 else "Sabhi doston ne milkar samajhdari se raasta dhoondha."
    moral_clean = moral.strip() if moral.strip() else "Hamesha achha bano, sabki madad karo aur lagatar seekhte raho!"

    screen_texts = [
        (f"1. {title} — Shuruat", f"Chalo superstar, aaj sunte hain '{title}' ki kahani! {s1}"),
        ("2. Sundar Nazara", f"Aas-paas hariyali aur roshni thi. {s2}"),
        ("3. Kahani Aage Badhi", f"Dheere-dheere din aage badha aur sab apna kaam kar rahe the."),
        ("4. Ek Naya Mod", f"Tabhi dekho kya hua! {s3}"),
        ("5. Sochne ka Waqt", "Is mushkil ko dekh kar sabne shaant dimaag se sochna shuru kiya."),
        ("6. Smart Idea!", f"Achanak ek zabardast idea aaya! {s4}"),
        ("7. Himmat aur Koshish", "Bina dare aur bina haar maane himmat ke saath koshish ki gayi!"),
        ("8. Madad aur Dosti", "Achhe doston aur sahi soch ne poora kaam aasan bana diya!"),
        ("9. Khushiyon ka Jashn 🎉", "Sabhi bahut khush hue aur taalio se poora maahaul goonj utha!"),
        ("10. Moral of the Story 🌟", f"Is kahani se humein yeh seekh milti hai: {moral_clean}"),
    ]

    screens = []
    for i, (stitle, stext) in enumerate(screen_texts):
        screens.append({
            "screen": i + 1,
            "title": stitle,
            "text": stext,
            "image_url": imgs[i],
            "motion": MOTIONS[i],
            "is_moral": (i == 9),
        })
    return screens

def main():
    stories = fetch_stories()
    print(f"Found {len(stories)} stories in PostgreSQL")
    lines = ["BEGIN;"]
    for sid, title, body, moral, hero_img in stories:
        screens = build_10_screens(sid, title, body, moral, hero_img)
        lines.append(
            f"UPDATE kids_learning_resource SET screens_json = {sql_str(json.dumps(screens, ensure_ascii=False))}::jsonb, updated_at = now() WHERE id = {sql_str(sid)};"
        )
    lines.append("COMMIT;")
    lines.append("SELECT COUNT(*) AS stories_with_10_screens FROM kids_learning_resource WHERE resource_type='story' AND jsonb_array_length(screens_json) >= 10;")
    sql = "\n".join(lines)
    proc = subprocess.run(
        ["docker", "exec", "-i", "puruva_postgres", "psql", "-U", "pruva", "-d", "pruva_voice"],
        input=sql, text=True, capture_output=True, encoding="utf-8"
    )
    print(proc.stdout[-400:])
    if proc.returncode != 0:
        print("ERR:", proc.stderr)
        raise SystemExit(proc.returncode)

if __name__ == "__main__":
    main()
