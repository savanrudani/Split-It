from PIL import Image, ImageDraw, ImageFont
import os, math

sizes = {
    'mipmap-mdpi':    48,
    'mipmap-hdpi':    72,
    'mipmap-xhdpi':   96,
    'mipmap-xxhdpi':  144,
    'mipmap-xxxhdpi': 192,
}

def draw_icon(size):
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Purple gradient background — simulate with two-color radial blend
    cx, cy = size / 2, size / 2
    radius = size / 2

    # Draw gradient circle pixel by pixel using concentric circles
    for r in range(int(radius), 0, -1):
        t = r / radius  # 1 = edge (dark), 0 = center (light)
        # Center: #7C6FEA (lighter purple), Edge: #4A3DB8 (deeper purple)
        red   = int(124 + (74  - 124) * t)
        green = int(111 + (61  - 111) * t)
        blue  = int(234 + (184 - 234) * t)
        draw.ellipse(
            [cx - r, cy - r, cx + r, cy + r],
            fill=(red, green, blue, 255)
        )

    # Rounded square mask — clip to rounded rect
    mask = Image.new('L', (size, size), 0)
    mask_draw = ImageDraw.Draw(mask)
    corner = size * 0.22
    mask_draw.rounded_rectangle([0, 0, size, size], radius=corner, fill=255)
    img.putalpha(mask)

    # Draw ₹ symbol in white
    # Try to load a font, fall back to default
    font_size = int(size * 0.62)
    font = None
    font_paths = [
        'C:/Windows/Fonts/NotoSans-Bold.ttf',
        'C:/Windows/Fonts/arial.ttf',
        'C:/Windows/Fonts/Arial.ttf',
        'C:/Windows/Fonts/segoeui.ttf',
    ]
    for fp in font_paths:
        if os.path.exists(fp):
            try:
                font = ImageFont.truetype(fp, font_size)
                break
            except:
                pass

    symbol = '₹'
    if font:
        bbox = draw.textbbox((0, 0), symbol, font=font)
        tw = bbox[2] - bbox[0]
        th = bbox[3] - bbox[1]
        x = (size - tw) / 2 - bbox[0]
        y = (size - th) / 2 - bbox[1] - size * 0.03
        draw.text((x, y), symbol, font=font, fill=(255, 255, 255, 255))
    else:
        # Fallback: draw a simple ₹ manually using lines
        m = size * 0.18
        lw = max(2, int(size * 0.07))
        # Vertical stroke
        draw.line([(cx, m), (cx, size - m)], fill='white', width=lw)
        # Top horizontal
        draw.line([(cx - size*0.2, m + size*0.05), (cx + size*0.2, m + size*0.05)], fill='white', width=lw)
        # Middle horizontal
        draw.line([(cx - size*0.2, m + size*0.2), (cx + size*0.2, m + size*0.2)], fill='white', width=lw)
        # Diagonal
        draw.line([(cx + size*0.2, m + size*0.2), (cx - size*0.15, size - m)], fill='white', width=lw)

    return img

base = 'spilt_flutter/android/app/src/main/res'
for folder, size in sizes.items():
    path = os.path.join(base, folder)
    os.makedirs(path, exist_ok=True)
    icon = draw_icon(size)
    icon.save(os.path.join(path, 'ic_launcher.png'))
    print(f'Generated {folder}/ic_launcher.png ({size}x{size})')

print('Done!')
