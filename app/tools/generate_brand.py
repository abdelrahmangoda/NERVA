#!/usr/bin/env python3
"""Draws the launcher icons, web icons and splash art from the PV Pair logo.

Run from the app directory: python3 tools/generate_brand.py
Needs cairocffi and fontTools.
"""

import math
from pathlib import Path

import cairocffi as cairo
from fontTools.pens.basePen import BasePen
from fontTools.ttLib import TTFont

APP = Path(__file__).resolve().parent.parent
RES = APP / "android/app/src/main/res"
WEB = APP / "web"

MINT, BLACK, WHITE = "#6EE7B7", "#000000", "#FFFFFF"
IVORY, BURGUNDY, SAND, INK = "#FFF0DC", "#6D0004", "#DEA880", "#4A0A0F"
MUTED_NIGHT = "#A1A1AA"
# The app icon, the same everywhere: ivory PV on deep crimson burgundy.
ICON_BG, ICON_FG = "#790B13", "#FFF0DC"

# The logo in a 100 x 100 box, as in lib/ui/widgets/brand.dart.
P_PATH = "M14 80 L14 20 L29 20 C40 20 46 26 46 35 C46 44 40 50 29 50 L14 50"
V_PATH = "M50 40 L68 80 L87 20"
P_WIDTH, GAP_WIDTH, V_WIDTH = 13, 21, 13
LEFT, TOP, WIDTH, HEIGHT = 7.5, 13.5, 86.0, 73.0

# (suffix, density scale)
DENSITIES = [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3),
             ("xxxhdpi", 4)]


def rgb(value):
    return tuple(int(value[i:i + 2], 16) / 255 for i in (1, 3, 5))


def trace(ctx, path):
    tokens = path.split()
    i = 0
    while i < len(tokens):
        command, first = tokens[i][0], tokens[i][1:]
        count = {"M": 2, "L": 2, "C": 6}[command]
        values = [float(first)] + [float(t) for t in tokens[i + 1:i + count]]
        if command == "M":
            ctx.move_to(*values)
        elif command == "L":
            ctx.line_to(*values)
        else:
            ctx.curve_to(*values)
        i += count


def monogram(ctx, x, y, width, p_color, v_color, gap_color):
    """Draws the logo with its visible left edge at x, top at y."""
    ctx.save()
    ctx.translate(x, y)
    ctx.scale(width / WIDTH, width / WIDTH)
    ctx.translate(-LEFT, -TOP)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    ctx.set_line_join(cairo.LINE_JOIN_ROUND)
    for path, color, stroke in ((P_PATH, p_color, P_WIDTH),
                                (V_PATH, gap_color, GAP_WIDTH),
                                (V_PATH, v_color, V_WIDTH)):
        trace(ctx, path)
        ctx.set_source_rgb(*rgb(color))
        ctx.set_line_width(stroke)
        ctx.stroke()
    ctx.restore()


def centred_mark(ctx, cx, cy, width, *colors):
    monogram(ctx, cx - width / 2, cy - width * HEIGHT / WIDTH / 2, width,
             *colors)


class CairoPen(BasePen):
    def __init__(self, ctx, glyphs):
        super().__init__(glyphs)
        self.ctx = ctx

    def _moveTo(self, p):
        self.ctx.move_to(*p)

    def _lineTo(self, p):
        self.ctx.line_to(*p)

    def _curveToOne(self, a, b, c):
        self.ctx.curve_to(*a, *b, *c)

    def _closePath(self):
        self.ctx.close_path()


FONTS = {}


def font(weight):
    if weight not in FONTS:
        FONTS[weight] = TTFont(APP / f"assets/fonts/Figtree-{weight}.ttf")
    return FONTS[weight]


def text_width(text, weight, size):
    face = font(weight)
    cmap, metrics = face.getBestCmap(), face["hmtx"]
    scale = size / face["head"].unitsPerEm
    return sum(metrics[cmap[ord(c)]][0] for c in text) * scale


def text(ctx, value, x, baseline, weight, size, color):
    face = font(weight)
    cmap, metrics = face.getBestCmap(), face["hmtx"]
    glyphs = face.getGlyphSet()
    scale = size / face["head"].unitsPerEm
    ctx.save()
    ctx.translate(x, baseline)
    ctx.scale(scale, -scale)
    ctx.set_source_rgb(*rgb(color))
    for character in value:
        name = cmap[ord(character)]
        glyphs[name].draw(CairoPen(ctx, glyphs))
        ctx.fill()
        ctx.translate(metrics[name][0], 0)
    ctx.restore()


def wordmark(ctx, cx, baseline, size, night):
    first, second = (WHITE, MINT) if night else (BURGUNDY, SAND)
    x = cx - text_width("PrediVit", 800, size) / 2
    text(ctx, "Predi", x, baseline, 800, size, first)
    text(ctx, "Vit", x + text_width("Predi", 800, size), baseline, 800, size,
         second)
    line, small = "Predict Early. Protect Life.", size * 0.43
    text(ctx, line, cx - text_width(line, 600, small) / 2,
         baseline + size * 0.75, 600, small,
         MUTED_NIGHT if night else INK)


def png(path, width, height, draw):
    path.parent.mkdir(parents=True, exist_ok=True)
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, width, height)
    draw(cairo.Context(surface))
    surface.write_to_png(str(path))


def rounded(ctx, x, y, side, radius):
    ctx.new_sub_path()
    for cx, cy, start in ((x + side - radius, y + radius, -90),
                          (x + side - radius, y + side - radius, 0),
                          (x + radius, y + side - radius, 90),
                          (x + radius, y + radius, 180)):
        ctx.arc(cx, cy, radius, math.radians(start), math.radians(start + 90))
    ctx.close_path()


def icon_tile(ctx, x, y, side):
    """The app icon: rounded square with the monogram."""
    rounded(ctx, x, y, side, side * 0.22)
    ctx.set_source_rgb(*rgb(ICON_BG))
    ctx.fill()
    centred_mark(ctx, x + side / 2, y + side / 2, side * 0.64,
                 ICON_FG, ICON_FG, ICON_BG)


def launcher(size, inset=1 / 24):
    def draw(ctx):
        icon_tile(ctx, size * inset, size * inset, size * (1 - 2 * inset))
    return draw


def maskable(size):
    def draw(ctx):
        ctx.set_source_rgb(*rgb(ICON_BG))
        ctx.paint()
        centred_mark(ctx, size / 2, size / 2, size * 0.52,
                     ICON_FG, ICON_FG, ICON_BG)
    return draw


def splash(scale, night):
    """Icon, wordmark and tagline for Android 11 and earlier: 220 x 170 dp."""
    def draw(ctx):
        ctx.scale(scale, scale)
        icon_tile(ctx, 62, 2, 96)
        wordmark(ctx, 110, 136, 34, night)
    return draw


def splash_icon(scale):
    """Android 12+ splash icon: 288 dp, everything inside the 192 dp circle."""
    def draw(ctx):
        ctx.scale(scale, scale)
        icon_tile(ctx, 84, 84, 120)
    return draw


def branding(scale, night):
    """Android 12+ branding image: 200 x 80 dp."""
    def draw(ctx):
        ctx.scale(scale, scale)
        wordmark(ctx, 100, 36, 30, night)
    return draw


def vector_foreground():
    """Adaptive icon foreground: 108 dp canvas, the mark 50 dp wide."""
    scale = 50 / WIDTH
    dx = (108 - 50) / 2 - LEFT * scale
    dy = (108 - HEIGHT * scale) / 2 - TOP * scale
    strokes = "".join(
        f"""
        <path
            android:pathData="{path}"
            android:strokeColor="{color}"
            android:strokeWidth="{width}"
            android:strokeLineCap="round"
            android:strokeLineJoin="round" />"""
        for path, color, width in ((P_PATH, ICON_FG, P_WIDTH),
                                   (V_PATH, ICON_BG, GAP_WIDTH),
                                   (V_PATH, ICON_FG, V_WIDTH)))
    return f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by tools/generate_brand.py -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <group
        android:translateX="{dx:.3f}"
        android:translateY="{dy:.3f}"
        android:scaleX="{scale:.5f}"
        android:scaleY="{scale:.5f}">{strokes}
    </group>
</vector>
"""


def write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content)


LAUNCH_BACKGROUND = """<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by tools/generate_brand.py -->
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/splash_background" />
    <item>
        <bitmap
            android:gravity="center"
            android:src="@drawable/splash_logo" />
    </item>
</layer-list>
"""


def styles(night, android12):
    parent = "Black" if night else "Light"
    items = """
        <item name="android:windowBackground">@drawable/launch_background</item>"""
    if android12:
        items += """
        <item name="android:windowSplashScreenBackground">@color/splash_background</item>
        <item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_icon</item>
        <item name="android:windowSplashScreenBrandingImage">@drawable/splash_branding</item>"""
    return f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by tools/generate_brand.py -->
<resources>
    <!-- Shown while the process starts; removed at Flutter's first frame. -->
    <style name="LaunchTheme" parent="@android:style/Theme.{parent}.NoTitleBar">{items}
    </style>
    <!-- Window behind the Flutter UI. -->
    <style name="NormalTheme" parent="@android:style/Theme.{parent}.NoTitleBar">
        <item name="android:windowBackground">?android:colorBackground</item>
    </style>
</resources>
"""


def main():
    for suffix, density in DENSITIES:
        size = round(48 * density)
        png(RES / f"mipmap-{suffix}/ic_launcher.png", size, size,
            launcher(size))
        for night in (False, True):
            folder = RES / f"drawable-{'night-' if night else ''}{suffix}"
            png(folder / "splash_logo.png", round(220 * density),
                round(170 * density), splash(density, night))
            png(folder / "splash_icon.png", round(288 * density),
                round(288 * density), splash_icon(density))
            png(folder / "splash_branding.png", round(200 * density),
                round(80 * density), branding(density, night))

    write(RES / "drawable/ic_launcher_foreground.xml", vector_foreground())
    write(RES / "mipmap-anydpi-v26/ic_launcher.xml",
          """<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by tools/generate_brand.py -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
""")
    for night, folder in ((False, "values"), (True, "values-night")):
        launcher_color = (f'\n    <color name="launcher_background">{ICON_BG}</color>'
                          if not night else "")
        write(RES / folder / "colors.xml",
              f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by tools/generate_brand.py -->
<resources>
    <color name="splash_background">{BLACK if night else IVORY}</color>{launcher_color}
</resources>
""")
        write(RES / folder / "styles.xml", styles(night, False))
        write(RES / f"{folder}-v31" / "styles.xml", styles(night, True))
    for folder in ("drawable", "drawable-v21"):
        write(RES / folder / "launch_background.xml", LAUNCH_BACKGROUND)

    png(WEB / "favicon.png", 64, 64, launcher(64, 0))
    for size in (192, 512):
        png(WEB / f"icons/Icon-{size}.png", size, size, launcher(size))
        png(WEB / f"icons/Icon-maskable-{size}.png", size, size,
            maskable(size))
    for night, name in ((False, "splash-light"), (True, "splash-dark")):
        png(WEB / f"icons/{name}.png", 440, 340, splash(2, night))


if __name__ == "__main__":
    main()
