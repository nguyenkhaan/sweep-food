"""Compile shopping references, never expiration rules, from pinned household sources."""

import csv
import hashlib
import json
from pathlib import Path
from typing import Any

FOODKEEPER = 'https://catalog.data.gov/dataset/fsis-foodkeeper-data'
CANADA = 'https://www.canada.ca/en/health-canada/services/general-food-safety-tips/safe-food-storage.html#a5'
HAWAII = 'https://nutritioncenter.ctahr.hawaii.edu/wp-content/uploads/2025/09/HNC-FOOD-SKILLS-COOKBOOK_Food-Basics.pdf'
FDA = 'https://www.fda.gov/food/buy-store-serve-safe-food/selecting-and-serving-fresh-and-frozen-seafood-safely'
UF = 'https://ask.ifas.ufl.edu/publication/'
# (refrigerator, freezer, cool pantry, original publisher / locator)
SPECIAL = {
    'HC-Pork': ('2–4 ngày', '8–12 tháng', None, CANADA),
    'HC-Beef': ('2–4 ngày', '10–12 tháng', None, CANADA),
    'HC-ChickenPieces': ('2–3 ngày', '6 tháng', None, CANADA),
    'HC-Shellfish': ('12–24 giờ', None, None, CANADA),
    'FDA-Seafood': ('Dùng trong 2 ngày từ lúc mua nếu giữ lạnh ngay.', 'Nếu chưa định dùng trong 2 ngày: gói kín và cấp đông sớm. Chưa có mốc chất lượng riêng.', None, FDA),
    'HNC-Potato': ('Không ưu tiên: có thể làm đổi vị và màu khi nấu.', '10–12 tháng, chỉ khi đã nấu chín và nghiền (FoodKeeper #297).', '1–2 tuần, nơi mát, tối và khô.', HAWAII+'#page=8'),
    'HNC-Taro': ('Không khuyến nghị cho củ nguyên.', 'Chỉ sau khi nấu chín kỹ; nguồn không nêu số ngày.', 'Ưu tiên dùng trong 2–3 ngày ở nơi mát, tối.', HAWAII+'#page=6'),
    'UGA-Chayote': ('Tối đa 1 tháng trong hộp/túi kín chống mất nước; kiểm tra hằng tuần. Nhiệt độ lý tưởng 10–15,5 °C, lạnh hơn dễ tổn thương.', None, None, 'https://nchfp.uga.edu/resources/entry/using-and-preserving-chayote'),
    'UF-Longan': ('5–7 ngày trong túi, tính từ khi thu hái tại nhà; không tính lại từ ngày mua.', None, None, UF+'MG049/pdf#page=6'),
    'UF-SugarApple': ('2–4 ngày khi quả chín mềm.', None, 'Để quả già chín mềm trước khi chuyển lạnh.', UF+'MG330/pdf#page=6'),
    'UF-Caimito': ('Quả chín: cất trong túi; nguồn không nêu số ngày.', None, 'Để quả già chín hoàn toàn.', UF+'HS309/pdf'),
    'UF-Sapodilla': ('Có thể cất quả chín; chưa có số ngày phù hợp cho tủ gia đình.', None, None, UF+'MG057/pdf'),
}
CONDITIONS = {
    (248,'Freeze'): 'chỉ táo đã nấu', (261,'Freeze'): 'nho nguyên quả',
    (264,'Freeze'): 'thịt quả đã vo viên', (266,'Freeze'): 'đã thái lát, thêm nước chanh và đường',
    (480,'Pantry'): 'hoặc tới khi chín', (495,'Pantry'): 'hoặc tới khi chín',
}
UNITS = {'Days':'ngày','Weeks':'tuần','Months':'tháng','Years':'năm'}


def duration(row: dict[str, Any], mode: str) -> str | None:
    for prefix in ('DOP_', ''):
        field = prefix + mode
        unit = row.get(field+'_Metric')
        if unit == 'Not Recommended':
            return 'Không khuyến nghị cho dạng thực phẩm này.'
        if unit == 'When Ripe':
            return 'Để tới khi chín; không có mốc cố định.'
        lo, hi = row.get(field+'_Min'), row.get(field+'_Max')
        if lo is None or hi is None:
            continue
        if not 0 < lo <= hi or unit not in UNITS:
            raise ValueError((row['ID'], field, lo, hi, unit))
        value = f'{lo:g}' if lo == hi else f'{lo:g}–{hi:g}'
        condition = CONDITIONS.get((row['ID'], mode))
        return f'{value} {UNITS[unit]}' + (f' · {condition}' if condition else '')
    return None


def compile_guides(root: Path, ingredients: dict[str, dict[str, Any]]) -> dict[str, dict[str, str]]:
    raw = (root/'sources/raw/foodkeeper.json').read_bytes()
    if hashlib.sha256(raw).hexdigest() != '037df0d301126acd8a48824506f04d49d8be1a1144b81fa69e4170228dc2e91a':
        raise ValueError('FoodKeeper snapshot changed: recheck product IDs, units and tips')
    sheet = next(s for s in json.loads(raw)['sheets'] if s['name'] == 'Product')
    products = {r['ID']:r for cells in sheet['data'] if (r := {k:v for c in cells for k,v in c.items()})}
    guides = {}
    animals = {r['id'] for r in json.loads((root/'ingredients/common_animal.yaml').read_text(encoding='utf-8'))}
    with (root/'sources/household_storage.tsv').open(encoding='utf-8', newline='') as f:
        for entry in csv.DictReader(f, delimiter='\t'):
            ingredient, ref = entry['ingredient'], entry['foodkeeper_id']
            guide = {'scope':entry['scope_vi']}
            if ref.isdecimal():
                row = products[int(ref)]
                fridge, freezer, shelf = (duration(row, mode) for mode in ('Refrigerate','Freeze','Pantry'))
                for mode, wire in [('Refrigerate','REFRIGERATED'), ('Freeze','FROZEN'), ('Pantry','DRY_SHELF')]:
                    # Only an explicit purchase-based interval can anchor a new
                    # shopping reminder. Never reset ripening/cutting timelines.
                    lo = row.get(f'DOP_{mode}_Min')
                    unit = row.get(f'DOP_{mode}_Metric')
                    if lo and unit in UNITS and not row.get(f'{mode}_Tips') and not CONDITIONS.get((row['ID'],mode)):
                        guide['remind_'+wire] = f'P{lo:g}{unit[0]}'
                if row['ID'] == 306:
                    fridge = 'Quả nguyên: ưu tiên để ngoài tới khi chín; làm lạnh có thể giảm hương vị.'
                    guide.pop('remind_REFRIGERATED', None)
                if row['ID'] == 265:
                    shelf = 'Quả đã chín: cất lạnh; không dùng mốc ủ chín trên kệ.'
                    guide.pop('remind_DRY_SHELF', None)
                if ingredient not in animals and freezer and freezer[0].isdigit():
                    freezer += ' · Chỉ khi sơ chế phù hợp để đông từng loại; không áp dụng mặc định cho rau quả sống bỏ thẳng vào ngăn đông.'
                    guide.pop('remind_FROZEN', None)
                source = f'USDA FoodKeeper v128 · Product #{ref}: {row["Name"]}'
                guide['url'] = FOODKEEPER
            elif ref in SPECIAL:
                fridge, freezer, shelf, url = SPECIAL[ref]
                guide['url'] = url
                source = {'HC':'Health Canada', 'UF':'UF/IFAS Extension', 'FDA':'FDA', 'HNC':'University of Hawaiʻi', 'UGA':'University of Georgia'}[ref.split('-')[0]] + ' · ' + ref.split('-')[1]
            elif ref in {'CUT-FRUIT','CUT-VEG','NO-MUSHROOM'}:
                fridge = freezer = shelf = None
                if ref == 'NO-MUSHROOM':
                    guide['prepared'] = 'Chỉ món rau/nấm đã nấu, làm lạnh kịp thời: ngăn mát 3–4 ngày; ngăn đông 2–3 tháng.'
                    guide['url'], source = CANADA, 'Health Canada · Leftovers: cooked vegetable dishes'
                else:
                    page = 5 if ref == 'CUT-FRUIT' else 15
                    guide['prepared'] = 'Chỉ sau khi cắt: đậy kín và làm lạnh ngay, dùng trong 3–4 ngày từ khi cắt. Không dùng mốc này cho thực phẩm nguyên hoặc đã hư.'
                    guide['url'], source = f'{HAWAII}#page={page}', f'University of Hawaiʻi · Food Basics, tr. {page}'
            else:
                raise ValueError(f'Unknown source {ref}')
            if ingredient in animals:
                shelf = 'Không cất trên kệ; giữ lạnh kể cả khi định nấu hôm nay.'
            guide['source'] = source
            for key, value in [('REFRIGERATED',fridge), ('FROZEN',freezer), ('DRY_SHELF',shelf)]:
                if value:
                    guide[key] = value
            if ingredient in guides or not guide['scope']:
                raise ValueError(f'Duplicate ingredient or missing scope: {ingredient}')
            guides[ingredient] = guide
    if guides.keys() != ingredients.keys():
        raise ValueError(f'Household storage coverage mismatch: {guides.keys() ^ ingredients.keys()}')
    return guides
