"""由 tool/brand/avatar.png 生成各平台的应用图标。

用法：python tool/make_icons.py   （需要 pip install pillow）
"""

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "android/app/src/main/res"
IOS = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
BOARD = (0x28, 0x24, 0x1F)

avatar = Image.open(ROOT / "tool/brand/avatar.png").convert("RGB")
# 只留印章：小图标里四周的电路看不清，还会把字挤小
seal = avatar.crop((176, 176, 848, 848))


def icon(size):
    source = seal if size <= 48 else avatar
    return source.resize((size, size), Image.LANCZOS)


def main():
    icon(48).save(ROOT / "web/favicon.png")
    for size in (192, 512):
        icon(size).save(ROOT / f"web/icons/Icon-{size}.png")
        icon(size).save(ROOT / f"web/icons/Icon-maskable-{size}.png")

    for path in IOS.glob("Icon-App-*.png"):
        with Image.open(path) as old:
            size = old.width
        icon(size).save(path)

    for name, scale in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
        folder = RES / f"mipmap-{name}"
        icon(int(48 * scale)).save(folder / "ic_launcher.png")
        # 自适应图标：画布 108dp，系统只露出中间 72dp；
        # 图缩到 86dp，圆形裁切时印章的四角也不会被切掉
        canvas = int(108 * scale)
        inner = int(86 * scale)
        layer = Image.new("RGB", (canvas, canvas), BOARD)
        offset = (canvas - inner) // 2
        layer.paste(avatar.resize((inner, inner), Image.LANCZOS), (offset, offset))
        layer.save(folder / "ic_launcher_foreground.png")

    frames = [icon(s) for s in (16, 32, 48, 256)]
    frames[-1].save(
        ROOT / "windows/runner/resources/app_icon.ico",
        sizes=[f.size for f in frames],
        append_images=frames[:-1],
    )


if __name__ == "__main__":
    main()
