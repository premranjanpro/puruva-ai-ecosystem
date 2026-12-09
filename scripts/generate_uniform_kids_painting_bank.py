#!/usr/bin/env python3
"""
Generates a 100% uniform Kids Picture-Book Painting illustration pack (PNG 640x420)
for ALL requested categories and syncs them into PostgreSQL via Admin API:
  - 20 Animals, 20 Birds, 20 Plants, 20 Flowers, 20 Vegetables, 20 Fruits
  - 20 India Favourite Places, 20 Vehicles, 20 Mammals, 20 Water Animals
  - All 26 English Alphabets (A-Z), All 46 Hindi Varnamala, All 20 Maths Counting
  - Uniform Storybook Backgrounds for all existing Stories (10-screen consistency)
"""

import concurrent.futures
import json
import os
import random
import urllib.request
from pathlib import Path
from typing import Dict, List, Tuple

from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parent.parent
ART_DIR = REPO_ROOT / "api_puruva" / "wwwroot" / "kids-art"
CACHE_DIR = ART_DIR / "_openmoji_cache"
ART_DIR.mkdir(parents=True, exist_ok=True)
CACHE_DIR.mkdir(parents=True, exist_ok=True)

API_BASE = "http://localhost:3000"

FONT_HI = "C:/Windows/Fonts/Nirmala.ttc"
FONT_EN = "C:/Windows/Fonts/comicbd.ttf"

# Category-themed uniform pastel painting palettes: (sky_top, sky_bot, hill_back, hill_front, accent_hex)
PALETTES: Dict[str, Tuple[Tuple[int, int, int], ...]] = {
    "Animals": ((214, 245, 255), (255, 249, 224), (167, 224, 150), (116, 198, 122), (245, 158, 11)),
    "Birds": ((196, 234, 255), (242, 250, 255), (168, 225, 210), (120, 204, 184), (14, 165, 233)),
    "Plants": ((220, 248, 232), (249, 253, 235), (154, 222, 154), (98, 186, 110), (22, 163, 74)),
    "Flowers": ((255, 228, 242), (255, 247, 230), (190, 232, 174), (140, 208, 134), (236, 72, 153)),
    "Vegetables": ((236, 250, 220), (255, 248, 225), (178, 224, 146), (132, 196, 102), (101, 163, 13)),
    "Fruits": ((255, 238, 214), (255, 251, 235), (206, 236, 164), (156, 210, 116), (249, 115, 22)),
    "India Places": ((255, 232, 202), (255, 248, 232), (242, 196, 154), (218, 158, 114), (217, 119, 6)),
    "Vehicles": ((218, 236, 255), (244, 248, 255), (186, 206, 236), (148, 174, 218), (59, 130, 246)),
    "Mammals": ((238, 230, 255), (255, 248, 238), (184, 224, 172), (138, 198, 132), (139, 92, 246)),
    "Water Animals": ((186, 238, 255), (224, 248, 255), (102, 202, 236), (56, 174, 222), (6, 182, 212)),
    "Alphabet": ((254, 243, 199), (255, 251, 235), (226, 232, 252), (196, 208, 248), (99, 102, 241)),
    "Hindi": ((255, 236, 210), (255, 248, 236), (253, 214, 176), (248, 186, 134), (234, 88, 12)),
    "Math": ((224, 248, 240), (244, 253, 248), (180, 234, 216), (126, 214, 186), (16, 185, 129)),
    "Stories": ((226, 220, 255), (252, 236, 248), (164, 204, 182), (118, 178, 154), (124, 58, 237)),
}


def emoji_to_hex(em: str) -> str:
    codes = [f"{ord(ch):X}" for ch in em if ord(ch) not in (0xFE0F, 0x200D)]
    return "-".join(codes)


def fetch_openmoji(em: str) -> Image.Image | None:
    """Fetch glossy 3D Fluent Emoji first, falling back to OpenMoji 618px / Twemoji."""
    hx = emoji_to_hex(em)
    candidates = [hx, hx.split("-")[0]] if "-" in hx else [hx]
    for code in candidates:
        p3d = CACHE_DIR / f"3d_{code.lower()}.webp"
        if p3d.exists() and p3d.stat().st_size > 200:
            try:
                return Image.open(p3d).convert("RGBA")
            except Exception:
                pass
        url_3d = f"https://cdn.jsdelivr.net/npm/@lobehub/fluent-emoji-3d@1.0.0/assets/{code.lower()}.webp"
        try:
            req = urllib.request.Request(url_3d, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=8) as r:
                data = r.read()
                if len(data) > 200:
                    p3d.write_bytes(data)
                    return Image.open(p3d).convert("RGBA")
        except Exception:
            pass

        p = CACHE_DIR / f"{code}.png"
        if p.exists() and p.stat().st_size > 200:
            try:
                return Image.open(p).convert("RGBA")
            except Exception:
                pass
        url = f"https://cdn.jsdelivr.net/gh/hfg-gmuend/openmoji@15.0.0/color/618x618/{code}.png"
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=8) as r:
                data = r.read()
                if len(data) > 200:
                    p.write_bytes(data)
                    return Image.open(p).convert("RGBA")
        except Exception:
            pass
        # Fallback to Twemoji 72x72 upscaled cleanly
        t_url = f"https://cdn.jsdelivr.net/gh/twitter/twemoji@14.0.2/assets/72x72/{code.lower()}.png"
        try:
            req = urllib.request.Request(t_url, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=8) as r:
                data = r.read()
                if len(data) > 200:
                    p.write_bytes(data)
                    return Image.open(p).convert("RGBA")
        except Exception:
            pass
    return None


def _load_font(path: str, size: int) -> ImageFont.FreeTypeFont:
    try:
        return ImageFont.truetype(path, size)
    except Exception:
        return ImageFont.load_default()


def render_painting_card(
    slug: str,
    category: str,
    title: str,
    subtitle_hi: str,
    emoji: str,
    badge_letter: str = "",
) -> str:
    out_file = ART_DIR / f"{slug}.png"
    W, H = 640, 420
    sky_top, sky_bot, hill_b, hill_f, accent = PALETTES.get(category, PALETTES["Animals"])

    img = Image.new("RGBA", (W, H), (*sky_top, 255))
    draw = ImageDraw.Draw(img)

    # 1. Soft painterly gradient sky
    for y in range(H):
        t = y / (H - 1)
        r = int(sky_top[0] * (1 - t) + sky_bot[0] * t)
        g = int(sky_top[1] * (1 - t) + sky_bot[1] * t)
        b = int(sky_top[2] * (1 - t) + sky_bot[2] * t)
        draw.line([(0, y), (W, y)], fill=(r, g, b, 255))

    # 2. Painterly sun & fluffy storybook clouds
    draw.ellipse([48, 36, 118, 106], fill=(255, 224, 102, 230))
    for cx, cy, cw in [(460, 56, 86), (510, 46, 72), (170, 74, 70)]:
        draw.ellipse([cx, cy, cx + cw, cy + 40], fill=(255, 255, 255, 210))
        draw.ellipse([cx + 18, cy - 12, cx + cw - 12, cy + 32], fill=(255, 255, 255, 225))

    # 3. Layered rolling hills (kids picture-book landscape)
    draw.ellipse([-120, 255, 420, 470], fill=(*hill_b, 255))
    draw.ellipse([220, 245, 760, 480], fill=(*hill_b, 255))
    draw.ellipse([-80, 295, 720, 520], fill=(*hill_f, 255))

    # 4. Soft glowing 3D studio spotlight + cast shadow (large open framing)
    cx, cy = W // 2, 178
    draw.ellipse([cx - 148, cy - 148, cx + 148, cy + 148], fill=(255, 255, 255, 130))
    draw.ellipse([cx - 120, cy - 120, cx + 120, cy + 120], fill=(255, 252, 245, 210))
    draw.ellipse([cx - 96, cy + 94, cx + 96, cy + 128], fill=(30, 41, 59, 45))

    # 5. Decorative sparkle stars around 3D stage
    for sx, sy, sr in [(126, 118, 9), (514, 122, 10), (144, 248, 8), (496, 244, 9)]:
        draw.ellipse([sx - sr, sy - sr, sx + sr, sy + sr], fill=(255, 214, 68, 240))

    # 6. Large 3D centerpiece illustration (268px glossy 3D sprite OR bold giant letter)
    sprite = fetch_openmoji(emoji) if emoji else None
    if sprite is not None:
        sz = 268
        sp = sprite.resize((sz, sz), Image.Resampling.LANCZOS)
        # Soft drop shadow under 3D sprite
        alpha = sp.split()[3]
        shadow = Image.new("RGBA", (sz, sz), (15, 23, 42, 72))
        shadow.putalpha(alpha.point(lambda a: int(a * 0.28)))
        img.alpha_composite(shadow, (cx - sz // 2 + 8, cy - sz // 2 + 12))
        img.alpha_composite(sp, (cx - sz // 2, cy - sz // 2))
    elif badge_letter:
        f_big = _load_font(FONT_HI, 136)
        bbox = draw.textbbox((0, 0), badge_letter, font=f_big)
        tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
        draw.text((cx - tw // 2 + 5, cy - th // 2 - 12), badge_letter, font=f_big, fill=(15, 23, 42, 60))
        draw.text((cx - tw // 2, cy - th // 2 - 18), badge_letter, font=f_big, fill=(*accent, 255))

    # Corner letter/number badge if provided alongside illustration
    if badge_letter and sprite is not None:
        draw.rounded_rectangle([24, 22, 132, 84], radius=18, fill=(*accent, 240), outline=(255, 255, 255, 240), width=3)
        f_corner = _load_font(FONT_HI, 38)
        bb = draw.textbbox((0, 0), badge_letter, font=f_corner)
        draw.text((78 - (bb[2] - bb[0]) // 2, 50 - (bb[3] - bb[1]) // 2 - 4), badge_letter, font=f_corner, fill=(255, 255, 255, 255))

    # 7. Top-right category tag pill
    f_cat = _load_font(FONT_EN, 18)
    cat_txt = category.upper()
    cbb = draw.textbbox((0, 0), cat_txt, font=f_cat)
    cw = (cbb[2] - cbb[0]) + 28
    draw.rounded_rectangle([W - cw - 20, 22, W - 20, 58], radius=16, fill=(255, 255, 255, 235), outline=(*accent, 220), width=2)
    draw.text((W - cw - 6, 29), cat_txt, font=f_cat, fill=(*accent, 255))

    # 8. Bottom storybook cream ribbon banner with bilingual label
    draw.rounded_rectangle([34, 326, W - 34, 398], radius=22, fill=(255, 255, 255, 245), outline=(*accent, 240), width=4)
    label_full = f"{title}  ({subtitle_hi})" if subtitle_hi and subtitle_hi != title else title
    f_lbl = _load_font(FONT_HI, 27 if len(label_full) <= 28 else 22)
    lbb = draw.textbbox((0, 0), label_full, font=f_lbl)
    draw.text((W // 2 - (lbb[2] - lbb[0]) // 2, 344), label_full, font=f_lbl, fill=(26, 22, 56, 255))

    # 9. Clean uniform outer storybook frame border
    draw.rounded_rectangle([4, 4, W - 5, H - 5], radius=24, outline=(*accent, 255), width=6)

    img.convert("RGB").save(out_file, format="PNG", optimize=True)
    return f"/api/kids/art/{slug}.png"


# ---------------------------------------------------------------------------
# Complete Verified Datasets for Every Requested Kids Category
# ---------------------------------------------------------------------------
ANIMAL_ITEMS = [
    ("lion", "Lion", "शेर", "🦁", "Jungle ka Raja kaun hai?"),
    ("elephant", "Elephant", "हाथी", "🐘", "Lambi soond wala sabse bada janwar kaun hai?"),
    ("tiger", "Tiger", "बाघ", "🐯", "Bharat ka Rashtriya Pashu (National Animal) kaun hai?"),
    ("monkey", "Monkey", "बंदर", "🐵", "Pedon par koodne aur kela khane wala dost kaun hai?"),
    ("bear", "Bear", "भालू", "🐻", "Shahad pasand karne wala bhaari dost kaun hai?"),
    ("giraffe", "Giraffe", "जिराफ", "🦒", "Sabse lambi gardan wala janwar kaun hai?"),
    ("zebra", "Zebra", "जेब्रा", "🦓", "Kaale aur safed dhariyon wala janwar kaun hai?"),
    ("kangaroo", "Kangaroo", "कंगारू", "🦘", "Apni pouch mein bachche ko kaun rakhta hai?"),
    ("panda", "Panda", "पांडा", "🐼", "Baans (Bamboo) khane wala pyara black-white bear kaun hai?"),
    ("deer", "Deer", "हिरण", "🦌", "Tez daudne aur sundar seenghon wala janwar kaun hai?"),
    ("fox", "Fox", "लोमड़ी", "🦊", "Chatur aur chalak jungle dost kaun hai?"),
    ("wolf", "Wolf", "भेड़िया", "🐺", "Raat ko chand dekh kar aawaz kaun nikalta hai?"),
    ("hippo", "Hippo", "दरियाई घोड़ा", "🦛", "Paani aur keechad mein rehne wala mota janwar kaun hai?"),
    ("rhino", "Rhino", "गैंडा", "🦏", "Naak par mazboot seengh kiske hota hai?"),
    ("crocodile", "Crocodile", "मगरमच्छ", "🐊", "Nadi mein rehne wala lambe daanton wala jeev kaun hai?"),
    ("rabbit", "Rabbit", "खरगोश", "🐰", "Gajar khane aur uchhal-kood karne wala dost kaun hai?"),
    ("squirrel", "Squirrel", "गिलहरी", "🐿️", "Ped par daudne aur badam khane wali dost kaun hai?"),
    ("camel", "Camel", "ऊँट", "🐪", "Registan ka Jahaz (Ship of Desert) kaun kehlata hai?"),
    ("koala", "Koala", "कोआला", "🐨", "Pedon par sone wala cute dost kaun hai?"),
    ("leopard", "Leopard", "तेंदुआ", "🐆", "Tez chhalang lagane aur spots wala janwar kaun hai?"),
]

BIRD_ITEMS = [
    ("peacock", "Peacock", "मोर", "🦚", "Bharat ka Rashtriya Pakshi kaun hai jo baarish mein naachta hai?"),
    ("parrot", "Parrot", "तोता", "🦜", "Hari chonch aur meethi boli wala pakshi kaun hai?"),
    ("eagle", "Eagle", "चील / बाज", "🦅", "Sabse oonchai par udne aur tez nazar wala pakshi kaun hai?"),
    ("owl", "Owl", "उल्लू", "🦉", "Raat ko jaagne wala aur badi aankhon wala pakshi kaun hai?"),
    ("sparrow", "Sparrow", "गौरैया", "🐦", "Chhota sa pyara ghar-aangan ka pakshi kaun hai?"),
    ("pigeon", "Pigeon", "कबूतर", "🕊️", "Shanti ka prateek aur gutar-goon karne wala pakshi kaun hai?"),
    ("swan", "Swan", "हंस", "🦢", "Safed aur sundar paani mein tairne wala pakshi kaun hai?"),
    ("duck", "Duck", "बत्तख", "🦆", "Quack-Quack bolne aur paani mein tairne wali pakshi kaun hai?"),
    ("flamingo", "Flamingo", "राजहंस", "🦩", "Ek pair par khade rehne wala gulabi pakshi kaun hai?"),
    ("penguin", "Penguin", "पेंगुइन", "🐧", "Barf mein rehne aur waddle karke chalne wala pakshi kaun hai?"),
    ("crow", "Crow", "कौवा", "🐦‍⬛", "Kaala rang aur kankad matke mein daalne wala pakshi kaun hai?"),
    ("rooster", "Rooster", "मुर्गा", "🐓", "Subah Kukdoo-Koo bolkar sabko kaun jagata hai?"),
    ("chick", "Chick", "चूजा", "🐥", "Murgi ka nanha peela bachcha kya kehlata hai?"),
    ("turkey", "Turkey", "टर्की", "🦃", "Gobble-gobble aawaz karne wala bada pakshi kaun hai?"),
    ("dove", "White Dove", "सफेद फाख्ता", "🕊️", "Safed pankhon wali shanti ki doot kaun hai?"),
    ("feather_bird", "Bluebird", "नीलकंठ", "🪶", "Sundar rangin pankhon wala pakshi pehchano!"),
    ("nest_bird", "Weaver Bird", "बया पक्षी", "🪺", "Apna sundar ghonsla bunne wala pakshi kaun hai?"),
    ("dodo", "Ostrich / Bird", "शुतुरमुर्ग", "🦤", "Sabse bada pakshi jo ud nahi sakta par tez daudta hai?"),
    ("blackbird", "Cuckoo / Koel", "कोयल", "🐦", "Aam ke ped par meethi kuhu-kuhu kaun gaati hai?"),
    ("baby_swan", "Crane", "सारस", "🦢", "Lambi tangon wala jheel ka pakshi kaun hai?"),
]

PLANT_ITEMS = [
    ("banyan", "Banyan Tree", "बरगद", "🌳", "Bharat ka Rashtriya Vriksh (National Tree) kaun sa hai?"),
    ("palm", "Coconut Palm", "नारियल पेड़", "🌴", "Samundar kinare ugne wala lamba ped kaun sa hai?"),
    ("pine", "Pine Tree", "देवदार / पाइन", "🌲", "Pahadon par ugne wala tikona hara ped kaun sa hai?"),
    ("bamboo", "Bamboo", "बांस", "🎍", "Sabse tezi se badhne wala hara paudha kaun sa hai?"),
    ("cactus", "Cactus", "नागफनी", "🌵", "Registan mein bina zyada paani ke kaun sa paudha ugta hai?"),
    ("tulsi", "Tulsi Plant", "तुलसी", "🌿", "Ghar mein pooja jaane wala aushadhi paudha kaun sa hai?"),
    ("clover", "Clover Leaf", "तिपतिया घास", "🍀", "Chaar pattiyon wala lucky hara paudha kaun sa hai?"),
    ("seedling", "Baby Sprout", "नन्हा अंकुर", "🌱", "Beej se sabse pehle nikalne wala hara paudha kya hai?"),
    ("wheat", "Wheat Plant", "गेहूं", "🌾", "Roti banane wala anaaj kis paudhe se aata hai?"),
    ("maple", "Maple Tree", "मेपल", "🍁", "Patjhad mein laal patton wala ped kaun sa hai?"),
    ("potted", "House Plant", "गमले का पौधा", "🪴", "Ghar ke andar hawa saaf rakhne wala paudha kaun sa hai?"),
    ("fern", "Fern Leaves", "फर्न", "🌿", "Jungle mein chhaon mein ugne wala paudha kaun sa hai?"),
    ("fallen_leaf", "Autumn Leaf", "सूखा पत्ता", "🍂", "Sardiyon mein ped se girne wale patte kaise dikhte hain?"),
    ("bamboo_shoot", "Grass Lawn", "हरी घास", "🌾", "Bageeche ke maidan mein hari chadar kaun banata hai?"),
    ("mango_tree", "Mango Tree", "आम का पेड़", "🌳", "Garmi mein meetha aam aur thandi chhaon kaun deta hai?"),
    ("neem", "Neem Tree", "नीम", "🌿", "Kadwi pattiyon aur gunon se bhara ped kaun sa hai?"),
    ("mushroom", "Forest Mushroom", "मशरूम", "🍄", "Baarish mein chhatri jaisa kya ugta hai?"),
    ("banana_plant", "Banana Plant", "केले का पौधा", "🌴", "Bade hare patton wala kele ka paudha kaun sa hai?"),
    ("bonsai", "Bonsai Tree", "बोनसाई", "🪴", "Chhote gamla mein lagaya chhota ped kya kehlata hai?"),
    ("tea_plant", "Tea Garden", "चाय बागान", "🍃", "Assam aur Darjeeling ke pahadon par kaun sa paudha ugta hai?"),
]

FLOWER_ITEMS = [
    ("lotus", "Lotus", "कमल", "🪷", "Bharat ka Rashtriya Phool kaun sa hai?"),
    ("rose", "Rose", "गुलाब", "🌹", "Khushboo aur kaanton wala laal phool kaun sa hai?"),
    ("sunflower", "Sunflower", "सूरजमुखी", "🌻", "Sooraj ki taraf dekhne wala peela phool kaun sa hai?"),
    ("hibiscus", "Hibiscus", "गुड़हल", "🌺", "Pooja mein chadhaya jaane wala chamkeela laal phool kaun sa hai?"),
    ("tulip", "Tulip", "ट्यूलिप", "🌷", "Pyali jaisa sundar phool kaun sa hai?"),
    ("cherry_blossom", "Cherry Blossom", "चेरी ब्लॉसम", "🌸", "Halke gulabi rang ka pyara phool kaun sa hai?"),
    ("daisy", "Daisy", "डेजी", "🌼", "Safed pankhudiyan aur peele beech wala phool kaun sa hai?"),
    ("bouquet", "Flower Bouquet", "गुलदस्ता", "💐", "Kai phoolon ko milakar kya banaya jata hai?"),
    ("hyacinth", "Lavender", "लैवेंडर", "🪻", "Baingani rang ka mehekta phool kaun sa hai?"),
    ("white_flower", "Jasmine", "चमेली / मोगरा", "💮", "Raat ko mehekne wala safed phool kaun sa hai?"),
    ("marigold", "Marigold", "गेंदा", "🏵️", "Diwali mein mala banane wala peela-narangi phool kaun sa hai?"),
    ("water_lily", "Water Lily", "कुमुदिनी", "🪷", "Talab ke paani par tairne wala phool kaun sa hai?"),
    ("wilted_rose", "Garden Bud", "फूल की कली", "🥀", "Khilne se pehle phool kaisa dikhta hai?"),
    ("poppy", "Red Poppy", "पॉपी फूल", "🌺", "Laal rang ka nazuk bageeche ka phool kaun sa hai?"),
    ("bluebell", "Bluebell", "नीला फूल", "🪻", "Ghanti ke aakar ka neela phool kaun sa hai?"),
    ("orchids", "Orchid", "ऑर्किड", "🌸", "Pahadon par khilne wala anokha phool kaun sa hai?"),
    ("daffodil", "Daffodil", "नरगिस", "🌼", "Vasant ritu ka chamkeela peela phool kaun sa hai?"),
    ("aster", "Pink Aster", "तारक फूल", "🌸", "Taare ke aakar ka gulabi phool kaun sa hai?"),
    ("champa", "Plumeria", "चंपा", "🌼", "Mandir ke paas mehekne wala champa phool kaun sa hai?"),
    ("dahlia", "Dahlia", "डहेलिया", "🌺", "Gol aur ghani pankhudiyon wala bada phool kaun sa hai?"),
]

VEGETABLE_ITEMS = [
    ("potato", "Potato", "आलू", "🥔", "Sabziyon ka Raja aur chips banane ke kaam kaun aata hai?"),
    ("tomato", "Tomato", "टमाटर", "🍅", "Laal aur raseela kya hota hai jisse soup aur chutney banti hai?"),
    ("carrot", "Carrot", "गाजर", "🥕", "Khargosh ka sabse pasandida laal-narangi sabzi kaun si hai?"),
    ("brinjal", "Brinjal", "बैंगन", "🍆", "Baingani rang ki taaj wali sabzi kaun si hai?"),
    ("pea", "Green Peas", "मटर", "🫛", "Hari phali ke andar chhote hare dane kya hote hain?"),
    ("broccoli", "Broccoli", "ब्रोकली", "🥦", "Chhote hare ped jaisi dikhne wali healthy sabzi kaun si hai?"),
    ("corn", "Sweet Corn", "भुट्टा / मक्का", "🌽", "Peele danon wala bhutta kya kehlata hai?"),
    ("onion", "Onion", "प्याज", "🧅", "Chheelne par aankhon mein aansu kaun laata hai?"),
    ("garlic", "Garlic", "लहसुन", "🧄", "Safed kaliyon wala gun-kari masale wala bulb kya hai?"),
    ("chilli", "Chilli", "मिर्च", "🌶️", "Sabse teekhi laal ya hari sabzi kaun si hai?"),
    ("capsicum", "Capsicum", "शिमला मिर्च", "🫑", "Bina teekhepan wali hari-peeli Shimla sabzi kaun si hai?"),
    ("cucumber", "Cucumber", "खीरा", "🥒", "Garmi mein salad mein thanda-thanda kya khate hain?"),
    ("cabbage", "Cabbage / Lettuce", "पत्तागोभी", "🥬", "Gol patton wali hari sabzi kaun si hai?"),
    ("sweet_potato", "Sweet Potato", "शकरकंद", "🍠", "Meethi shakarkandi ko English mein kya kehte hain?"),
    ("pumpkin", "Pumpkin", "कद्दू", "🎃", "Bada gol narangi kaddoo kaun sa hai?"),
    ("ginger", "Ginger", "अदरक", "🫚", "Chai aur sardi mein kaam aane wali jadh kya hai?"),
    ("radish", "Radish / Turnip", "मूली", "🥕", "Safed lambi jadh wali salad sabzi kaun si hai?"),
    ("beans", "Kidney Beans", "राजमा / सेम", "🫘", "Chawal ke saath khaya jaane wala healthy bean kya hai?"),
    ("spinach", "Spinach", "पालक", "🥬", "Iron se bharpoor hare patte wali sabzi kaun si hai?"),
    ("cauliflower", "Cauliflower", "फूलगोभी", "🥦", "Safed phool jaisi dikhne wali sabzi kaun si hai?"),
]

FRUIT_ITEMS = [
    ("apple", "Apple", "सेब", "🍎", "Laal meetha phal: An ___ a day keeps the doctor away!"),
    ("mango", "Mango", "आम", "🥭", "Phalon ka Raja (King of Fruits) kaun sa hai?"),
    ("banana", "Banana", "केला", "🍌", "Peela phal jise Bandar bade shauk se khata hai?"),
    ("grapes", "Grapes", "अंगूर", "🍇", "Guchchhe mein lagne wala meetha baingani/hara phal kaun sa hai?"),
    ("orange", "Orange", "संतरा", "🍊", "Vitamin C se bharpoor khatta-meetha narangi phal kaun sa hai?"),
    ("watermelon", "Watermelon", "तरबूज", "🍉", "Bahar se hara aur andar se laal raseela garmi ka phal kaun sa hai?"),
    ("pineapple", "Pineapple", "अनानास", "🍍", "Oopar patton ka taaj aur kaanton wala peela phal kaun sa hai?"),
    ("strawberry", "Strawberry", "स्ट्रॉबेरी", "🍓", "Chhota laal dil ke aakar ka berry phal kaun sa hai?"),
    ("cherry", "Cherries", "चेरी", "🍒", "Do laal gol phal ek saath dandi se jude kya hote hain?"),
    ("peach", "Peach", "आड़ू", "🍑", "Naram gulabi-narangi meetha phal kaun sa hai?"),
    ("pear", "Pear", "नाशपाती", "🍐", "Ghanti ke aakar ka hara raseela phal kaun sa hai?"),
    ("kiwi", "Kiwi", "कीवी", "🥝", "Bahar se bhoora aur andar se hara kale beej wala phal kaun sa hai?"),
    ("coconut", "Coconut", "नारियल", "🥥", "Andar meetha paani aur safed malai kis phal mein hoti hai?"),
    ("lemon", "Lemon", "नींबू", "🍋", "Shikanji banane wala khatta peela phal kaun sa hai?"),
    ("melon", "Muskmelon", "खरबूजा", "🍈", "Meethi khushboo wala garmi ka gol phal kaun sa hai?"),
    ("blueberry", "Blueberry", "ब्लूबेरी", "🫐", "Chhote neele rang ki healthy berry kaun si hai?"),
    ("green_apple", "Green Apple", "हरा सेब", "🍏", "Hare rang ka khatta-meetha seb kaun sa hai?"),
    ("avocado", "Avocado", "एवोकाडो", "🥑", "Andar bade beej wala creamy hara phal kaun sa hai?"),
    ("pomegranate", "Pomegranate", "अनार", "🍎", "Laal chhote moti jaise dano wala healthy phal kaun sa hai?"),
    ("olive", "Olive", "जैतून", "🫒", "Tel nikalne wala chhota hara phal kaun sa hai?"),
]

INDIA_PLACES_ITEMS = [
    ("taj_mahal", "Taj Mahal, Agra", "ताजमहल", "🕌", "Agra mein safed sangmarmar se bana Duniya ka Ajooba kaun sa hai?"),
    ("red_fort", "Red Fort, Delhi", "लाल किला", "🏰", "15 August ko Pradhanmantri tiranga kahan lehrate hain?"),
    ("india_gate", "India Gate, Delhi", "इंडिया गेट", "🏛️", "Nayi Dilli ka ooncha Amar Jawan Smarak kaun sa hai?"),
    ("qutub_minar", "Qutub Minar, Delhi", "कुतुब मीनार", "🗼", "Dilli ki sabse oonchi eet ki minar kaun si hai?"),
    ("hawa_mahal", "Hawa Mahal, Jaipur", "हवा महल", "🏯", "Pink City Jaipur ki 953 khidkiyon wali imarat kaun si hai?"),
    ("golden_temple", "Golden Temple", "स्वर्ण मंदिर", "🛕", "Amritsar mein sone se chamakta pavitra gurudwara kaun sa hai?"),
    ("gateway", "Gateway of India", "गेटवे ऑफ इंडिया", "⛩️", "Mumbai ke samundar kinare bana mashhoor dwar kaun sa hai?"),
    ("mysuru_palace", "Mysuru Palace", "मैसूर पैलेस", "🏰", "Karnataka ka roshni se jagmagata shahi mahal kaun sa hai?"),
    ("darjeeling", "Darjeeling Toy Train", "दार्जिलिंग टॉय ट्रेन", "🚂", "Pahadon par chalti chhoti chuk-chuk toy train kahan hai?"),
    ("shimla", "Shimla Hills", "शिमला", "🏔️", "Himachal ki barfeeli pahadiyon wali sundar rajdhani kaun si hai?"),
    ("gulmarg", "Gulmarg Snow", "गुलमर्ग", "❄️", "Kashmir mein barf se khelne aur gondola ki mashhoor jagah kaun si hai?"),
    ("kerala", "Kerala Backwaters", "केरल बैकवॉटर्स", "🛶", "Nariyal ke pedon ke beech houseboat kahan chalti hai?"),
    ("goa", "Goa Beaches", "गोवा बीच", "🏖️", "Sundar samundar kinara aur dolphins dekhne kahan jate hain?"),
    ("konark", "Konark Sun Temple", "कोणार्क सूर्य मंदिर", "☸️", "Odisha mein patthar ke rath aur pahiye wala mandir kaun sa hai?"),
    ("charminar", "Charminar", "चारमीनार", "🕌", "Hyderabad ke beech char minaron wali mashhoor imarat kaun si hai?"),
    ("victoria", "Victoria Memorial", "विक्टोरिया मेमोरियल", "🏛️", "Kolkata ki safed marble wali shahi imarat kaun si hai?"),
    ("meenakshi", "Meenakshi Temple", "मीनाक्षी मंदिर", "🛕", "Madurai ka rang-birange gopuram wala mandir kaun sa hai?"),
    ("hampi", "Hampi Chariot", "हम्पी रथ", "🪨", "Karnataka ke patthar rath wale prachin shahar ka naam kya hai?"),
    ("dal_lake", "Dal Lake Srinagar", "डल झील", "⛵", "Srinagar mein shikara boat wali sundar jheel kaun si hai?"),
    ("kaziranga", "Kaziranga Park", "काजीरंगा पार्क", "🦏", "Assam mein ek-seengh wale gainde kahan milte hain?"),
]

VEHICLE_ITEMS = [
    ("car", "Car", "कार", "🚗", "Chaar pahiyon par sadak par chalne wali family gadi kaun si hai?"),
    ("bus", "School Bus", "स्कूल बस", "🚌", "Bachon ko ghar se school kaun le jati hai?"),
    ("train", "Train", "रेलगाड़ी", "🚆", "Lohe ki patriyon par chuk-chuk karke kaun daudti hai?"),
    ("airplane", "Airplane", "हवाई जहाज", "✈️", "Aasman mein badalon ke upar kaun udta hai?"),
    ("bicycle", "Bicycle", "साइकिल", "🚲", "Do pahiyon aur pedal se chalne wali sawari kaun si hai?"),
    ("scooter", "Scooter", "स्कूटर", "🛵", "Do pahiyon par chabi se chalne wala scooter pehchano!"),
    ("helicopter", "Helicopter", "हेलीकॉप्टर", "🚁", "Chhat par gol pankha ghumakar udne wala yantra kaun sa hai?"),
    ("ship", "Ship", "समुद्री जहाज", "🚢", "Bade samundar par tairne wala bada jahaz kaun sa hai?"),
    ("rocket", "Space Rocket", "रॉकेट", "🚀", "Chaand aur taaron tak aasman mein kaun udkar jata hai?"),
    ("fire_truck", "Fire Engine", "दमकल गाड़ी", "🚒", "Aag bujhane ke liye lal gadi siren bajakar kaun aati hai?"),
    ("ambulance", "Ambulance", "एम्बुलेंस", "🚑", "Bimar logon ko jaldi hospital kaun pahunchati hai?"),
    ("police_car", "Police Car", "पुलिस कार", "🚓", "Sabki suraksha aur chor pakadne wali gadi kaun si hai?"),
    ("tractor", "Tractor", "ट्रैक्टर", "🚜", "Khet mein kisan bhai ki madad kaun karta hai?"),
    ("auto", "Auto Rickshaw", "ऑटो रिक्शा", "🛺", "Teen pahiyon par peela-hara auto pehchano!"),
    ("boat", "Sailboat", "नाव", "⛵", "Nadi aur jheel mein tairne wali hawa se chalne wali nao kaun si hai?"),
    ("submarine", "Submarine", "पनडुब्बी", "🚤", "Samundar ke paani ke andar chalne wali gadi kaun si hai?"),
    ("truck", "Delivery Truck", "ट्रक", "🚚", "Bada saman ek shahar se doosre shahar kaun le jata hai?"),
    ("metro", "Metro Train", "मेट्रो ट्रेन", "🚇", "Shahar ke upar aur zameen ke neeche chalne wali fast train kaun si hai?"),
    ("taxi", "Yellow Taxi", "टैक्सी", "🚕", "Peeli gadi jo kiraye par yatriyon ko chhodti hai?"),
    ("tram", "Tram / Toy Train", "ट्राम", "🚋", "Pahadon aur shahar mein patri par chalne wali sundar gadi kaun si hai?"),
]

MAMMAL_ITEMS = [
    ("dog", "Dog", "कुत्ता", "🐶", "Bhonk-bhonk karne wala wafadaar paaltu dost kaun hai?"),
    ("cat", "Cat", "बिल्ली", "🐱", "Meow-meow bolne aur doodh peene wali dost kaun hai?"),
    ("cow", "Cow", "गाय", "🐮", "Humein meetha aur sehatmand doodh kaun deti hai?"),
    ("goat", "Goat", "बकरी", "🐐", "Main-main bolkar hari pattiyan khane wali dost kaun hai?"),
    ("horse", "Horse", "घोड़ा", "🐴", "Tik-tik daudne aur sawari karane wala janwar kaun hai?"),
    ("sheep", "Sheep", "भेड़", "🐑", "Jisse sardi ke liye oon (wool) milta hai, woh kaun hai?"),
    ("donkey", "Donkey / Pony", "टट्टू", "🫏", "Mehenati aur bhoja dhone wala dost kaun hai?"),
    ("buffalo", "Water Buffalo", "भैंस", "🐃", "Kaale rang ki doodh dene wali paaltu dost kaun hai?"),
    ("whale", "Blue Whale", "ब्लू व्हेल", "🐳", "Duniya ka sabse bada mammal jo samundar mein rehta hai?"),
    ("dolphin", "Dolphin", "डॉल्फिन", "🐬", "Samundar mein koodne wala sabse buddhimaan mammal kaun hai?"),
    ("bat", "Fruit Bat", "चमगादड़", "🦇", "Ekmatra mammal jo pakshiyon ki tarah ud sakta hai?"),
    ("seal", "Sea Seal", "सील", "🦭", "Samundar aur barf par rehne wala playful mammal kaun hai?"),
    ("otter", "River Otter", "ऊदबिलाव", "🦦", "Nadi mein haath pakad kar tairne wala pyara mammal kaun hai?"),
    ("hedgehog", "Hedgehog", "साही", "🦔", "Peeth par chhote kaanton wala nanha mammal kaun hai?"),
    ("pig", "Piglet", "सुअर", "🐷", "Oink-oink karne wala gulabi farm dost kaun hai?"),
    ("chimpanzee", "Chimpanzee", "चिंपैंजी", "🐒", "Insanon ka sabse samajhdar dost mammal kaun hai?"),
    ("llama", "Llama", "लामा", "🦙", "Oonche pahadon par chalne wala mulayam dost kaun hai?"),
    ("polar_bear", "Polar Bear", "ध्रुवीय भालू", "🐻‍❄️", "Barfeeli jagah par rehne wala safed bhalu kaun hai?"),
    ("mouse", "Mouse", "चूहा", "🐭", "Chhota sa cheese pasand karne wala aur Sher ko bachane wala dost kaun hai?"),
    ("kangaroo_m", "Wallaby", "वालाबी", "🦘", "Chhalang lagakar pouch mein bachche rakhne wala mammal kaun hai?"),
]

WATER_ANIMAL_ITEMS = [
    ("fish", "Tropical Fish", "मछली", "🐠", "Jal ki Rani kaun hai jiska jeevan paani hai?"),
    ("dolphin_w", "Dolphin", "डॉल्फिन", "🐬", "Samundar mein khelne wali pyaari machhli jaisi dost kaun hai?"),
    ("whale_w", "Whale", "व्हेल", "🐋", "Sar par fuhara chhodne wali vishal whale kaun hai?"),
    ("shark", "Shark", "शार्क", "🦈", "Tez tairne aur oopar bade fin wali samundari machhli kaun hai?"),
    ("octopus", "Octopus", "ऑक्टोपस", "🐙", "8 lambi bhujaon (8 arms) wala samundari jeev kaun hai?"),
    ("jellyfish", "Jellyfish", "जेलीफिश", "🪼", "Chhatri ki tarah chamakne wala samundari jeev kaun hai?"),
    ("turtle", "Sea Turtle", "समुद्री कछुआ", "🐢", "Peeth par mazboot shell lekar tairne wala jeev kaun hai?"),
    ("crab", "Crab", "केकड़ा", "🦀", "Sideways chalne aur do chhote panje rakhne wala jeev kaun hai?"),
    ("lobster", "Lobster", "झींगा", "🦞", "Laal rang ka samundar tal par chalne wala jeev kaun hai?"),
    ("shrimp", "Prawn", "झींगा मछली", "🦐", "Chhota sa mudne wala samundari jeev pehchano!"),
    ("squid", "Squid", "स्क्विड", "🦑", "Gehre samundar mein tezi se chalne wala jeev kaun hai?"),
    ("blowfish", "Pufferfish", "पफरफिश", "🐡", "Gol gubbare ki tarah phool jaane wali machhli kaun si hai?"),
    ("seal_w", "Seal", "सील", "🦭", "Samundar ki lehren pasand karne wala jeev kaun hai?"),
    ("crocodile_w", "Alligator", "घड़ियाल", "🐊", "Nadi kinare chhup kar tairne wala jeev kaun hai?"),
    ("frog", "Pond Frog", "मेंढक", "🐸", "Tarr-tarr bolkar paani aur zameen dono par kaun rehta hai?"),
    ("coral", "Sea Coral", "समुद्री मूंगा", "🪸", "Samundar ke neeche machhliyon ka rangin ghar kya hota hai?"),
    ("shell", "Seashell", "सीप / शंख", "🐚", "Samundar kinare milne wala sundar shankh kya hai?"),
    ("penguin_w", "Swimming Penguin", "पेंगुइन", "🐧", "Thande paani mein tezi se gote kaun lagata hai?"),
    ("duck_w", "Pond Duck", "बत्तख", "🦆", "Talab ke upar shanti se tairne wali dost kaun hai?"),
    ("oyster", "Pearl Oyster", "मोती सीप", "🦪", "Samundar ke andar moti banane wala jeev kaun sa hai?"),
]

ALPHABETS = [
    ("A", "Apple", "सेब", "🍎"), ("B", "Ball", "गेंद", "⚽"), ("C", "Cat", "बिल्ली", "🐱"),
    ("D", "Dog", "कुत्ता", "🐶"), ("E", "Elephant", "हाथी", "🐘"), ("F", "Fish", "मछली", "🐠"),
    ("G", "Grapes", "अंगूर", "🍇"), ("H", "Horse", "घोड़ा", "🐴"), ("I", "Ice Cream", "आइसक्रीम", "🍦"),
    ("J", "Joker", "जोकर", "🤡"), ("K", "Kite", "पतंग", "🪁"), ("L", "Lion", "शेर", "🦁"),
    ("M", "Mango", "आम", "🥭"), ("N", "Nest", "घोंसला", "🪺"), ("O", "Orange", "संतरा", "🍊"),
    ("P", "Peacock", "मोर", "🦚"), ("Q", "Queen", "रानी", "👸"), ("R", "Rabbit", "खरगोश", "🐰"),
    ("S", "Sun", "सूरज", "☀️"), ("T", "Tiger", "बाघ", "🐯"), ("U", "Umbrella", "छाता", "☂️"),
    ("V", "Van", "वैन", "🚐"), ("W", "Watch", "घड़ी", "⌚"), ("X", "Xylophone", "जाइलोफोन", "🎹"),
    ("Y", "Yak", "याक", "🐃"), ("Z", "Zebra", "जेब्रा", "🦓"),
]

VARNAMALA = [
    ("अ", "अनार", "Pomegranate", "🍎"), ("आ", "आम", "Mango", "🥭"), ("इ", "इमली", "Tamarind", "🌿"),
    ("ई", "ईख", "Sugarcane", "🎋"), ("उ", "उल्लू", "Owl", "🦉"), ("ऊ", "ऊन", "Wool", "🧶"),
    ("ऋ", "ऋषि", "Sage", "🧘"), ("ए", "एड़ी", "Heel", "🦶"), ("ऐ", "ऐनक", "Spectacles", "👓"),
    ("ओ", "ओखली", "Mortar", "🥣"), ("औ", "औरत", "Woman", "👩"), ("अं", "अंगूर", "Grapes", "🍇"),
    ("अः", "अः खाली", "Swar End", "✨"),
    ("क", "कमल", "Lotus", "🪷"), ("ख", "खरगोश", "Rabbit", "🐰"), ("ग", "गमला", "Flower Pot", "🪴"),
    ("घ", "घर", "House", "🏠"), ("च", "चम्मच", "Spoon", "🥄"), ("छ", "छाता", "Umbrella", "☂️"),
    ("ज", "जहाज", "Ship", "🚢"), ("झ", "झंडा", "Flag", "🇮🇳"), ("ट", "टमाटर", "Tomato", "🍅"),
    ("ठ", "ठेला", "Cart", "🛒"), ("ड", "डमरू", "Drum", "🥁"), ("ढ", "ढक्कन", "Lid", "🍲"),
    ("त", "तरबूज", "Watermelon", "🍉"), ("थ", "थर्मस", "Flask", "🍼"), ("द", "दवात", "Inkpot", "🖋️"),
    ("ध", "धनुष", "Bow", "🏹"), ("न", "नल", "Tap", "🚰"), ("प", "पतंग", "Kite", "🪁"),
    ("फ", "फल", "Fruits", "🍓"), ("ब", "बत्तख", "Duck", "🦆"), ("भ", "भालू", "Bear", "🐻"),
    ("म", "मछली", "Fish", "🐠"), ("य", "यज्ञ", "Yagya", "🔥"), ("र", "रथ", "Chariot", "🛞"),
    ("ल", "लट्टू", "Top", "🪀"), ("व", "वन", "Forest", "🌳"), ("श", "शेर", "Lion", "🦁"),
    ("स", "सूरज", "Sun", "☀️"), ("ह", "हाथी", "Elephant", "🐘"),
    ("क्ष", "क्षत्रिय", "Warrior", "🛡️"), ("त्र", "त्रिशूल", "Trishul", "🔱"), ("ज्ञ", "ज्ञानी", "Wise", "📚"),
]

COUNTING = [
    (1, "One", "एक", "☀️"), (2, "Two", "दो", "🍒"), (3, "Three", "तीन", "⭐"),
    (4, "Four", "चार", "🍀"), (5, "Five", "पाँच", "🖐️"), (6, "Six", "छह", "🌸"),
    (7, "Seven", "सात", "🌈"), (8, "Eight", "आठ", "🐙"), (9, "Nine", "नौ", "🎈"),
    (10, "Ten", "दस", "🔟"), (11, "Eleven", "ग्यारह", "🍎"), (12, "Twelve", "बारह", "🕧"),
    (13, "Thirteen", "तेरह", "🦋"), (14, "Fourteen", "चौदह", "🍓"), (15, "Fifteen", "पंद्रह", "🌟"),
    (16, "Sixteen", "सोलह", "🌻"), (17, "Seventeen", "सत्रह", "🐥"), (18, "Eighteen", "अठारह", "🚗"),
    (19, "Nineteen", "उन्नीस", "🎈"), (20, "Twenty", "बीस", "🏆"),
]

STORY_BGS = [
    ("story_bg_1", "Jungle Morning", "सुबह का जंगल", "🌴"),
    ("story_bg_2", "River Bank", "नदी किनारा", "🏞️"),
    ("story_bg_3", "Wise Parrot Tree", "तोते का पेड़", "🦜"),
    ("story_bg_4", "Lion Cave", "शेर की गुफा", "🦁"),
    ("story_bg_5", "Mouse Adventure", "चूहे की दौड़", "🐭"),
    ("story_bg_6", "Clever Crow Well", "मटका और कंकड़", "🐦"),
    ("story_bg_7", "Village Fair", "गाँव का मेला", "🎪"),
    ("story_bg_8", "Rainbow Sky", "इंद्रधनुष आकाश", "🌈"),
    ("story_bg_9", "Moonlit Forest", "चाँदनी रात", "🌙"),
    ("story_bg_10", "Moral Celebration", "कहानी की सीख", "🏆"),
]


def http_post(path: str, payload: dict) -> dict:
    req = urllib.request.Request(
        f"{API_BASE}{path}",
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=10) as r:
        return json.loads(r.read().decode("utf-8"))


def http_get(path: str) -> dict:
    with urllib.request.urlopen(f"{API_BASE}{path}", timeout=15) as r:
        return json.loads(r.read().decode("utf-8"))


def main():
    print("🎨 Generating uniform Kids Picture-Book Painting illustrations in parallel...")
    jobs = []

    category_sets = [
        ("Animals", "animals", "zoo", ANIMAL_ITEMS),
        ("Birds", "birds", "park", BIRD_ITEMS),
        ("Plants", "plants", "jungle", PLANT_ITEMS),
        ("Flowers", "flowers", "park", FLOWER_ITEMS),
        ("Vegetables", "vegetables", "school", VEGETABLE_ITEMS),
        ("Fruits", "fruits", "school", FRUIT_ITEMS),
        ("India Places", "india_places", "india", INDIA_PLACES_ITEMS),
        ("Vehicles", "vehicles", "city", VEHICLE_ITEMS),
        ("Mammals", "mammals", "zoo", MAMMAL_ITEMS),
        ("Water Animals", "water_animals", "water_park", WATER_ANIMAL_ITEMS),
    ]

    # Pre-warm emoji & render PNG cards cleanly
    render_tasks = []
    slug_map: Dict[str, str] = {}

    for cat_name, tag, world_tag, items in category_sets:
        for slug, en, hi, em, prompt in items:
            full_slug = f"{tag}_{slug}"
            render_tasks.append((full_slug, cat_name, en, hi, em, ""))
            slug_map[full_slug] = f"/api/kids/art/{full_slug}.png"

    for letter, word, hi, em in ALPHABETS:
        full_slug = f"alpha_{letter.lower()}"
        render_tasks.append((full_slug, "Alphabet", f"{letter} for {word}", hi, em, letter))

    for i, (ch, word, en, em) in enumerate(VARNAMALA, start=1):
        full_slug = f"varna_{i:02d}"
        render_tasks.append((full_slug, "Hindi", f"{ch} से {word}", en, em, ch))

    for num, en, hi, em in COUNTING:
        full_slug = f"count_{num:02d}"
        render_tasks.append((full_slug, "Math", f"{num} — {en}", hi, em, str(num)))

    for full_slug, title, hi, em in STORY_BGS:
        render_tasks.append((full_slug, "Stories", title, hi, em, ""))

    print(f"🖼️ Rendering {len(render_tasks)} uniform Kids-Painting PNG cards...")
    with concurrent.futures.ThreadPoolExecutor(max_workers=12) as ex:
        list(ex.map(lambda args: render_painting_card(*args), render_tasks))
    print(f"✅ All {len(render_tasks)} uniform PNG cards saved to {ART_DIR}")

    # Build Quiz resources (20 items x 10 categories = 200 illustrated quizzes!)
    # Each quiz has 4 distinct option images from sibling items in that same category!
    print("📤 Upserting all category banks into PostgreSQL via Admin API...")
    upserted = 0
    for cat_name, tag, world_tag, items in category_sets:
        for idx, (slug, en, hi, em, prompt) in enumerate(items):
            full_slug = f"{tag}_{slug}"
            img_url = f"/api/kids/art/{full_slug}.png"
            distractors = [it for j, it in enumerate(items) if j != idx]
            random.seed(hash(full_slug) & 0xFFFFFFFF)
            picked = random.sample(distractors, 3)
            correct_pos = idx % 4
            opts_pack = list(picked)
            opts_pack.insert(correct_pos, (slug, en, hi, em, prompt))
            options_list = [f"{p[1]} ({p[2]})" for p in opts_pack]
            option_images = [f"/api/kids/art/{tag}_{p[0]}.png" for p in opts_pack]
            accepted = list({en.lower(), hi.lower(), en.split()[0].lower()})

            res = {
                "Id": f"q_unif_{full_slug}",
                "ResourceType": "question",
                "Category": cat_name,
                "ClassLevel": "Class 1",
                "AgeGroupId": "age_3_5" if idx < 7 else ("age_5_8" if idx < 15 else "age_8_12"),
                "AgeMin": 3,
                "AgeMax": 12,
                "Language": "hinglish",
                "Difficulty": "Easy" if idx < 8 else ("Medium" if idx < 15 else "Hard"),
                "Tags": f"{tag},visual,uniform_art,{world_tag}",
                "AiPersonaHint": "Smart Quiz Master",
                "Title": f"{en} ({hi})",
                "PromptText": prompt,
                "OptionsJson": json.dumps(options_list, ensure_ascii=False),
                "OptionImagesJson": json.dumps(option_images, ensure_ascii=False),
                "AcceptedAnswersJson": json.dumps(accepted, ensure_ascii=False),
                "CorrectIndex": correct_pos,
                "HintText": f"Chitra mein {en} ({hi}) dhundo!",
                "Explanation": f"Bilkul sahi! {en} ({hi}) {cat_name} ka ek pyara hissa hai!",
                "ImageUrl": img_url,
                "Emoji": em,
                "RewardStars": 3,
                "WorldTag": world_tag,
                "SortOrder": 100 + idx,
                "IsActive": True,
            }
            http_post("/api/admin/kids/resources", res)
            upserted += 1

    # Alphabets (A-Z)
    for idx, (letter, word, hi, em) in enumerate(ALPHABETS, start=1):
        img_url = f"/api/kids/art/alpha_{letter.lower()}.png"
        http_post("/api/admin/kids/resources", {
            "Id": f"alpha_{letter.lower()}",
            "ResourceType": "alphabet",
            "Category": "Alphabet",
            "ClassLevel": "Nursery",
            "AgeGroupId": "age_3_5",
            "AgeMin": 3,
            "AgeMax": 8,
            "Language": "hinglish",
            "Difficulty": "Easy",
            "Tags": "phonics,alphabet,uniform_art,series_first,random_after",
            "AiPersonaHint": "Playful Phonics Teacher",
            "Title": f"{letter} for {word}",
            "PromptText": f"{letter} se kya hota hai? {letter} for {word} ({hi})!",
            "OptionsJson": json.dumps([f"{word} ({hi})"], ensure_ascii=False),
            "AcceptedAnswersJson": json.dumps([letter.lower(), word.lower(), hi.lower()], ensure_ascii=False),
            "CorrectIndex": 0,
            "HintText": f"{letter} says {word}!",
            "Explanation": f"{letter} for {word} ({hi})!",
            "ImageUrl": img_url,
            "Emoji": em,
            "RewardStars": 2,
            "WorldTag": "school",
            "SortOrder": idx,
            "IsActive": True,
        })
        upserted += 1

    # Complete Hindi Varnamala (46)
    for idx, (ch, word, en, em) in enumerate(VARNAMALA, start=1):
        img_url = f"/api/kids/art/varna_{idx:02d}.png"
        http_post("/api/admin/kids/resources", {
            "Id": f"varn_{idx:02d}",
            "ResourceType": "varnamala",
            "Category": "Hindi",
            "ClassLevel": "LKG",
            "AgeGroupId": "age_3_5",
            "AgeMin": 3,
            "AgeMax": 9,
            "Language": "hindi",
            "Difficulty": "Easy",
            "Tags": "hindi,varnamala,uniform_art,series_first,random_after",
            "AiPersonaHint": "Warm Hindi Didi Teacher",
            "Title": f"{ch} से {word}",
            "PromptText": f"हिंदी अक्षर '{ch}' से क्या होता है? {ch} से {word} ({en})!",
            "OptionsJson": json.dumps([f"{word} ({en})"], ensure_ascii=False),
            "AcceptedAnswersJson": json.dumps([ch, word.lower(), en.lower()], ensure_ascii=False),
            "CorrectIndex": 0,
            "HintText": f"{ch} से {word}!",
            "Explanation": f"बहुत बढ़िया! {ch} से {word} होता है!",
            "ImageUrl": img_url,
            "Emoji": em,
            "RewardStars": 2,
            "WorldTag": "school",
            "SortOrder": idx,
            "IsActive": True,
        })
        upserted += 1

    # Counting (1-20)
    for num, en, hi, em in COUNTING:
        img_url = f"/api/kids/art/count_{num:02d}.png"
        http_post("/api/admin/kids/resources", {
            "Id": f"cnt_{num:02d}",
            "ResourceType": "counting",
            "Category": "Math",
            "ClassLevel": "Nursery",
            "AgeGroupId": "age_3_5",
            "AgeMin": 3,
            "AgeMax": 8,
            "Language": "hinglish",
            "Difficulty": "Easy" if num <= 10 else "Medium",
            "Tags": "math,counting,uniform_art,series_first,random_after",
            "AiPersonaHint": "Energetic Number Coach",
            "Title": f"Number {num} ({en})",
            "PromptText": f"Ginti {num}: {en} ({hi})! {' '.join([em]*min(num, 6))}",
            "OptionsJson": json.dumps([f"{num} ({hi})"], ensure_ascii=False),
            "AcceptedAnswersJson": json.dumps([str(num), en.lower(), hi.lower()], ensure_ascii=False),
            "CorrectIndex": 0,
            "HintText": f"Count carefully up to {num}!",
            "Explanation": f"{num} matlab {en} ({hi})!",
            "ImageUrl": img_url,
            "Emoji": em,
            "RewardStars": 2,
            "WorldTag": "school",
            "SortOrder": num,
            "IsActive": True,
        })
        upserted += 1

    # Standardize all Stories to uniform 10-screen storybook painted backgrounds!
    sync = http_get("/api/kids/content/sync")
    stories = sync.get("stories") or []
    for st in stories:
        raw_sc = st.get("screens_json") or "[]"
        try:
            screens = json.loads(raw_sc) if isinstance(raw_sc, str) else list(raw_sc)
        except Exception:
            screens = []
        if screens:
            for s_idx, sc in enumerate(screens):
                bg_idx = (s_idx % 10) + 1
                sc["image_url"] = f"/api/kids/art/story_bg_{bg_idx}.png"
            st_upd = {
                "Id": st["id"],
                "ResourceType": "story",
                "Category": st.get("category") or "Stories",
                "ClassLevel": st.get("class_level") or "LKG",
                "AgeGroupId": st.get("age_group_id") or "age_3_5",
                "AgeMin": st.get("age_min") or 3,
                "AgeMax": st.get("age_max") or 12,
                "Language": st.get("language") or "hinglish",
                "Difficulty": st.get("difficulty") or "Easy",
                "Tags": st.get("tags") or "story,moral,uniform_art",
                "AiPersonaHint": st.get("ai_persona_hint") or "Expressive Moral Storyteller",
                "Title": st["title"],
                "PromptText": st.get("prompt_text") or "",
                "StoryContent": st.get("story_content") or "",
                "MoralText": st.get("moral_text") or "",
                "ScreensJson": json.dumps(screens, ensure_ascii=False),
                "ImageUrl": "/api/kids/art/story_bg_1.png",
                "Emoji": st.get("emoji") or "📖",
                "RewardStars": st.get("reward_stars") or 4,
                "WorldTag": st.get("world_tag") or "park",
                "SortOrder": st.get("sort_order") or 10,
                "IsActive": True,
            }
            http_post("/api/admin/kids/resources", st_upd)
            upserted += 1

    print(f"🚀 Completed! Upserted {upserted} uniform-illustrated Admin resources & stories.")


if __name__ == "__main__":
    main()
