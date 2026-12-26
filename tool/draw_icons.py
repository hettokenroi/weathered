import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
CANVAS = 2048

SKY = [
    (0.0, (24, 42, 104)),
    (0.45, (56, 104, 192)),
    (0.78, (148, 146, 204)),
    (1.0, (240, 168, 150)),
]
SUN_TOP, SUN_BOTTOM = (255, 222, 112), (255, 176, 46)
CLOUD_TOP, CLOUD_BOTTOM = (255, 255, 255), (214, 226, 246)


def vertical_gradient(stops, size):
    y = np.linspace(0, 1, size)
    channels = [
        np.interp(y, [stop[0] for stop in stops], [stop[1][k] for stop in stops])
        for k in range(3)
    ]
    column = np.stack(channels, axis=-1).round().astype(np.uint8)
    return Image.fromarray(np.repeat(column[:, None], size, axis=1), "RGB")


def draw_symbol(scale):
    unit = CANVAS * scale / 100

    def circle(x, y, r):
        cx, cy = CANVAS / 2 + (x - 50) * unit, CANVAS / 2 + (y - 39) * unit
        return [cx - r * unit, cy - r * unit, cx + r * unit, cy + r * unit]

    def fill(mask, top, bottom, y0, y1):
        a, b = (CANVAS / 2 + (y - 39) * unit for y in (y0, y1))
        layer = vertical_gradient([(a / CANVAS, top), (b / CANVAS, bottom)], CANVAS)
        layer = layer.convert("RGBA")
        layer.putalpha(mask)
        return layer

    sun = Image.new("L", (CANVAS, CANVAS))
    ImageDraw.Draw(sun).ellipse(circle(68, 26, 26), fill=255)

    cloud = Image.new("L", (CANVAS, CANVAS))
    pen = ImageDraw.Draw(cloud)
    for puff in [(20, 58, 20), (46, 45, 27), (76, 54, 24)]:
        pen.ellipse(circle(*puff), fill=255)
    left, right = circle(20, 0, 0)[0], circle(76, 0, 0)[0]
    top, bottom = circle(0, 50, 0)[1], circle(0, 78, 0)[1]
    pen.rectangle([left, top, right, bottom], fill=255)

    result = Image.new("RGBA", (CANVAS, CANVAS))
    glow = Image.new("RGBA", (CANVAS, CANVAS), (255, 206, 110, 0))
    glow.putalpha(
        sun.filter(ImageFilter.GaussianBlur(7 * unit)).point(lambda v: v * 0.55)
    )
    result.alpha_composite(glow)
    result.alpha_composite(fill(sun, SUN_TOP, SUN_BOTTOM, 0, 52))
    shadow = Image.new("RGBA", (CANVAS, CANVAS), (20, 34, 84, 0))
    shadow.putalpha(
        cloud.filter(ImageFilter.GaussianBlur(3.5 * unit)).point(lambda v: v * 0.32)
    )
    result.alpha_composite(shadow, (0, round(2 * unit)))
    result.alpha_composite(fill(cloud, CLOUD_TOP, CLOUD_BOTTOM, 30, 78))
    return result


def round_corners(image, radius, margin=0.0):
    side = round(CANVAS * (1 - 2 * margin))
    mask = Image.new("L", (side, side))
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, side - 1, side - 1], radius=side * radius, fill=255
    )
    result = Image.new("RGBA", (CANVAS, CANVAS))
    resized = image.convert("RGB").resize((side, side), Image.LANCZOS)
    result.paste(resized, (round(CANVAS * margin),) * 2, mask)
    return result


def save(image, path, size):
    file = ROOT / path
    file.parent.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.LANCZOS).save(file, optimize=True)


def main():
    background = vertical_gradient(SKY, CANVAS)

    def full_icon(scale):
        image = background.convert("RGBA")
        image.alpha_composite(draw_symbol(scale))
        return image.convert("RGB")

    square = full_icon(0.70)
    rounded = round_corners(square, 0.22)

    res = "android/app/src/main/res"
    foreground = draw_symbol(0.52)
    densities = [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)]
    for name, factor in densities:
        layer_size = round(108 * factor)
        save(background, f"{res}/drawable-{name}/ic_launcher_background.png", layer_size)
        save(foreground, f"{res}/drawable-{name}/ic_launcher_foreground.png", layer_size)
        save(rounded, f"{res}/mipmap-{name}/ic_launcher.png", round(48 * factor))

    for file in (ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png"):
        side, factor = re.search(r"-([\d.]+)x[\d.]+@(\d)x", file.name).groups()
        save(square, file.relative_to(ROOT), round(float(side) * int(factor)))

    mac = round_corners(square, 0.225, margin=0.098)
    for size in (16, 32, 64, 128, 256, 512, 1024):
        path = f"macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_{size}.png"
        save(mac, path, size)

    save(rounded, "web/favicon.png", 64)
    maskable = full_icon(0.56)
    for size in (192, 512):
        save(rounded, f"web/icons/Icon-{size}.png", size)
        save(maskable, f"web/icons/Icon-maskable-{size}.png", size)


if __name__ == "__main__":
    main()
