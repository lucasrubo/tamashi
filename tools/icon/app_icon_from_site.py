"""Ícones do app (.ico e PNGs de assets/icon) iguais ao favicon do site.

A logo é a Tama de site/public/icon.png (gerada pelo make_icon.py): a alma
inteira, transparente, sem o quadrado escuro, em todos os tamanhos (como o
navegador faz com o favicon; recortar o coração deixava um quadrado visível).

Uso: python tools/icon/app_icon_from_site.py
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BG = (0x0E, 0x0E, 0x12)

art = Image.open(ROOT / "site" / "public" / "icon.png").convert("RGBA")

images = [art.resize((s, s), Image.LANCZOS) for s in (256, 128, 64, 48, 32, 24, 16)]
icon_dir = ROOT / "assets" / "icon"
images[0].save(icon_dir / "tamashi.ico", format="ICO", sizes=[im.size for im in images], append_images=images[1:])
art.save(icon_dir / "tamashi-256.png", optimize=True)
art.resize((64, 64), Image.LANCZOS).save(icon_dir / "tamashi-small.png", optimize=True)

# Instalador: a mesma logo sobre o fundo escuro do assistente.
small = Image.new("RGBA", (55, 58), BG + (255,))
small.alpha_composite(art.resize((50, 50), Image.LANCZOS), (2, 4))
small.convert("RGB").save(ROOT / "installer" / "wizard-small.bmp", format="BMP")
