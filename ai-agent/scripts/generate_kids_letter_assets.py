"""
generate_kids_letter_assets.py - Generates uniform 512x512 (1:1) pastel PNG cards
for English Alphabets (A-Z), Hindi Varnamala, and Counting (1-100).
"""

import json
import string
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
ASSETS_DIR = ROOT / "flutter_puruva_kids" / "assets" / "images"

PASTEL_PALETTE = [
    (255, 240, 245),  # Lavender Blush
    (240, 248, 255),  # Alice Blue
    (240, 255, 244),  # Mint Cream
    (255, 250, 230),  # Soft Cream
    (245, 240, 255),  # Soft Violet
    (255, 245, 235),  # Soft Peach
]

TEXT_PALETTE = [
    (219, 39, 119),
    (37, 99, 235),
    (5, 150, 105),
    (217, 119, 6),
    (124, 58, 237),
    (234, 88, 12),
]


def _load_font(size: int, devanagari: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = (
        ["C:/Windows/Fonts/NirmalaB.ttf", "C:/Windows/Fonts/Nirmala.ttf", "C:/Windows/Fonts/mangal.ttf"]
        if devanagari
        else ["C:/Windows/Fonts/arialbd.ttf", "C:/Windows/Fonts/seguisb.ttf", "C:/Windows/Fonts/NirmalaB.ttf"]
    )
    for path in candidates:
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def render_card(text: str, out_path: Path, idx: int, devanagari: bool = False) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    bg = PASTEL_PALETTE[idx % len(PASTEL_PALETTE)]
    fg = TEXT_PALETTE[idx % len(TEXT_PALETTE)]

    img = Image.new("RGBA", (512, 512), (255, 255, 255, 0))
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([(16, 16), (496, 496)], radius=48, fill=bg, outline=fg, width=6)

    font_size = 220 if len(text) <= 2 else 155
    font = _load_font(font_size, devanagari=devanagari)
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    x = (512 - tw) // 2 - bbox[0]
    y = (512 - th) // 2 - bbox[1]
    draw.text((x, y), text, fill=fg, font=font)
    img.save(out_path, "PNG")


def generate_alphabets() -> int:
    out_dir = ASSETS_DIR / "alphabets"
    for idx, letter in enumerate(string.ascii_uppercase):
        render_card(letter, out_dir / f"{letter.lower()}.png", idx)
    return 26


def generate_varnamala() -> int:
    json_path = ROOT / "ai-agent" / "data" / "kids" / "hindi_varnamala_full.json"
    out_dir = ASSETS_DIR / "varnamala"
    letters = list(json.loads(json_path.read_text(encoding="utf-8")).keys())
    for idx, letter in enumerate(letters):
        render_card(letter, out_dir / f"{idx:02d}.png", idx, devanagari=True)
    return len(letters)


def generate_numbers() -> int:
    out_dir = ASSETS_DIR / "numbers"
    for n in range(1, 101):
        render_card(str(n), out_dir / f"{n}.png", n - 1)
    return 100


def generate_word_cards() -> int:
    out_dir = ASSETS_DIR / "words"
    samples = [
        ("a_apple", "A\nApple", False),
        ("b_ball", "B\nBall", False),
        ("c_cat", "C\nCat", False),
        ("d_dog", "D\nDog", False),
        ("k_kabootar", "क\nकबूतर", True),
        ("a_anaar", "अ\nअनार", True),
        ("one_1", "1\nOne", False),
        ("two_2", "2\nTwo", False),
        ("three_3", "3\nThree", False),
        ("four_4", "4\nFour", False),
    ]
    for idx, (slug, label, is_dev) in enumerate(samples):
        render_card(label, out_dir / f"{slug}.png", idx, devanagari=is_dev)
    return len(samples)


def verify_all_assets() -> int:
    checked = 0
    for png in ASSETS_DIR.rglob("*.png"):
        with Image.open(png) as im:
            assert im.size == (512, 512), f"Invalid size {im.size} for {png}"
            checked += 1
    return checked


if __name__ == "__main__":
    a = generate_alphabets()
    v = generate_varnamala()
    n = generate_numbers()
    w = generate_word_cards()
    total = verify_all_assets()
    print(f"Generated {a} alphabets, {v} varnamala, {n} numbers, {w} word cards. Verified {total} PNGs @ 512x512.")
