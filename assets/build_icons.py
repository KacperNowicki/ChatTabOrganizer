"""Renders the logo SVGs to the PNG and TGA files the addon and CurseForge use.

    python assets/build_icons.py

Needs Pillow and Chrome or Edge (headless, to render the SVGs).
"""

import os
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
TEXTURES = ROOT / "ChatTabsOrganizer" / "Media" / "Textures"
RENDER = 1024

BROWSERS = [
    os.environ.get("CHROME_PATH"),
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/usr/bin/google-chrome",
    "/usr/bin/chromium",
]


def browser():
    for path in BROWSERS:
        if path and Path(path).exists():
            return path
    raise SystemExit("No Chrome or Edge found. Set CHROME_PATH.")


def render(svg: Path, work: Path) -> Image.Image:
    """Renders an SVG at RENDER x RENDER with a transparent background."""
    page = work / (svg.stem + ".html")
    page.write_text(
        "<style>html,body{margin:0;background:transparent}img{display:block}</style>"
        f'<img src="{svg.as_uri()}" width="{RENDER}" height="{RENDER}">',
        encoding="utf8",
    )
    out = work / (svg.stem + ".png")
    subprocess.run(
        [
            browser(), "--headless=new", "--disable-gpu", "--hide-scrollbars",
            "--force-device-scale-factor=1", "--default-background-color=00000000",
            f"--user-data-dir={work / 'profile'}", "--allow-file-access-from-files",
            f"--window-size={RENDER},{RENDER}", f"--screenshot={out}", page.as_uri(),
        ],
        check=True, capture_output=True,
    )
    return Image.open(out).convert("RGBA")


def sized(image: Image.Image, size: int) -> Image.Image:
    return image.resize((size, size), Image.LANCZOS)


def main():
    work = Path(tempfile.mkdtemp(prefix="ctabs-icons-"))
    try:
        logo = render(ASSETS / "chat-tabs-organizer-logo.svg", work)
        minimap = render(ASSETS / "chat-tabs-organizer-minimap.svg", work)

        # CurseForge project avatar and README.
        sized(logo, 400).save(ASSETS / "chat-tabs-organizer-logo-400.png")
        # In game. WoW wants power-of-two textures; 128 stays sharp at 64 px on large UI scales.
        sized(logo, 128).save(TEXTURES / "logo.tga", rle=False)
        sized(minimap, 64).save(TEXTURES / "logo-minimap.tga", rle=False)
        for name in ("chat-tabs-organizer-logo-400.png",):
            print("saved", ASSETS / name)
        print("saved", TEXTURES / "logo.tga")
        print("saved", TEXTURES / "logo-minimap.tga")
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
