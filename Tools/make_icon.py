"""Seyir uygulama ikonu üretici (1024x1024 PNG).

Kullanım: python Tools/make_icon.py
Çıktı:   Seyir/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "Seyir" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon-1024.png"

S = 4  # süpersampling
N = 1024 * S


def hex_rgb(value: str):
    value = value.lstrip("#")
    return np.array([int(value[i : i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


def bezier(p0, p1, p2, p3, steps=260):
    points = []
    for i in range(steps + 1):
        t = i / steps
        mt = 1 - t
        x = mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0]
        y = mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1]
        points.append((x, y))
    return points


def scaled(points):
    return [(x * S, y * S) for x, y in points]


def thick_polyline(draw, points, width, fill):
    # Geniş Pillow çizgileri keskin virajlarda çizgi artefaktları üretir;
    # bunun yerine eğri boyunca üst üste daireler damgalayarak pürüzsüz bir kalın çizgi elde ederiz.
    r = width / 2
    for x, y in points:
        draw.ellipse((x - r, y - r, x + r, y + r), fill=fill)


def dashes(points, dash_len, gap_len):
    """Bezier polyline üzerinde eşit aralıklı çizgiler üretir."""
    result = []
    current = []
    drawing = True
    remaining = dash_len
    for i in range(len(points) - 1):
        x0, y0 = points[i]
        x1, y1 = points[i + 1]
        seg = ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5
        if seg == 0:
            continue
        pos = 0.0
        while pos < seg:
            step = min(remaining, seg - pos)
            t0 = pos / seg
            t1 = (pos + step) / seg
            a = (x0 + (x1 - x0) * t0, y0 + (y1 - y0) * t0)
            b = (x0 + (x1 - x0) * t1, y0 + (y1 - y0) * t1)
            if drawing:
                if not current:
                    current.append(a)
                current.append(b)
            pos += step
            remaining -= step
            if remaining <= 1e-6:
                if drawing and len(current) > 1:
                    result.append(current)
                current = []
                drawing = not drawing
                remaining = dash_len if drawing else gap_len
    if drawing and len(current) > 1:
        result.append(current)
    return result


def make_background():
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    u = xx / N
    v = yy / N
    # Çapraz koyu lacivert gradyan
    top = hex_rgb("#111F38")
    bottom = hex_rgb("#05070E")
    t = np.clip(0.72 * u + 0.55 * v, 0, 1)[..., None]
    img = top * (1 - t) + bottom * t

    # Sağ-orta bölgede yumuşak nane ışıması
    cx, cy = 0.68 * N, 0.56 * N
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / (0.58 * N)
    glow = np.clip(1 - dist, 0, 1) ** 2.2
    img += hex_rgb("#2FE0AE") * (glow[..., None] * 0.22)

    # Sol altta hafif mavi ışıma
    cx2, cy2 = 0.16 * N, 0.86 * N
    dist2 = np.sqrt((xx - cx2) ** 2 + (yy - cy2) ** 2) / (0.46 * N)
    glow2 = np.clip(1 - dist2, 0, 1) ** 2.4
    img += hex_rgb("#4C8DFF") * (glow2[..., None] * 0.12)

    # Vinyet
    rc = np.sqrt((u - 0.5) ** 2 + (v - 0.5) ** 2) / 0.707
    vignette = np.clip(1 - rc, 0, 1) ** 0.6
    img *= (0.72 + 0.28 * vignette)[..., None]
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def main():
    base = make_background()

    # Rota eğrisi (1024 koordinat uzayı)
    curve = bezier((258, 792), (840, 842), (168, 262), (706, 300))
    curve_s = scaled(curve)
    curve_s = [(x, y) for x, y in curve_s]

    road_width = 122 * S
    border_width = road_width + 26 * S

    # 1) Yolun dış çerçevesi + ışıma
    glow_layer = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow_layer)
    thick_polyline(gd, curve_s, border_width + 46 * S, (72, 230, 171, 120))
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(34 * S))
    base = Image.alpha_composite(base, glow_layer)

    # 2) Yol gövdesi (nane → mavi gradyan)
    mask = Image.new("L", (N, N), 0)
    md = ImageDraw.Draw(mask)
    thick_polyline(md, curve_s, road_width, 255)

    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    t = np.clip(0.55 * (xx / N) + 0.45 * (1 - yy / N), 0, 1)
    start_c = hex_rgb("#48E6AB")
    end_c = hex_rgb("#5B9CFF")
    grad = start_c[None, None, :] * (1 - t[..., None]) + end_c[None, None, :] * t[..., None]
    road_rgb = np.clip(grad, 0, 255).astype(np.uint8)
    road_img = Image.fromarray(road_rgb, "RGB").convert("RGBA")
    base.paste(road_img, (0, 0), mask)

    # Yol kenar çizgisi (açık ton)
    edges = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ed = ImageDraw.Draw(edges)
    thick_polyline(ed, curve_s, road_width + 10 * S, (255, 255, 255, 255))
    inner_mask = Image.new("L", (N, N), 0)
    imd = ImageDraw.Draw(inner_mask)
    thick_polyline(imd, curve_s, road_width - 10 * S, 255)
    edge_alpha = np.array(edges.split()[3], dtype=np.float32) * (1 - np.array(inner_mask, dtype=np.float32) / 255.0)
    edge_rgba = np.zeros((N, N, 4), dtype=np.uint8)
    edge_rgba[..., :3] = np.array([255, 255, 255], dtype=np.uint8)
    edge_rgba[..., 3] = np.clip(edge_alpha * 0.42, 0, 255).astype(np.uint8)
    base = Image.alpha_composite(base, Image.fromarray(edge_rgba, "RGBA"))

    # 3) Kesikli orta çizgi
    dash_layer = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dash_layer)
    for piece in dashes(curve_s, dash_len=64 * S, gap_len=46 * S):
        # uçlardaki taşmayı kırp
        px = [p for p in piece if 0 <= p[0] <= N and 0 <= p[1] <= N]
        if len(px) < 2:
            continue
        dd.line(px, fill=(6, 14, 28, 235), width=int(15 * S))
        for x, y in (px[0], px[-1]):
            r = 7.5 * S
            dd.ellipse((x - r, y - r, x + r, y + r), fill=(6, 14, 28, 235))
    base = Image.alpha_composite(base, dash_layer)

    # 4) Başlangıç noktası (amber halka + beyaz merkez)
    start = (258 * S, 792 * S)
    start_layer = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    sd = ImageDraw.Draw(start_layer)
    for r, color in [(48 * S, (10, 18, 32, 255)), (37 * S, (255, 186, 74, 255)), (17 * S, (255, 250, 240, 255))]:
        sd.ellipse((start[0] - r, start[1] - r, start[0] + r, start[1] + r), fill=color)
    base = Image.alpha_composite(base, start_layer)

    # 5) Harita pini (bitiş)
    px, py = 716 * S, 218 * S
    pr = 118 * S
    tip_y = py + 168 * S

    pin_mask = Image.new("L", (N, N), 0)
    pd = ImageDraw.Draw(pin_mask)
    # Pin gövdesi: daire + sivri uç
    pd.ellipse((px - pr, py - pr, px + pr, py + pr), fill=255)
    pd.polygon(
        [
            (px - pr * 0.80, py + pr * 0.62),
            (px + pr * 0.80, py + pr * 0.62),
            (px, tip_y),
        ],
        fill=255,
    )
    # Birleşim noktalarını yumuşat
    pin_mask = pin_mask.filter(ImageFilter.GaussianBlur(2.0 * S))

    # Pin gölgesi
    shadow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    sh = ImageDraw.Draw(shadow)
    sh.bitmap((10 * S, 22 * S), pin_mask, fill=(0, 0, 0, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(22 * S))
    base = Image.alpha_composite(base, shadow)

    # Pin gradyanı (amber → turuncu)
    t_pin = np.clip((yy - (py - pr)) / (2.0 * pr), 0, 1)
    top_c = hex_rgb("#FFD35C")
    bot_c = hex_rgb("#FF9838")
    pin_grad = top_c[None, None, :] * (1 - t_pin[..., None]) + bot_c[None, None, :] * t_pin[..., None]
    pin_img = Image.fromarray(np.clip(pin_grad, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    base.paste(pin_img, (0, 0), pin_mask)

    # Pin iç halka
    inner = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    idraw = ImageDraw.Draw(inner)
    ir = 48 * S
    idraw.ellipse((px - ir, py - ir, px + ir, py + ir), fill=(7, 15, 29, 255))
    # iç nane noktası
    ir2 = 20 * S
    idraw.ellipse((px - ir2, py - ir2, px + ir2, py + ir2), fill=(72, 230, 171, 255))
    inner = inner.filter(ImageFilter.GaussianBlur(0.8 * S))
    base = Image.alpha_composite(base, inner)

    # Pin üst parlama
    hl = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hl)
    hd.ellipse(
        (px - pr * 0.62, py - pr * 0.72, px - pr * 0.05, py - pr * 0.26),
        fill=(255, 255, 255, 70),
    )
    hl = hl.filter(ImageFilter.GaussianBlur(10 * S))
    base = Image.alpha_composite(base, hl)

    # 6) Küçük parıltılar (yıldız noktaları)
    sparks = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    spd = ImageDraw.Draw(sparks)
    for (sx, sy, sr, alpha) in [
        (188, 250, 9, 180),
        (226, 318, 5, 130),
        (842, 610, 10, 170),
        (790, 700, 5, 120),
        (322, 196, 6, 110),
    ]:
        spd.ellipse(
            ((sx - sr) * S, (sy - sr) * S, (sx + sr) * S, (sy + sr) * S),
            fill=(214, 255, 240, alpha),
        )
    sparks = sparks.filter(ImageFilter.GaussianBlur(2.5 * S))
    base = Image.alpha_composite(base, sparks)

    # 7) İnce iç çerçeve (derinlik için)
    frame = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    fd = ImageDraw.Draw(frame)
    inset = 22 * S
    fd.rounded_rectangle(
        (inset, inset, N - inset, N - inset),
        radius=190 * S,
        outline=(255, 255, 255, 26),
        width=5 * S,
    )
    base = Image.alpha_composite(base, frame)

    # 1024'e küçült, alfa kanalını kaldır (App Store şeffaflık kabul etmez)
    final = base.convert("RGB").resize((1024, 1024), Image.LANCZOS)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    final.save(OUT, "PNG", optimize=True)
    print(f"Kaydedildi: {OUT} ({OUT.stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
