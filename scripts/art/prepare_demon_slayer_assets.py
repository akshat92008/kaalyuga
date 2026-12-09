"""
Derives element-authentic hand-painted Demon Slayer sprite sheets from the artist-painted
Parashu / Molten Slag / Shockwave / Blood Slash sheets AND paints seamless Hades/Ufotable
indigo-stone, hammered-brass, and glowing Wisteria cluster textures for Blender 3D props.
"""

import math
import os
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
VFX_DIR = os.path.join(ROOT, "public/kaalyuga/vfx")
ENV_DIR = os.path.join(ROOT, "public/kaalyuga/env3d")
os.makedirs(VFX_DIR, exist_ok=True)
os.makedirs(ENV_DIR, exist_ok=True)


def remap_sheet_palette(src_path: str, out_path: str, stops: list[tuple[float, tuple[int, int, int]]]):
    """
    Preserves exact hand-inked dark sumi-e outlines & clean alpha channel from a painted
    warm-fire sprite sheet while remapping luminous paint pigments across a custom multi-stop palette.
    """
    img = Image.open(src_path).convert("RGBA")
    arr = np.asarray(img, dtype=np.float32)
    r, g, b, a = arr[..., 0], arr[..., 1], arr[..., 2], arr[..., 3]

    # Perceived luminance [0..1] and max-channel chroma [0..1]
    luma = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
    maxc = np.maximum(r, np.maximum(g, b)) / 255.0
    minc = np.minimum(r, np.minimum(g, b)) / 255.0
    sat = (maxc - minc) / np.maximum(maxc, 1e-4)

    # Preserve pure black/charcoal ink strokes (low luma + low saturation)
    ink_mask = np.clip((0.18 - luma) / 0.12, 0.0, 1.0) * np.clip((0.45 - sat) / 0.35, 0.0, 1.0)

    # Paint lookup scalar t in [0..1]: dark edges -> midtone -> incandescent core
    t = np.clip((luma - 0.10) / 0.86, 0.0, 1.0)
    # Neutral smoky grey pixels keep darker smoked pigment tint instead of oversaturating
    smoke_weight = np.clip((0.30 - sat) / 0.25, 0.0, 1.0) * np.clip(1.0 - np.abs(luma - 0.35) * 1.4, 0.0, 1.0)

    out_rgb = np.zeros_like(arr[..., :3])
    for i in range(len(stops) - 1):
        t0, c0 = stops[i]
        t1, c1 = stops[i + 1]
        seg = np.clip((t - t0) / max(1e-5, t1 - t0), 0.0, 1.0)
        mask = (t >= t0) & (t <= t1 if i == len(stops) - 2 else t < t1)
        for ch in range(3):
            out_rgb[..., ch] = np.where(mask, c0[ch] + (c1[ch] - c0[ch]) * seg, out_rgb[..., ch])

    # Darken smoked soot curls subtly while keeping element hue hint
    out_rgb = out_rgb * (1.0 - 0.58 * smoke_weight[..., None])

    # Restore sharp black sumi-e ink outlines untouched
    ink_col = np.array([12.0, 8.0, 18.0], dtype=np.float32)
    final_rgb = out_rgb * (1.0 - ink_mask[..., None]) + ink_col * ink_mask[..., None]

    out = np.dstack([
        np.clip(final_rgb, 0, 255).astype(np.uint8),
        a.astype(np.uint8),
    ])
    Image.fromarray(out, mode="RGBA").save(out_path, optimize=True)


# 4 Authentic Ufotable Breathing Style Palettes
PALETTES = {
    "varuna": [
        (0.00, (10, 20, 68)),
        (0.28, (22, 78, 208)),
        (0.62, (48, 210, 255)),
        (0.86, (176, 248, 255)),
        (1.00, (248, 254, 255)),
    ],
    "vajra": [
        (0.00, (24, 38, 128)),
        (0.26, (56, 126, 255)),
        (0.56, (255, 224, 62)),
        (0.84, (255, 248, 175)),
        (1.00, (255, 255, 255)),
    ],
    "vayu": [
        (0.00, (8, 46, 36)),
        (0.28, (18, 138, 92)),
        (0.62, (64, 238, 162)),
        (0.86, (195, 255, 224)),
        (1.00, (244, 255, 250)),
    ],
    "susanoo": [
        (0.00, (36, 4, 14)),
        (0.30, (168, 18, 34)),
        (0.64, (244, 58, 42)),
        (0.86, (255, 206, 82)),
        (1.00, (255, 248, 204)),
    ],
}


def generate_element_sheets():
    sources = [
        ("clean_parashu_slashes_3x3.png", "slashes_3x3"),
        ("clean_molten_slag_4x2.png", "vortex_4x2"),
        ("clean_shockwave_4x2.png", "shock_4x2"),
        ("clean_blood_slash_8x1.png", "arc_8x1"),
    ]
    for style, stops in PALETTES.items():
        for src_name, tag in sources:
            src = os.path.join(VFX_DIR, src_name)
            dst = os.path.join(VFX_DIR, f"ds_{style}_{tag}.png")
            if os.path.exists(src):
                remap_sheet_palette(src, dst, stops)
                print("Generated:", os.path.relpath(dst, ROOT))


def generate_temple_stone_textures():
    """Creates seamless 1024x1024 hand-painted indigo-slate temple masonry + bump map."""
    size = 1024
    albedo = Image.new("RGB", (size, size), (42, 46, 74))
    bump = Image.new("L", (size, size), 132)
    draw_a = ImageDraw.Draw(albedo, "RGBA")
    draw_b = ImageDraw.Draw(bump)

    rng = random.Random(42)
    rows = 8
    row_h = size // rows
    for r in range(rows):
        y0 = r * row_h
        cols = 4 if r % 2 == 0 else 5
        offset = -size // (cols * 2) if r % 2 == 1 else 0
        x = offset
        while x < size:
            w = int((size / cols) * rng.uniform(0.78, 1.24))
            shade = rng.randint(-10, 14)
            base_c = (48 + shade, 54 + shade, 86 + int(shade * 1.2))
            draw_a.rectangle([x + 4, y0 + 4, x + w - 4, y0 + row_h - 4], fill=base_c)
            bval = 148 + rng.randint(-12, 14)
            draw_b.rectangle([x + 4, y0 + 4, x + w - 4, y0 + row_h - 4], fill=bval)

            # Painterly anime color patches & subtle carved bezel
            for _ in range(10):
                px = x + 12 + rng.random() * max(12, w - 24)
                py = y0 + 12 + rng.random() * max(12, row_h - 24)
                pr = rng.uniform(14, 36)
                patch = (68, 76, 118, 28) if rng.random() > 0.45 else (28, 30, 52, 34)
                draw_a.ellipse([px - pr, py - pr * 0.6, px + pr, py + pr * 0.6], fill=patch)

            # Warm gold temple rune accent on occasional corner slabs
            if rng.random() < 0.22:
                draw_a.rectangle(
                    [x + 12, y0 + 12, x + w - 12, y0 + row_h - 12],
                    outline=(168, 128, 62, 68),
                    width=2,
                )

            # Moss & ink crevice outline
            draw_a.rectangle([x + 2, y0 + 2, x + w - 2, y0 + row_h - 2], outline=(16, 18, 34, 235), width=4)
            draw_b.rectangle([x + 2, y0 + 2, x + w - 2, y0 + row_h - 2], outline=38, width=5)
            # Subtle blue-teal shrine moss along bottom mortar seams
            if rng.random() < 0.45:
                draw_a.line(
                    [(x + 12, y0 + row_h - 3), (x + w - 16, y0 + row_h - 3)],
                    fill=(36, 92, 96, 115),
                    width=3,
                )
            x += w

    # Subtle weathered anime cracks
    for _ in range(32):
        cx = rng.uniform(0, size)
        cy = rng.uniform(0, size)
        pts = [(cx, cy)]
        for _ in range(4):
            cx += rng.uniform(-34, 34)
            cy += rng.uniform(-34, 34)
            pts.append((cx, cy))
        draw_a.line(pts, fill=(18, 20, 38, 175), width=2)
        draw_b.line(pts, fill=54, width=3)

    # Slight painterly soften so lines feel hand-brushed rather than MS-Paint sharp
    albedo = albedo.filter(ImageFilter.GaussianBlur(0.55))
    bump = bump.filter(ImageFilter.GaussianBlur(0.8))
    albedo.save(os.path.join(ENV_DIR, "temple_stone_albedo.png"), optimize=True)
    bump.save(os.path.join(ENV_DIR, "temple_stone_bump.png"), optimize=True)
    print("Generated temple_stone_albedo.png & temple_stone_bump.png")

    # Authentic hammered Chola temple bronze patina (no uniform polka dots!)
    bronze = Image.new("RGB", (512, 512), (96, 62, 34))
    draw_br = ImageDraw.Draw(bronze, "RGBA")
    for y in range(0, 512):
        rib = int(12 * math.sin(y * 0.08))
        draw_br.line([(0, y), (512, y)], fill=(96 + rib, 64 + rib // 2, 36 + rib // 3, 255))
    for _ in range(260):
        px = rng.uniform(0, 512)
        py = rng.uniform(0, 512)
        pr = rng.uniform(8, 28)
        col = (138, 94, 48, 45) if rng.random() > 0.4 else (38, 84, 76, 36)
        draw_br.ellipse([px - pr, py - pr * 0.5, px + pr, py + pr * 0.5], fill=col)
    for y in (64, 192, 320, 448):
        draw_br.line([(0, y), (512, y)], fill=(196, 148, 72, 160), width=4)
        draw_br.line([(0, y + 6), (512, y + 6)], fill=(38, 20, 10, 200), width=3)
    bronze.filter(ImageFilter.GaussianBlur(0.6)).save(os.path.join(ENV_DIR, "brass_patina_albedo.png"), optimize=True)
    print("Generated hammered brass_patina_albedo.png")


def generate_wisteria_cluster():
    """Paints delicate drooping anime Wisteria petals & twilight foliage (not spheres)."""
    w, h = 512, 512
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img, "RGBA")
    rng = random.Random(77)

    # Sweeping dark twisted branches + pointed twilight leaves along top
    for i in range(6):
        vx0 = 40 + i * 86 + rng.uniform(-12, 12)
        draw.line([(vx0, 0), (vx0 + rng.uniform(-34, 34), 85)], fill=(24, 14, 34, 245), width=6)
        for _ in range(6):
            lx = vx0 + rng.uniform(-36, 36)
            ly = rng.uniform(8, 68)
            ang = rng.uniform(-0.8, 0.8)
            ca, sa = math.cos(ang), math.sin(ang)
            pts = [
                (lx - ca * 18, ly - sa * 18),
                (lx - sa * 6, ly + ca * 6),
                (lx + ca * 22, ly + sa * 22),
                (lx + sa * 6, ly - ca * 6),
            ]
            draw.polygon(pts, fill=(32, 46, 68, 225), outline=(14, 10, 24, 240))

    strands = [
        (72, 26, 340, 1.0),
        (134, 18, 420, 1.1),
        (202, 12, 472, 1.18),
        (272, 16, 455, 1.15),
        (344, 22, 410, 1.05),
        (416, 30, 340, 0.96),
    ]
    for sx, sy, length, scale in strands:
        steps = 34
        for k in range(steps):
            t = k / (steps - 1)
            px = sx + math.sin(t * 4.2 + sx * 0.05) * 10.0
            py = sy + t * length
            rad = (1.0 - t * 0.62) * 22.0 * scale
            petals = max(2, int(4 * (1.0 - t * 0.45)))
            for j in range(petals):
                ox = (j - (petals - 1) * 0.5) * rad * 0.82 + rng.uniform(-6, 6)
                oy = rng.uniform(-5, 6)
                ang = rng.uniform(-0.55, 0.55)
                ca, sa = math.cos(ang), math.sin(ang)
                pw = rad * rng.uniform(0.42, 0.62)
                ph = rad * rng.uniform(0.75, 1.15)
                # Pointed floral diamond/teardrop petal shape
                poly = [
                    (px + ox, py + oy - ph * 0.45),
                    (px + ox + ca * pw - sa * (ph * 0.15), py + oy + sa * pw + ca * (ph * 0.15)),
                    (px + ox - sa * ph, py + oy + ca * ph),
                    (px + ox - ca * pw - sa * (ph * 0.15), py + oy - sa * pw + ca * (ph * 0.15)),
                ]
                col = (
                    (198, 134, 255, 228) if rng.random() > 0.45 else
                    (144, 72, 220, 232) if rng.random() > 0.25 else
                    (238, 198, 255, 236)
                )
                draw.polygon(poly, fill=col, outline=(28, 12, 52, 210))

    img = img.filter(ImageFilter.GaussianBlur(0.35))
    img.save(os.path.join(ENV_DIR, "wisteria_cluster.png"), optimize=True)
    print("Generated painterly wisteria_cluster.png")


if __name__ == "__main__":
    generate_element_sheets()
    generate_temple_stone_textures()
    generate_wisteria_cluster()
