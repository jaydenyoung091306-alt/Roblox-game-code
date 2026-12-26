import sys, glob
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
names = sys.argv[3:]
fs = [f for f in sorted(glob.glob(src + '/*.png')) if any(n.lower() in f.lower() for n in names)]
rows = []
for f in fs:
    im = Image.open(f)
    r = im.crop((0, 0, im.width, 24 + 270 * 2))
    rows.append(r.resize((r.width * 2 // 3, r.height * 2 // 3)))
W = max(r.width for r in rows); H = sum(r.height for r in rows)
o = Image.new('RGB', (W, H)); y = 0
for r in rows:
    o.paste(r, (0, y)); y += r.height
o.save(out)
