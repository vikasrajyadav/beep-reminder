"""Draws the app icon and writes every size. Needs Pillow.

Run from the project root:  python tool/make_icons.py
The icon is original artwork for this project, under the project's license.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
CANVAS = 1024
SCALE = 4  # supersampling for smooth edges
TOP, BOTTOM = (108, 106, 240), (43, 38, 128)
WHITE, MINT = (255, 255, 255), (94, 234, 212)

# Geometry on the 1024 canvas, centred: a dot with two pairs of sound waves.
DOT = 82
STROKE = 58
WAVES = [(180, 48, WHITE), (292, 48, MINT)]  # radius, half angle, colour


def background(size):
    # A diagonal gradient: interpolate a 2x2 image up to full size.
    middle = tuple((a + b) // 2 for a, b in zip(TOP, BOTTOM))
    seed = Image.new("RGB", (2, 2))
    seed.putdata([TOP, middle, middle, BOTTOM])
    big = seed.resize((size * 2, size * 2), Image.BILINEAR)
    return big.crop((size // 2, size // 2, size // 2 + size, size // 2 + size))


def full_icon():
    size = CANVAS * SCALE
    image = background(size)
    draw = ImageDraw.Draw(image)
    c = size / 2

    def circle(x, y, r, colour):
        draw.ellipse((x - r, y - r, x + r, y + r), fill=colour)

    circle(c, c, DOT * SCALE, WHITE)
    for radius, half, colour in WAVES:
        for middle in (0, 180):
            # Overlapping discs give an even stroke with round ends.
            steps = 400
            for i in range(steps + 1):
                a = math.radians(middle - half + 2 * half * i / steps)
                circle(
                    c + radius * SCALE * math.cos(a),
                    c + radius * SCALE * math.sin(a),
                    STROKE * SCALE / 2,
                    colour,
                )
    return image.resize((CANVAS, CANVAS), Image.LANCZOS)


def rounded(image, size, inset, radius):
    """For Android 7, which does not mask icons itself."""
    big = size * SCALE
    pad = round(big * inset)
    inner = big - 2 * pad
    mask = Image.new("L", (inner, inner), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, inner - 1, inner - 1), radius=inner * radius, fill=255
    )
    result = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    result.paste(image.resize((inner, inner), Image.LANCZOS), (pad, pad), mask)
    return result.resize((size, size), Image.LANCZOS)


def hex_colour(rgb):
    return "#FF%02X%02X%02X" % rgb


def foreground_vector():
    """The same drawing as an Android vector, inside the adaptive safe zone."""
    unit = 31 / (WAVES[-1][0] + STROKE / 2)  # dp per canvas unit
    c = 54

    def n(value):
        return f"{value:.2f}"

    dot = DOT * unit
    paths = [
        f'    <path\n        android:fillColor="{hex_colour(WHITE)}"\n'
        f'        android:pathData="M{n(c - dot)},{c}a{n(dot)},{n(dot)} 0 1,0 '
        f'{n(2 * dot)},0a{n(dot)},{n(dot)} 0 1,0 {n(-2 * dot)},0z" />'
    ]
    for radius, half, colour in WAVES:
        r = radius * unit
        arcs = ""
        for middle in (0, 180):
            start, end = (math.radians(middle + sign * half) for sign in (-1, 1))
            arcs += (
                f"M{n(c + r * math.cos(start))},{n(c + r * math.sin(start))}"
                f"A{n(r)},{n(r)} 0 0,1 "
                f"{n(c + r * math.cos(end))},{n(c + r * math.sin(end))}"
            )
        paths.append(
            f'    <path\n        android:strokeColor="{hex_colour(colour)}"\n'
            f'        android:strokeWidth="{n(STROKE * unit)}"\n'
            f'        android:strokeLineCap="round"\n'
            f'        android:pathData="{arcs}" />'
        )
    return (
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:width="108dp"\n    android:height="108dp"\n'
        '    android:viewportWidth="108"\n    android:viewportHeight="108">\n'
        + "\n".join(paths)
        + "\n</vector>\n"
    )


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def main():
    icon = full_icon()
    res = ROOT / "android/app/src/main/res"

    for density, size in {
        "mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192,
    }.items():
        rounded(icon, size, 0.04, 0.22).save(res / f"mipmap-{density}/ic_launcher.png")

    write(res / "drawable/ic_launcher_foreground.xml", foreground_vector())
    write(
        res / "drawable/ic_launcher_background.xml",
        '<shape xmlns:android="http://schemas.android.com/apk/res/android">\n'
        "    <gradient\n"
        '        android:angle="315"\n'
        f'        android:startColor="{hex_colour(TOP)}"\n'
        f'        android:endColor="{hex_colour(BOTTOM)}" />\n'
        "</shape>\n",
    )
    write(
        res / "mipmap-anydpi-v26/ic_launcher.xml",
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@drawable/ic_launcher_background" />\n'
        '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@drawable/ic_launcher_foreground" />\n'
        "</adaptive-icon>\n",
    )

    # iOS and watchOS round the corners themselves and reject transparency.
    for path in (ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png"):
        points, scale = path.stem.removeprefix("Icon-App-").split("@")
        size = round(float(points.split("x")[0]) * int(scale.rstrip("x")))
        icon.resize((size, size), Image.LANCZOS).save(path)
    icon.save(ROOT / "watch_app/AppIcon-1024.png")


if __name__ == "__main__":
    main()
