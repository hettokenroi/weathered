"""Vẽ ảnh mây và mặt trăng cho nền trời, không lấy ảnh của ai.

Chạy ở thư mục gốc của dự án: python tool/tao_anh_troi.py
Thêm chữ may hoặc trang để chỉ vẽ một ảnh. Cần numpy và Pillow.
"""
import numpy as np
from PIL import Image, ImageFilter

rng = np.random.default_rng(2)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------- Mây: nhiễu lặp lại được theo cả hai chiều ----------
def noise(h, w, beta, stretch, low=0):
    fy = np.fft.fftfreq(h)[:, None] * h
    fx = np.fft.rfftfreq(w)[None, :] * w
    f = np.sqrt((fx * h / w * stretch) ** 2 + fy**2)
    f[0, 0] = 1
    amp = f ** (-beta / 2)
    amp[f < low] = 0
    amp[0, 0] = 0
    phase = rng.uniform(0, 2 * np.pi, amp.shape)
    n = np.fft.irfft2(amp * np.exp(1j * phase), s=(h, w))
    return (n - n.mean()) / n.std()


def clouds(path):
    h, w = 512, 1024
    base = noise(h, w, 3.4, 1.7, 2)
    dx = noise(h, w, 4.0, 1.4) * 26
    dy = noise(h, w, 4.0, 1.4) * 11
    detail = noise(h, w, 2.9, 1.2, 6)
    yy, xx = np.mgrid[0:h, 0:w]

    def warp(img, k):
        y, x = (yy + dy * k) % h, (xx + dx * k) % w
        y0, x0 = y.astype(int), x.astype(int)
        fy, fx = y - y0, x - x0
        y1, x1 = (y0 + 1) % h, (x0 + 1) % w
        y0, x0 = y0 % h, x0 % w
        return (img[y0, x0] * (1 - fy) * (1 - fx) + img[y0, x1] * (1 - fy) * fx
                + img[y1, x0] * fy * (1 - fx) + img[y1, x1] * fy * fx)

    n = warp(base, 1.0) + 0.33 * warp(detail, 1.6)
    alpha = smooth(-0.55, 2.0, n) ** 1.15
    light = 0.80 + 0.20 * smooth(-1.5, 1.6, n + 0.5 * np.roll(n, 7, 0) - n)
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = (light * 255)[..., None]
    out[..., 3] = alpha * 255
    Image.fromarray(out).save(path, quality=70, method=6)


# ---------- Mặt trăng: các biển trăng đặt đúng chỗ ----------
def fbm3(p, octaves, scale, seed):
    r = np.random.default_rng(seed)
    total, amp = 0, 1.0
    for _ in range(octaves):
        size = 32
        grid = r.uniform(-1, 1, (size,) * 3)
        q = p * scale + r.uniform(0, 32, 3)
        i = np.floor(q).astype(int)
        f = q - i
        f = f * f * (3 - 2 * f)
        v = 0
        for c in np.ndindex(2, 2, 2):
            weight = np.prod([np.where(c[k], f[..., k], 1 - f[..., k]) for k in range(3)], axis=0)
            v = v + weight * grid[tuple((i[..., k] + c[k]) % size for k in range(3))]
        total = total + amp * v
        amp *= 0.55
        scale *= 2.03
    return total


def unit(lat, lon):
    la, lo = np.radians(lat), np.radians(lon)
    return np.array([np.cos(la) * np.sin(lo), np.sin(la), np.cos(la) * np.cos(lo)])


SEAS = [  # vĩ độ, kinh độ, bán kính (độ), độ tối
    (34, -16, 17.5, 1), (27.5, 18, 10.5, 1), (9, 30, 12.5, 1.05), (17, 59, 7.5, 1.05),
    (-6, 52, 10.5, .9), (-15.5, 34.5, 5.5, .9), (-20, -16, 10.5, .85), (-24.5, -38.5, 6.8, 1),
    (-10, -23, 7, .85), (7, -31, 8, .75), (22, -56, 15, .95), (2, -49, 13, .9), (40, -56, 10, .9),
    (-9, -47, 8, .8), (13, 4, 4.2, .75), (2, 0, 3.6, .7), (12, -9, 4.3, .75), (45, -32, 4.2, .9),
    (50, -52, 6, .8), (37, 30, 4.5, .5), (56, -30, 5, .6), (57, -18, 4.6, .6), (56, -6, 4.6, .65),
    (56, 6, 4.4, .6), (55, 18, 4.2, .55), (54, 29, 4, .5), (57, 78, 4, .6), (-2, 87, 6, .5),
    (18, 37, 5, .9), (-1, 40, 6, .85), (1, 24, 6, .85), (13, 87, 4, .5),
]


def moon(path, size=560):
    s = size * 3 // 2
    axis = (np.arange(s) + 0.5) / s * 2 - 1
    x, y = np.meshgrid(axis * 1.004, -axis * 1.004)
    r2 = x * x + y * y
    z = np.sqrt(np.clip(1 - r2, 0, 1))
    p = np.stack([x, y, z], -1)
    warp = np.stack([fbm3(p, 6, 3.4, k) for k in (11, 12, 13)], -1)
    q = p + warp * 0.085
    q /= np.linalg.norm(q, axis=-1, keepdims=True)

    sea = np.zeros((s, s))
    for lat, lon, radius, depth in SEAS:
        angle = np.degrees(np.arccos(np.clip(q @ unit(lat, lon), -1, 1)))
        sea = np.maximum(sea, depth * smooth(radius * 1.2, radius * 0.72, angle))
    mottled = fbm3(p, 6, 4.5, 21)
    fine = fbm3(p, 4, 42, 22)
    albedo = 0.77 + 0.075 * mottled + 0.035 * fine
    albedo -= sea * (0.33 + 0.13 * mottled)

    height = 0.0011 * fbm3(p, 4, 17, 23) * (1 - 0.8 * sea)
    r = np.random.default_rng(5)
    for _ in range(3800):
        v = r.normal(size=3)
        v /= np.linalg.norm(v)
        if v[2] < 0.03:
            continue
        rad = 0.0065 * (1 - r.uniform()) ** -0.52
        if rad > 0.052:
            continue
        if r.uniform() < 0.72 * float(sea[int((1 - v[1]) * s / 2) % s, int((1 + v[0]) * s / 2) % s]):
            continue
        cx, cy, reach = (1 + v[0]) * s / 2, (1 - v[1]) * s / 2, rad * 2 * s / 2 + 2
        a, b = max(0, int(cx - reach)), min(s, int(cx + reach))
        c, d = max(0, int(cy - reach)), min(s, int(cy + reach))
        if a >= b or c >= d:
            continue
        t = np.linalg.norm(p[c:d, a:b] - v, axis=-1) / rad
        bowl = np.where(t < 1, (t * t - 1) * 0.55, 0) + 0.34 * np.exp(-((t - 1) / 0.16) ** 2)
        # Hố trẻ sáng hơn nền, hố già gần như chìm mất.
        albedo[c:d, a:b] += np.exp(-(t / 0.9) ** 4) * r.normal(0, 0.035)
        height[c:d, a:b] += bowl * rad * 0.055 * r.uniform(0.35, 1)

    def spot(lat, lon, core, reach, gain, rays):
        nonlocal albedo
        v = unit(lat, lon)
        a = np.arccos(np.clip(p @ v, -1, 1))
        e = np.cross([0, 1, 0], v)
        e /= np.linalg.norm(e)
        n = np.cross(v, e)
        theta = np.arctan2(p @ n, p @ e)
        r = np.random.default_rng(int(abs(lat * 97 + lon)))
        beams = np.zeros_like(a)
        for _ in range(rays):
            d = np.angle(np.exp(1j * (theta - r.uniform(-np.pi, np.pi))))
            length = reach * r.uniform(0.4, 1)
            beams += np.exp(-(d * a / (0.012 + 0.045 * a)) ** 2) * smooth(length, 0, a) * r.uniform(.4, 1)
        halo = np.exp(-(a / (core * 2.2)) ** 2) * 0.8
        albedo = albedo + gain * (np.clip(beams, 0, 1) * (0.7 + 0.3 * mottled) + halo)

    spot(-43.3, -11.4, 0.034, 1.35, 0.24, 17)
    spot(9.6, -20.1, 0.036, 0.40, 0.26, 18)
    spot(8.1, -38, 0.018, 0.24, 0.20, 12)
    spot(23.7, -47.5, 0.018, 0.14, 0.30, 8)
    spot(-8.9, 61, 0.03, 0.2, 0.10, 8)
    spot(16.1, 46.8, 0.012, 0.16, 0.20, 7)
    for lat, lon, radius in [(51.6, -9.4, 1.6), (-5.4, -68.3, 3.0)]:
        a = np.degrees(np.arccos(np.clip(p @ unit(lat, lon), -1, 1)))
        albedo -= 0.26 * smooth(radius * 1.2, radius * 0.8, a)

    gy, gx = np.gradient(height * s / 2)
    relief = np.clip(1 + 2.0 * (gx * 0.75 + gy * 0.65), 0.45, 1.6)
    limb = 0.62 + 0.38 * np.clip(z, 0, 1) ** 0.4
    v = np.clip(albedo * relief * limb, 0, 1) ** 1.12
    edge = smooth(1.0, 0.988, np.sqrt(r2))
    rgb = np.stack([v * 1.0, v * 0.992, v * 0.965], -1)
    out = np.concatenate([rgb, edge[..., None]], -1)
    img = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))
    img = img.resize((size, size), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.0, 45, 0))
    img.save(path, quality=86, method=6)


import sys

if 'trang' not in sys.argv:
    clouds('assets/sky/clouds.webp')
if 'may' not in sys.argv:
    moon('assets/sky/moon.webp')
