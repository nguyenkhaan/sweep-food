"""Fetch Microsoft Fluent UI Emoji 3D icons (MIT) and convert to 128x128 WebP."""

from __future__ import annotations

import io
import os
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ICONS_DIR = ROOT / "assets" / "icons" / "food_3d"
BANNERS_DIR = ROOT / "assets" / "images" / "meal_slots"

# (output_filename, fluent_folder_name, file_slug)
ICON_SPECS: list[tuple[str, str, str]] = [
    # Diets
    ("diet_balanced.webp", "Fork and knife with plate", "fork_and_knife_with_plate"),
    ("diet_vegetarian.webp", "Leafy green", "leafy_green"),
    ("diet_high_protein.webp", "Cut of meat", "cut_of_meat"),
    ("diet_low_cal.webp", "Green salad", "green_salad"),
    ("diet_more_veg.webp", "Broccoli", "broccoli"),
    # Health conditions
    ("health_diabetes.webp", "Drop of blood", "drop_of_blood"),
    ("health_hypertension.webp", "Anatomical heart", "anatomical_heart"),
    ("health_gout.webp", "Bone", "bone"),
    ("health_gastritis.webp", "Teacup without handle", "teacup_without_handle"),
    ("health_lowcarb.webp", "Avocado", "avocado"),
    # 8 Allergies
    ("allergy_shellfish.webp", "Shrimp", "shrimp"),
    ("allergy_fish.webp", "Fish", "fish"),
    ("allergy_peanut.webp", "Peanuts", "peanuts"),
    ("allergy_egg.webp", "Egg", "egg"),
    ("allergy_dairy.webp", "Glass of milk", "glass_of_milk"),
    ("allergy_soy.webp", "Beans", "beans"),
    ("allergy_gluten.webp", "Sheaf of rice", "sheaf_of_rice"),
    ("allergy_sesame.webp", "Flatbread", "flatbread"),
    # 8 Cooking styles
    ("style_home_rice.webp", "Steaming bowl", "steaming_bowl"),
    ("style_quick.webp", "High voltage", "high_voltage"),
    ("style_batch.webp", "Bento box", "bento_box"),
    ("style_spicy.webp", "Hot pepper", "hot_pepper"),
    ("style_veggie.webp", "Broccoli", "broccoli"),
    ("style_eat_clean.webp", "Avocado", "avocado"),
    ("style_soup.webp", "Bowl with spoon", "bowl_with_spoon"),
    ("style_budget.webp", "Coin", "coin"),
    # Quick ingredients (Loved / Avoided)
    ("ing_onion.webp", "Onion", "onion"),
    ("ing_herb.webp", "Herb", "herb"),
    ("ing_mushroom.webp", "Mushroom", "mushroom"),
    ("ing_tofu.webp", "Custard", "custard"),
    ("ing_chili.webp", "Hot pepper", "hot_pepper"),
    ("ing_bitter_melon.webp", "Cucumber", "cucumber"),
    ("ing_beef.webp", "Cut of meat", "cut_of_meat"),
    ("ing_chicken.webp", "Poultry leg", "poultry_leg"),
    ("ing_pork.webp", "Bacon", "bacon"),
    ("ing_shrimp.webp", "Shrimp", "shrimp"),
    ("ing_egg.webp", "Egg", "egg"),
    ("ing_sweet_potato.webp", "Roasted sweet potato", "roasted_sweet_potato"),
]

MIT_LICENSE = """MIT License

Copyright (c) Microsoft Corporation.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
"""


def download_icon(folder: str, slug: str) -> bytes:
    encoded_folder = urllib.parse.quote(folder)
    url = (
        f"https://raw.githubusercontent.com/microsoft/fluentui-emoji/main/"
        f"assets/{encoded_folder}/3D/{slug}_3d.png"
    )
    req = urllib.request.Request(url, headers={"User-Agent": "SweepFood-AssetFetcher/1.0"})
    with urllib.request.urlopen(req, timeout=20) as resp:
        return resp.read()


def generate_meal_banners() -> None:
    BANNERS_DIR.mkdir(parents=True, exist_ok=True)
    specs = [
        ("meal_breakfast.webp", (245, 224, 198), (222, 184, 142), "style_soup.webp", "allergy_egg.webp"),
        ("meal_lunch.webp", (214, 236, 222), (168, 212, 186), "style_home_rice.webp", "diet_more_veg.webp"),
        ("meal_dinner.webp", (244, 218, 206), (219, 174, 152), "style_batch.webp", "diet_high_protein.webp"),
    ]
    w, h = 720, 225
    for out_name, c1, c2, icon1_name, icon2_name in specs:
        img = Image.new("RGBA", (w, h))
        draw = ImageDraw.Draw(img)
        for x in range(w):
            t = x / (w - 1)
            r = int(c1[0] * (1 - t) + c2[0] * t)
            g = int(c1[1] * (1 - t) + c2[1] * t)
            b = int(c1[2] * (1 - t) + c2[2] * t)
            draw.line([(x, 0), (x, h)], fill=(r, g, b, 255))

        # Subtle soft decorative circles
        overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        odraw = ImageDraw.Draw(overlay)
        odraw.ellipse([w - 260, -60, w + 40, h + 60], fill=(255, 255, 255, 45))
        odraw.ellipse([w - 380, 30, w - 160, h + 120], fill=(255, 255, 255, 28))
        overlay = overlay.filter(ImageFilter.GaussianBlur(12))
        img = Image.alpha_composite(img, overlay)

        for idx, (iname, pos_x, pos_y, sz) in enumerate([
            (icon1_name, w - 210, 28, 156),
            (icon2_name, w - 335, 62, 112),
        ]):
            ipath = ICONS_DIR / iname
            if ipath.exists():
                icon = Image.open(ipath).convert("RGBA").resize((sz, sz), Image.Resampling.LANCZOS)
                img.alpha_composite(icon, (pos_x, pos_y))

        img.convert("RGB").save(BANNERS_DIR / out_name, "WEBP", quality=88)


def main() -> None:
    ICONS_DIR.mkdir(parents=True, exist_ok=True)
    (ICONS_DIR / "LICENSE_FLUENT_EMOJI.txt").write_text(MIT_LICENSE, encoding="utf-8")

    cache: dict[tuple[str, str], Image.Image] = {}
    failed: list[str] = []

    for out_name, folder, slug in ICON_SPECS:
        out_path = ICONS_DIR / out_name
        key = (folder, slug)
        try:
            if key not in cache:
                raw = download_icon(folder, slug)
                im = Image.open(io.BytesIO(raw)).convert("RGBA")
                im = im.resize((128, 128), Image.Resampling.LANCZOS)
                cache[key] = im
            cache[key].save(out_path, "WEBP", quality=88)
            print(f"OK  {out_name}")
        except (urllib.error.URLError, OSError) as exc:
            failed.append(f"{out_name} ({folder}/{slug}): {exc}")
            print(f"ERR {out_name}: {exc}")

    generate_meal_banners()
    print("Generated 3 meal_slots banners.")
    if failed:
        raise SystemExit(f"Failed {len(failed)} icons:\n" + "\n".join(failed))


if __name__ == "__main__":
    main()
