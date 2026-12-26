"""Draws the geometry captured by capture.luau as contact sheets.

This is a geometry preview, not a Roblox render: flat-shaded boxes, wedges and beams seen
from a gameplay-style camera behind the caster, plus an overhead view. It exists to review
silhouettes, staging, timing and pet visibility. Lighting, bloom, materials and particles
only show in Studio.

usage: python3 render_frames.py <captureDir> <outDir> [--gray]
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

W, H = 360, 270


def rot_from(cf):
    x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf
    return (x, y, z), ((r00, r01, r02), (r10, r11, r12), (r20, r21, r22))


def mul(m, v):
    return tuple(m[i][0] * v[0] + m[i][1] * v[1] + m[i][2] * v[2] for i in range(3))


def corners(cf, size, shape):
    pos, m = rot_from(cf)
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    if shape == "Wedge":
        # Roblox wedge: full bottom and back (+Z) faces, slope from top-back to bottom-front.
        local = [(-hx, -hy, -hz), (hx, -hy, -hz), (-hx, -hy, hz), (hx, -hy, hz), (-hx, hy, hz), (hx, hy, hz)]
    elif shape == "CornerWedge":
        local = [(-hx, -hy, -hz), (hx, -hy, -hz), (-hx, -hy, hz), (hx, -hy, hz), (hx, hy, -hz)]
    elif shape == "Ball":
        local = []
        for i in range(12):
            a = i / 12 * math.tau
            for b in (-0.7, 0, 0.7):
                local.append((math.cos(a) * hx * math.cos(b), math.sin(b) * hy, math.sin(a) * hz * math.cos(b)))
    elif shape == "Cylinder":
        local = []
        for i in range(10):
            a = i / 10 * math.tau
            for sx in (-hx, hx):
                local.append((sx, math.cos(a) * hy, math.sin(a) * hz))
    else:
        local = [(sx, sy, sz) for sx in (-hx, hx) for sy in (-hy, hy) for sz in (-hz, hz)]
    out = []
    for v in local:
        w = mul(m, v)
        out.append((pos[0] + w[0], pos[1] + w[1], pos[2] + w[2]))
    return out


def hull(points):
    pts = sorted(set(points))
    if len(pts) <= 2:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


class Cam:
    def __init__(self, eye, look, fov=60, ortho=None):
        self.eye = eye
        f = [look[i] - eye[i] for i in range(3)]
        n = math.sqrt(sum(c * c for c in f))
        self.f = [c / n for c in f]
        up = (0, 1, 0) if abs(self.f[1]) < 0.95 else (0, 0, -1)
        r = [self.f[1] * up[2] - self.f[2] * up[1], self.f[2] * up[0] - self.f[0] * up[2], self.f[0] * up[1] - self.f[1] * up[0]]
        rn = math.sqrt(sum(c * c for c in r))
        self.r = [c / rn for c in r]
        self.u = [self.r[1] * self.f[2] - self.r[2] * self.f[1], self.r[2] * self.f[0] - self.r[0] * self.f[2], self.r[0] * self.f[1] - self.r[1] * self.f[0]]
        self.k = (H / 2) / math.tan(math.radians(fov) / 2)
        self.ortho = ortho

    def proj(self, p):
        d = [p[i] - self.eye[i] for i in range(3)]
        z = sum(d[i] * self.f[i] for i in range(3))
        x = sum(d[i] * self.r[i] for i in range(3))
        y = sum(d[i] * self.u[i] for i in range(3))
        if self.ortho:
            return (W / 2 + x * self.ortho, H / 2 - y * self.ortho), z
        if z < 0.2:
            return None, z
        return (W / 2 + x / z * self.k, H / 2 - y / z * self.k), z


def to_gray(c):
    g = 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]
    return (g, g, g)


def draw_frame(frame, cam, gray, label):
    img = Image.new("RGB", (W, H), (150, 196, 120) if not gray else (165, 165, 165))
    over = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    items = []
    # Ground grid for depth.
    for gx in range(-20, 21, 4):
        a, _ = cam.proj((gx, 0, -20))
        b, _ = cam.proj((gx, 0, 20))
        if a and b:
            items.append((1e9, "line", [a, b], (110, 160, 90, 255) if not gray else (140, 140, 140, 255), 1))
    for gz in range(-20, 21, 4):
        a, _ = cam.proj((-20, 0, gz))
        b, _ = cam.proj((20, 0, gz))
        if a and b:
            items.append((1e9, "line", [a, b], (110, 160, 90, 255) if not gray else (140, 140, 140, 255), 1))

    def box(cf, size, shape, color, alpha):
        pts, zs = [], []
        for c in corners(cf, size, shape):
            p, z = cam.proj(c)
            if p is None:
                return
            pts.append(p)
            zs.append(z)
        h = hull(pts)
        if len(h) >= 3:
            col = to_gray(color) if gray else color
            items.append((sum(zs) / len(zs), "poly", h, tuple(int(255 * v) for v in col) + (int(255 * alpha),), 0))

    box(frame["pet"]["cf"], frame["pet"]["size"], "Block", (0.85, 0.62, 0.35), 1.0)
    box(frame["caster"]["cf"], frame["caster"]["size"], "Block", (0.3, 0.45, 0.85), 1.0)
    for p in frame["parts"]:
        box(p["cf"], p["size"], p["shape"], p["color"], max(0.08, min(1, p["alpha"])))
    for b in frame["beams"]:
        pts = []
        z = 0
        for i in range(13):
            t = i / 12
            u = 1 - t
            q = [u**3 * b["p"][0][k] + 3 * u * u * t * b["p"][1][k] + 3 * u * t * t * b["p"][2][k] + t**3 * b["p"][3][k] for k in range(3)]
            p, zz = cam.proj(q)
            if p:
                pts.append(p)
                z += zz
        if len(pts) >= 2:
            col = to_gray(b["color"]) if gray else b["color"]
            width = max(1, int((b["w"][0] + b["w"][1]) / 2 * (cam.k / max(z / len(pts), 1) if not cam.ortho else cam.ortho)))
            items.append((z / len(pts), "line", pts, tuple(int(255 * v) for v in col) + (int(255 * b["alpha"]),), width))
    items.sort(key=lambda it: -it[0])
    for _, kind, pts, col, width in items:
        if kind == "poly":
            d.polygon(pts, fill=col, outline=(0, 0, 0, min(col[3], 90)))
        else:
            d.line(pts, fill=col, width=width)
    img.paste(over, (0, 0), over)
    t = ImageDraw.Draw(img)
    t.rectangle([0, 0, W, 16], fill=(20, 20, 30))
    t.text((4, 2), label, fill=(240, 240, 240))
    return img


def main():
    src, out = sys.argv[1], sys.argv[2]
    gray = "--gray" in sys.argv
    os.makedirs(out, exist_ok=True)
    for name in sorted(os.listdir(src)):
        if not name.endswith(".json"):
            continue
        data = json.load(open(os.path.join(src, name)))
        frames = data["frames"]
        if not frames:
            continue
        caster = frames[0]["caster"]["cf"][:3]
        pet = frames[0]["pet"]["cf"][:3]
        # Gameplay camera: behind and above the caster's right shoulder, looking at the pet.
        eye = (caster[0] + 3.5, caster[1] + 4.5, caster[2] + 9)
        look = (pet[0] * 0.75 + caster[0] * 0.25, 2.2, pet[2] * 0.75 + caster[2] * 0.25)
        cam_play = Cam(eye, look, fov=62)
        # Close camera on the creature for contact / resolve.
        cam_close = Cam((pet[0] + 4, 5.5, pet[2] + 10), (pet[0], 2.4, pet[2]), fov=55)
        cam_top = Cam((pet[0] + 0.01, 30, pet[2] + 0.01), (pet[0], 0, pet[2]), fov=40)
        cols = len(frames)
        sheet = Image.new("RGB", (W * cols, H * 3 + 24), (12, 12, 18))
        for i, fr in enumerate(frames):
            lbl = f"{fr['label']}  p={fr['progress']:.2f} tier={fr['tier']}"
            sheet.paste(draw_frame(fr, cam_play, gray, lbl), (i * W, 24))
            sheet.paste(draw_frame(fr, cam_close, gray, "close"), (i * W, 24 + H))
            sheet.paste(draw_frame(fr, cam_top, gray, "overhead"), (i * W, 24 + 2 * H))
        t = ImageDraw.Draw(sheet)
        t.text((6, 5), f"{data['name']} ({data['school']})  empower={data['beats']}  outcome={data['outcome']}  -  geometry preview, not a Roblox render", fill=(255, 255, 255))
        sheet.save(os.path.join(out, name.replace(".json", ".png")))
    print("rendered", out)


if __name__ == "__main__":
    main()
