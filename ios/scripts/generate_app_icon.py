#!/usr/bin/env python3
"""Generate the Piks app icons for iOS: three icon sets per color, each with a light, dark and tinted 1024 px version.

The Auto set follows the Home Screen. The Light and Dark sets name the same icon for both modes, so iOS never makes
its own dark version of it.

The mark comes from Android's ic_piks_mark.xml and the colors from PiksAppIcons.swift, so neither is repeated here.
"""
import json
import math
import pathlib
import re
import xml.etree.ElementTree as ET

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
ASSETS_DIR = ROOT / "Piks" / "Resources" / "Assets.xcassets"
COLORS = ROOT / "Packages" / "PiksCore" / "Sources" / "PiksCore" / "Models" / "PiksAppIcons.swift"
ANDROID_RES = ROOT.parent / "android" / "app" / "src" / "main" / "res"
MARK = ANDROID_RES / "drawable" / "ic_piks_mark.xml"
MARK_PATHS = ANDROID_RES / "values" / "piks_mark.xml"

SIZE = 1024
SUPERSAMPLING = 4
# The icon was designed on a 120 x 120 canvas; the mark's own 96 x 96 box sits here in it
DESIGN_SIZE = 120.0
MARK_ORIGIN = (14.9, 13.5)

WHITE = 0xFFFFFF
INK = 0x1E2030
# iOS recolors the tinted version by brightness, so it is the same gray for every color
TINTED_GROUND = 0x222222
INFO = {"author": "xcode", "version": 1}

Point = tuple[float, float]
# Color of the ground and of the mark on it
Look = tuple[int, int]


def flatten(path_data: str) -> list[Point]:
    """Points along one path. Knows the commands ic_piks_mark.xml uses: M, L, C, Q, Z and relative circle arcs."""
    tokens = re.findall(r"[A-Za-z]|-?\d*\.?\d+", path_data)
    points: list[Point] = []
    command = ""
    i = 0

    def take(count: int) -> list[float]:
        nonlocal i
        values = [float(v) for v in tokens[i:i + count]]
        i += count
        return values

    while i < len(tokens):
        if tokens[i].isalpha():
            command = tokens[i]
            i += 1
        if command in "ML":
            x, y = take(2)
            points.append((x, y))
        elif command in "CQ":
            values = take(6 if command == "C" else 4)
            curve = [points[-1], *zip(values[::2], values[1::2])]
            points.extend(bezier(curve, step / 64) for step in range(1, 65))
        elif command == "a":
            radius, _, _, _, _, dx, dy = take(7)
            # Only used for the sun: two half circles, drawn here as one full circle
            if (dx, dy) == (2 * radius, 0):
                x, y = points.pop()
                return circle((x + radius, y), radius)
            raise ValueError(f"Unsupported arc in {path_data}")
        elif command == "Z":
            points.append(points[0])
        else:
            raise ValueError(f"Unsupported command {command} in {path_data}")
    return points


def bezier(curve: list[Point], t: float) -> Point:
    while len(curve) > 1:
        curve = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(curve, curve[1:])]
    return curve[0]


def circle(center: Point, radius: float) -> list[Point]:
    return [
        (center[0] + radius * math.cos(math.tau * k / 256), center[1] + radius * math.sin(math.tau * k / 256))
        for k in range(256)
    ]


def draw_mask() -> Image.Image:
    """The mark as a 1024 px coverage mask, already in its place on the icon."""
    dim = SIZE * SUPERSAMPLING
    unit = dim / DESIGN_SIZE
    mask = Image.new("L", (dim, dim), 0)
    draw = ImageDraw.Draw(mask)
    android = "{http://schemas.android.com/apk/res/android}"
    path_data = {f"@string/{s.get('name')}": s.text or "" for s in ET.parse(MARK_PATHS).getroot().iter("string")}

    for path in ET.parse(MARK).getroot().iter("path"):
        points = [
            ((x + MARK_ORIGIN[0]) * unit, (y + MARK_ORIGIN[1]) * unit)
            for x, y in flatten(path_data[path.get(f"{android}pathData", "")])
        ]
        if path.get(f"{android}fillColor"):
            draw.polygon(points, fill=255)
        radius = float(path.get(f"{android}strokeWidth", "0")) * unit / 2
        if radius:
            # Round caps and joins: a disc on every point, a band between each pair
            for (x0, y0), (x1, y1) in zip(points, points[1:]):
                length = ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5
                if length:
                    nx, ny = (y1 - y0) / length * radius, (x0 - x1) / length * radius
                    draw.polygon([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)], fill=255)
            for x, y in points:
                draw.ellipse([x - radius, y - radius, x + radius, y + radius], fill=255)
    return mask.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def rgb(color: int) -> tuple[int, int, int]:
    return (color >> 16) & 0xFF, (color >> 8) & 0xFF, color & 0xFF


def write_json(path: pathlib.Path, content: dict) -> None:
    path.write_text(json.dumps(content, indent=2) + "\n", encoding="utf-8", newline="\n")


def main() -> None:
    colors_source = COLORS.read_text(encoding="utf-8")
    icons = re.findall(
        r'PiksAppIcon\(id: "(\w+)", name: "[^"]+", lightGround: 0x(\w{6}), darkGround: 0x(\w{6})\)',
        colors_source,
    )
    if not icons:
        raise SystemExit(f"No icon colors found in {COLORS}")
    theme_match = re.search(
        r"standardChoice\s*=\s*PiksAppIconChoice\(icon:\s*standard,\s*theme:\s*\.(\w+)\)",
        colors_source,
    )
    standard_theme = theme_match.group(1) if theme_match else "auto"
    mask = draw_mask()
    write_json(ASSETS_DIR / "Contents.json", {"info": INFO})

    tinted = (TINTED_GROUND, WHITE)
    for index, (color, light_ground, dark_ground) in enumerate(icons):
        light = (int(light_ground, 16), WHITE)
        dark = (int(dark_ground, 16), INK)
        # The names PiksAppIconChoice expects; the default color and theme use the app's own AppIcon
        name = f"AppIcon{color.capitalize()}"
        write_icon_set("AppIcon" if index == 0 and standard_theme == "auto" else name, mask, light, dark, tinted)
        write_icon_set("AppIcon" if index == 0 and standard_theme == "light" else f"{name}Light", mask, light, light, tinted)
        write_icon_set("AppIcon" if index == 0 and standard_theme == "dark" else f"{name}Dark", mask, dark, dark, tinted)


def write_icon_set(name: str, mask: Image.Image, light: Look, dark: Look, tinted: Look) -> None:
    folder = ASSETS_DIR / f"{name}.appiconset"
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    for suffix, appearance, (ground, mark) in (("", None, light), ("-Dark", "dark", dark), ("-Tinted", "tinted", tinted)):
        image = Image.new("RGB", (SIZE, SIZE), rgb(ground))
        image.paste(rgb(mark), (0, 0), mask)
        filename = f"{name}{suffix}.png"
        image.save(folder / filename, format="PNG", optimize=True)
        entry = {"filename": filename, "idiom": "universal", "platform": "ios", "size": f"{SIZE}x{SIZE}"}
        if appearance:
            entry["appearances"] = [{"appearance": "luminosity", "value": appearance}]
        images.append(entry)
    write_json(folder / "Contents.json", {"images": images, "info": INFO})
    print(f"Generated {folder}")


if __name__ == "__main__":
    main()
