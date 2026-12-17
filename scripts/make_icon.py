"""Render the Tape NFT app icon from the collection's official cover art.

The App Store wants a 1024 × 1024 opaque PNG with no rounded corners; the system adds
the mask. We crop the square cover, warm the contrast a little and add a soft vignette
so the mark still reads at 40 px on the Home Screen.

    python3 scripts/make_icon.py [source.jpg]
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
SRC = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "downloads" / "tapecode_genesis_cover.jpg"
OUT = ROOT / "Resources" / "AppIcon-1024.png"
PREVIEW = ROOT / "Resources" / "AppIcon-preview-256.png"
WEB = ROOT / "docs" / "icon.png"


def main() -> None:
    if not SRC.exists():
        raise SystemExit(f"source art not found: {SRC}")

    src = Image.open(SRC).convert("RGB")
    width, height = src.size
    side = min(width, height)
    left = (width - side) // 2
    top = (height - side) // 2
    icon = src.crop((left, top, left + side, top + side)).resize((1024, 1024), Image.LANCZOS)

    veil = Image.new("L", (1024, 1024), 0)
    ImageDraw.Draw(veil).ellipse((-160, -200, 1184, 1080), fill=90)
    veil = veil.filter(ImageFilter.GaussianBlur(160))
    dark = Image.new("RGB", (1024, 1024), (12, 10, 18))
    icon = Image.composite(icon, Image.blend(icon, dark, 0.55), veil)

    icon = ImageEnhance.Contrast(icon).enhance(1.06)
    icon = ImageEnhance.Color(icon).enhance(1.05)

    OUT.parent.mkdir(parents=True, exist_ok=True)
    icon.save(OUT)
    icon.resize((256, 256), Image.LANCZOS).save(PREVIEW)
    if WEB.parent.exists():
        icon.resize((512, 512), Image.LANCZOS).save(WEB)
    print(f"wrote {OUT}")


if __name__ == "__main__":
    main()
