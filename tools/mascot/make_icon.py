"""Gera assets/icon/tamashi.ico a partir de um quadro da Tama-chan.

Tamanhos grandes mostram a Alma inteira; os pequenos (32 px para baixo)
recortam só o corpo, para o rosto aparecer. O brilho se apaga em círculo
antes da borda, para não sobrar um quadrado.

Uso: python tools/mascot/make_icon.py <quadro.png> <saida.ico>
"""
import math
import sys

from PIL import Image, ImageChops

src_path, out_path = sys.argv[1], sys.argv[2]
src = Image.open(src_path).convert("RGBA")


def square_crop(img, box_of_interest, pad):
    l, t, r, b = box_of_interest
    cx, cy = (l + r) / 2, (t + b) / 2
    side = int(max(r - l, b - t) + 2 * pad)
    out = Image.new("RGBA", (side, side))
    out.paste(img.crop((int(cx - side / 2), int(cy - side / 2), int(cx + side / 2), int(cy + side / 2))), (0, 0))
    return out


def radial_fade(img, inner=0.72):
    w, h = img.size
    mask = Image.new("L", (w, h))
    px = mask.load()
    for y in range(h):
        for x in range(w):
            d = math.hypot((x + 0.5) / w - 0.5, (y + 0.5) / h - 0.5) / 0.5
            t = min(1.0, max(0.0, (1.0 - d) / (1.0 - inner)))
            px[x, y] = round(255 * t * t * (3 - 2 * t))
    r, g, b, a = img.split()
    # Halo bem fraco some de vez (no fundo claro vira só uma mancha).
    a = a.point(lambda v: 0 if v < 24 else v)
    return Image.merge("RGBA", (r, g, b, ImageChops.multiply(a, mask)))


solid = src.getchannel("A").point(lambda a: 255 if a > 90 else 0)
figure = solid.getbbox()                     # corpo + chama
l, t, r, b = figure
body = (l, t + int((b - t) * 0.45), r, b)    # metade de baixo: corpo e rosto

large = radial_fade(square_crop(src, figure, 14).resize((256, 256), Image.LANCZOS))
small = radial_fade(square_crop(src, body, 6).resize((64, 64), Image.LANCZOS), inner=0.8)

images = [large.resize((s, s), Image.LANCZOS) for s in (256, 128, 64, 48)]
images += [small.resize((s, s), Image.LANCZOS) for s in (32, 24, 16)]
images[0].save(out_path, format="ICO", sizes=[im.size for im in images], append_images=images[1:])
large.save(out_path.replace(".ico", "-256.png"))
small.save(out_path.replace(".ico", "-small.png"))
