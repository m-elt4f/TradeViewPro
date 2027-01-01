"""Generate the 1024px ApexTrade app icon used by the iOS asset catalog."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


SIZE = 2048
OUTPUT = Path(__file__).resolve().parents[1] / "ApexTrade/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"


def gradient_background() -> Image.Image:
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / (SIZE - 1)
    depth = np.clip(0.72 * y + 0.28 * (1 - x), 0, 1)
    top = np.array([10, 47, 64], dtype=np.float32)
    bottom = np.array([4, 9, 20], dtype=np.float32)
    rgb = top + (bottom - top) * depth[..., None]

    glow = np.exp(-(((x - 0.78) / 0.52) ** 2 + ((y - 0.13) / 0.50) ** 2))
    rgb += glow[..., None] * np.array([2, 36, 36], dtype=np.float32)

    cool_glow = np.exp(-(((x - 0.09) / 0.56) ** 2 + ((y - 0.86) / 0.52) ** 2))
    rgb += cool_glow[..., None] * np.array([10, 19, 38], dtype=np.float32)
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def stroke_mask(points: list[tuple[float, float]], width: float) -> Image.Image:
    mask = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(mask)
    pixels = [(round(px * SIZE), round(py * SIZE)) for px, py in points]
    line_width = round(width * SIZE)
    draw.line(pixels, fill=255, width=line_width, joint="curve")
    radius = line_width / 2
    for px, py in pixels:
        draw.ellipse((px - radius, py - radius, px + radius, py + radius), fill=255)
    return mask


def gradient_fill(mask: Image.Image, top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    y = np.linspace(0, 1, SIZE, dtype=np.float32)[:, None, None]
    colors = np.array(top, dtype=np.float32) * (1 - y) + np.array(bottom, dtype=np.float32) * y
    layer = Image.fromarray(np.repeat(colors, SIZE, axis=1).astype(np.uint8), "RGB")
    layer.putalpha(mask)
    return layer


def main() -> None:
    canvas = gradient_background().convert("RGBA")

    # Soft, glass-like atmosphere behind the mark.
    atmosphere = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    atmosphere_draw = ImageDraw.Draw(atmosphere)
    atmosphere_draw.ellipse((300, 110, 1750, 1560), fill=(77, 232, 218, 18))
    atmosphere_draw.ellipse((530, 340, 1518, 1328), fill=(83, 168, 255, 23))
    atmosphere = atmosphere.filter(ImageFilter.GaussianBlur(110))
    canvas = Image.alpha_composite(canvas, atmosphere)

    # Quiet market grid; it sits behind the monogram and stays out of its way.
    grid = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    grid_draw = ImageDraw.Draw(grid)
    for index in range(1, 6):
        y = round((0.53 + index * 0.074) * SIZE)
        grid_draw.line((240, y, 1808, y), fill=(167, 230, 244, 16), width=3)
    for index in range(-4, 5):
        x = round((0.5 + index * 0.152) * SIZE)
        grid_draw.line((x, 320, x, 1740), fill=(167, 230, 244, 12), width=3)
    grid = grid.filter(ImageFilter.GaussianBlur(0.8))
    canvas = Image.alpha_composite(canvas, grid)

    glyph = stroke_mask([(0.265, 0.800), (0.500, 0.195), (0.735, 0.800)], 0.097)
    glyph_glow = glyph.filter(ImageFilter.GaussianBlur(55))
    glow_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    glow_layer.putalpha(glyph_glow.point(lambda value: round(value * 0.43)))
    glow_layer.paste((38, 217, 214, 255), mask=glow_layer.getchannel("A"))
    canvas = Image.alpha_composite(canvas, glow_layer)

    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    shadow.putalpha(glyph.filter(ImageFilter.GaussianBlur(24)).point(lambda value: round(value * 0.38)))
    shadow.paste((0, 6, 15, 255), mask=shadow.getchannel("A"))
    shifted_shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    shifted_shadow.alpha_composite(shadow, dest=(0, 24))
    canvas = Image.alpha_composite(canvas, shifted_shadow)

    monogram = gradient_fill(glyph, (130, 250, 229), (39, 143, 239))
    canvas = Image.alpha_composite(canvas, monogram)

    # A rising gold crossbar turns the "A" into an upward trend arrow.
    start = (0.345, 0.637)
    base = (0.665, 0.535)
    tip = (0.742, 0.503)
    arrow = stroke_mask([start, base], 0.058)
    perpendicular = (0.315, 0.949)
    wing = 0.058

    def offset(point: tuple[float, float], amount: float) -> tuple[float, float]:
        return point[0] + perpendicular[0] * amount, point[1] + perpendicular[1] * amount

    arrow_head = Image.new("L", (SIZE, SIZE), 0)
    head_draw = ImageDraw.Draw(arrow_head)
    head_draw.polygon(
        [
            (round(tip[0] * SIZE), round(tip[1] * SIZE)),
            (round(offset(base, wing)[0] * SIZE), round(offset(base, wing)[1] * SIZE)),
            (round(base[0] * SIZE - 0.020 * SIZE), round(base[1] * SIZE + 0.010 * SIZE)),
            (round(offset(base, -wing)[0] * SIZE), round(offset(base, -wing)[1] * SIZE)),
        ],
        fill=255,
    )
    arrow_mask = Image.fromarray(np.maximum(np.asarray(arrow), np.asarray(arrow_head)), "L")

    arrow_glow = arrow_mask.filter(ImageFilter.GaussianBlur(38))
    arrow_glow_rgba = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    arrow_glow_rgba.putalpha(arrow_glow.point(lambda value: round(value * 0.45)))
    arrow_glow_rgba.paste((255, 185, 74, 255), mask=arrow_glow_rgba.getchannel("A"))
    canvas = Image.alpha_composite(canvas, arrow_glow_rgba)
    gold = gradient_fill(arrow_mask, (255, 224, 148), (255, 155, 55))
    canvas = Image.alpha_composite(canvas, gold)

    icon = canvas.convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    icon.save(OUTPUT, "PNG", optimize=True)
    print(f"Wrote {OUTPUT} ({OUTPUT.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
