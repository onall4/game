"""生成标题用的宋体子集：assets/fonts/ShiquSerif.ttf。

完整的思源宋体有十几 MB，这里只留 lib/ 源码里出现过的字，外加 ASCII。
Web 端读不到系统字体，所以必须随应用打包；改了标题等宋体文字后要重新运行。

用法：python tool/subset_font.py <思源宋体 Heavy 的 ttf 路径>   （需要 pip install fonttools）

思源宋体以 SIL OFL 1.1 授权，保留名称为 “Source”，因此子集改名为 “Shiqu Serif”。
"""

import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "fonts" / "ShiquSerif.ttf"


def main():
    chars = {chr(c) for c in range(0x20, 0x7F)}
    for f in (ROOT / "lib").rglob("*.dart"):
        chars |= {c for c in f.read_text(encoding="utf-8") if ord(c) > 0x7F}

    font = TTFont(sys.argv[1])
    options = subset.Options()
    options.hinting = False
    options.layout_features = ["kern"]
    s = subset.Subsetter(options)
    s.populate(text="".join(chars))
    s.subset(font)

    names = {1: "Shiqu Serif", 2: "Regular", 3: "ShiquSerif-Heavy", 4: "Shiqu Serif Heavy", 6: "ShiquSerif-Heavy"}
    table = font["name"]
    keep = {0, 13, 14}
    table.names = [n for n in table.names if n.nameID in keep and n.platformID == 3]
    for name_id, value in names.items():
        table.setName(value, name_id, 3, 1, 0x409)
    font.save(OUT)
    print(f"{len(chars)} chars, {OUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
