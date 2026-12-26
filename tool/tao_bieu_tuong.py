"""Vẽ biểu tượng app rồi ghi ra đủ cỡ cho Android, iOS, web và macOS.

Chạy ở thư mục gốc của dự án: python tool/tao_bieu_tuong.py
Cần: pip install pillow numpy
"""

import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

GOC = Path(__file__).resolve().parent.parent
# Vẽ to rồi thu nhỏ cho mép mịn.
TO = 2048

# Trời chiều: xanh đậm trên cao, hồng ấm dưới chân trời.
TROI = [
    (0.0, (24, 42, 104)),
    (0.45, (56, 104, 192)),
    (0.78, (148, 146, 204)),
    (1.0, (240, 168, 150)),
]
NANG_TREN, NANG_DUOI = (255, 222, 112), (255, 176, 46)
MAY_TREN, MAY_DUOI = (255, 255, 255), (214, 226, 246)


def doc(moc, co):
    """Dải màu dọc theo các mốc (vị trí 0..1, màu)."""
    y = np.linspace(0, 1, co)
    cot = [np.interp(y, [m[0] for m in moc], [m[1][k] for m in moc]) for k in range(3)]
    dai = np.stack(cot, axis=-1).round().astype(np.uint8)
    return Image.fromarray(np.repeat(dai[:, None], co, axis=1), "RGB")


def hinh(ti_le):
    """Mặt trời nấp sau đám mây, nền trong suốt. ti_le là bề ngang so với khung."""
    don_vi = TO * ti_le / 100

    def o(x, y, r):
        # Khung hình rộng 100, cao 78, nằm giữa khung lớn.
        cx, cy = TO / 2 + (x - 50) * don_vi, TO / 2 + (y - 39) * don_vi
        return [cx - r * don_vi, cy - r * don_vi, cx + r * don_vi, cy + r * don_vi]

    def to_mau(mat_na, tren, duoi, y0, y1):
        a, b = (TO / 2 + (y - 39) * don_vi for y in (y0, y1))
        lop = doc([(a / TO, tren), (b / TO, duoi)], TO).convert("RGBA")
        lop.putalpha(mat_na)
        return lop

    nang = Image.new("L", (TO, TO))
    ImageDraw.Draw(nang).ellipse(o(68, 26, 26), fill=255)

    may = Image.new("L", (TO, TO))
    but = ImageDraw.Draw(may)
    # Ba cụm tròn, hai cụm ngoài chạm đáy ở cùng một mức nên đáy mây phẳng.
    for cum in [(20, 58, 20), (46, 45, 27), (76, 54, 24)]:
        but.ellipse(o(*cum), fill=255)
    but.rectangle([o(20, 0, 0)[0], o(0, 50, 0)[1], o(76, 0, 0)[0], o(0, 78, 0)[1]], fill=255)

    ket_qua = Image.new("RGBA", (TO, TO))
    quang = Image.new("RGBA", (TO, TO), (255, 206, 110, 0))
    quang.putalpha(nang.filter(ImageFilter.GaussianBlur(7 * don_vi)).point(lambda v: v * 0.55))
    ket_qua.alpha_composite(quang)
    ket_qua.alpha_composite(to_mau(nang, NANG_TREN, NANG_DUOI, 0, 52))
    bong = Image.new("RGBA", (TO, TO), (20, 34, 84, 0))
    bong.putalpha(may.filter(ImageFilter.GaussianBlur(3.5 * don_vi)).point(lambda v: v * 0.32))
    ket_qua.alpha_composite(bong, (0, round(2 * don_vi)))
    ket_qua.alpha_composite(to_mau(may, MAY_TREN, MAY_DUOI, 30, 78))
    return ket_qua


def bo_goc(anh, ban_kinh, le=0.0):
    """Cắt thành ô bo góc, chừa lề trong suốt chung quanh."""
    trong = round(TO * (1 - 2 * le))
    mat_na = Image.new("L", (trong, trong))
    ImageDraw.Draw(mat_na).rounded_rectangle([0, 0, trong - 1, trong - 1],
                                             radius=trong * ban_kinh, fill=255)
    ra = Image.new("RGBA", (TO, TO))
    ra.paste(anh.convert("RGB").resize((trong, trong), Image.LANCZOS), (round(TO * le),) * 2, mat_na)
    return ra


def ghi(anh, duong_dan, co):
    tep = GOC / duong_dan
    tep.parent.mkdir(parents=True, exist_ok=True)
    anh.resize((co, co), Image.LANCZOS).save(tep, optimize=True)


def main():
    nen = doc(TROI, TO)

    def day_o(ti_le):
        anh = nen.convert("RGBA")
        anh.alpha_composite(hinh(ti_le))
        return anh.convert("RGB")

    vuong = day_o(0.70)
    bo = bo_goc(vuong, 0.22)

    res = "android/app/src/main/res"
    # Biểu tượng thích ứng: khung 108dp, máy chỉ chắc chắn hiện vòng 66dp ở giữa.
    truoc = hinh(0.52)
    for ten, he_so in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)]:
        ghi(nen, f"{res}/drawable-{ten}/ic_launcher_background.png", round(108 * he_so))
        ghi(truoc, f"{res}/drawable-{ten}/ic_launcher_foreground.png", round(108 * he_so))
        ghi(bo, f"{res}/mipmap-{ten}/ic_launcher.png", round(48 * he_so))

    for tep in (GOC / "ios/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png"):
        canh, lan = re.search(r"-([\d.]+)x[\d.]+@(\d)x", tep.name).groups()
        ghi(vuong, tep.relative_to(GOC), round(float(canh) * int(lan)))

    mac = bo_goc(vuong, 0.225, le=0.098)
    for co in (16, 32, 64, 128, 256, 512, 1024):
        ghi(mac, f"macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_{co}.png", co)

    ghi(bo, "web/favicon.png", 64)
    phu = day_o(0.56)
    for co in (192, 512):
        ghi(bo, f"web/icons/Icon-{co}.png", co)
        ghi(phu, f"web/icons/Icon-maskable-{co}.png", co)


if __name__ == "__main__":
    main()
