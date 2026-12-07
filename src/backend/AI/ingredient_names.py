"""Ingredient name keys and culinary aliases shared by parsing, ranking and cooking."""

import re
import unicodedata


def normalize_text(text: str | None) -> str:
    """Lowercase an NFC name and collapse whitespace without stripping accents."""
    if not text:
        return ""
    return " ".join(unicodedata.normalize("NFC", str(text)).lower().split())


SYNONYM_GROUPS: list[set[str]] = [
    {
        "thịt ba chỉ",
        "thịt ba rọi",
        "ba rọi",
        "ba chỉ",
        "thịt lợn ba chỉ",
        "thịt heo ba chỉ",
    },
    {
        "thịt heo",
        "thịt lợn",
        "thịt thăn",
        "thịt nạc",
        "thịt heo nạc",
        "thịt lợn nạc",
        "thịt băm",
        "thịt xay",
        "thịt bầm",
    },
    {
        "thịt bò",
        "thịt bò thăn",
        "bò phi lê",
        "thăn bò",
        "ba chỉ bò",
        "ba rọi bò",
        "bắp bò",
        "bò tơ",
        "bò",
    },
    {
        "thịt gà",
        "thịt gà ta",
        "ức gà",
        "đùi gà",
        "cánh gà",
        "gà",
        "gà ta",
        "gà phi lê",
        "gà ác",
    },
    {"tôm", "tôm sú", "tôm thẻ", "tôm càng", "tôm đồng", "tép", "tôm tươi", "tôm bạc"},
    {"mực", "mực ống", "mực lá", "bạch tuộc", "bạch tuột"},
    {"cá", "cá lóc", "cá basa", "cá chép", "cá nục", "cá thu", "cá rô", "cá trắm"},
    {"coca", "coca cola", "cô ca", "cocacola"},
    {"giá", "giá đỗ", "giá đậu xanh"},
    {"hoa chuối", "bắp chuối"},
    {"dứa", "thơm", "khóm"},
    {"đậu phụ", "đậu hũ", "tàu hũ"},
    {"bắp", "ngô", "bắp non"},
    {"chả lụa", "giò lụa", "giò"},
    {"mộc nhĩ", "nấm mèo"},
    # Staple seasonings & aromatics
    {
        "đường",
        "đường cát",
        "đường trắng",
        "đường nâu",
        "đường vàng",
        "đường kính",
        "đường phèn",
        "đg",
    },
    {
        "tiêu",
        "tiêu hạt",
        "tiêu xay",
        "tiêu sọ",
        "tiêu đen",
        "tiêu trắng",
        "hạt tiêu",
        "tiêu bắc",
    },
    {
        "ớt",
        "trái ớt",
        "quả ớt",
        "ớt tươi",
        "ớt sừng",
        "ớt hiểm",
        "ớt hiểm xanh",
        "ớt chỉ thiên",
        "ớt đỏ",
        "ớt băm",
    },
    {"dầu ăn", "dầu thực vật", "dầu đậu nành", "dầu mè", "mỡ heo", "mỡ nước"},
    {
        "nước mắm",
        "nước mắm ngon",
        "nước mắm truyền thống",
        "nước mắm cốt",
        "nước mắm cá",
        "nc mắm",
    },
    {
        "muối",
        "muối ăn",
        "muối hạt",
        "muối hột",
        "muối tinh",
        "muối bọt",
        "muối i-ốt",
        "muối iot",
        "muối trắng",
    },
    {
        "hạt nêm",
        "bột nêm",
        "hạt nêm heo",
        "hạt nêm gà",
        "hạt nêm knorr",
        "bột canh",
        "mì chính",
        "bột ngọt",
    },
    {"hành tím", "hành khô", "hành củ khô", "hành củ", "hành tím nhỏ"},
    {"tỏi", "tỏi củ", "tỏi tép", "tép tỏi", "tỏi băm", "tỏi cô đơn"},
    {"hành lá", "hành hoa", "hành tươi", "đầu hành lá", "đầu hành"},
    {"nước tương", "xì dầu", "nước tương phú sĩ", "nước tương maggi"},
]


def extract_pantry_name_aliases(raw_name: str) -> set[str]:
    """Expand ingredient name by extracting parentheses sub-phrases and Vietnamese synonyms."""
    aliases: set[str] = set()
    name = (raw_name or "").strip().lower()
    if not name:
        return aliases

    aliases.add(name)

    # 1. Extract content inside parentheses: e.g. "thịt ba chỉ (ba rọi) heo" -> "ba rọi"
    paren_contents = re.findall(r"\((.*?)\)", name)
    for p in paren_contents:
        clean_p = p.strip().lower()
        if clean_p:
            aliases.add(clean_p)

    # 2. Name without parentheses: e.g. "thịt ba chỉ heo"
    without_parens = re.sub(r"\(.*?\)", "", name).strip()
    if without_parens:
        aliases.add(re.sub(r"\s+", " ", without_parens))

    # 3. Culinary synonyms
    found_synonyms: set[str] = set()
    for group in SYNONYM_GROUPS:
        if not aliases.isdisjoint(group):
            found_synonyms.update(group)

    aliases.update(found_synonyms)
    return aliases
