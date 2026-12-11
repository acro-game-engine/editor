#!/usr/bin/env python3
"""Draws the Stylized Human and Realistic Human examples' reference silhouettes (front and right
side, orthographic, filled, transparent background) from proportion charts, with only the
standard library.

    Scripts/make-human-reference.py ../samples/Projects/SampleGame/References/StylizedHuman
    Scripts/make-human-reference.py --realistic ../samples/Projects/SampleGame/References/RealisticHuman

(The references live in the samples repository, github.com/acro-game-engine/samples, here
checked out beside the editor's.)

--realistic draws an average adult man instead (see REALISTIC below): 1.75 m, about 7.5 heads,
after John Richer's average figure (Proko, "Human Proportions - Average Figure",
https://www.proko.com/course-lesson/human-proportions-average-figure/notes): one head down from
the chin to the nipples, another to the navel, another to the crotch, the pubis near half the
height, the knee about halfway between the hip joint and the soles (the thigh a little longer
than the shin). Arms in an A-pose, 45 degrees out, the elbow slightly bent.

Proportions (meters, 1.765 m to the top of the hair, about 6.5 heads): a stylized game
character, not an anatomical figure. They follow the usual stylization of the classic 8-head
academic figure (Andrew Loomis, "Figure Drawing for All It's Worth", 1943): fewer, larger heads,
so the head is ~0.27 m (1/6.5 of the height) instead of 1/8, eyes on the head's middle line,
shoulders about two head widths wide, the crotch near half the height, knees near a quarter,
elbows at the waist and wrists at the crotch when the arms hang. The arms are in an A-pose
(upper arm 40 degrees out from vertical, forearm 35) so the front silhouette reads.
The character faces -Z; the front view is seen from -Z (the character's left on the image's
right) and the right view from +X (its front on the image's right), as meshBuild.compare renders.
"""
import math
import os
import struct
import sys
import zlib

PIXELS_PER_METER = 400


def normalize(v):
    length = math.sqrt(sum(c * c for c in v))
    return tuple(c / length for c in v)


def add(a, b, s=1.0):
    return tuple(x + y * s for x, y in zip(a, b))


SHOULDER = (-0.16, 1.375, 0.0)
UPPER = normalize((-math.sin(math.radians(40)), -math.cos(math.radians(40)), 0.0))
ELBOW = add(SHOULDER, UPPER, 0.28)
LOWER = normalize((-math.sin(math.radians(35)), -math.cos(math.radians(35)), -0.08))
WRIST = add(ELBOW, LOWER, 0.25)
HAND_END = add(WRIST, LOWER, 0.17)

# 3D primitives, the character's left side (-x); those off the center are mirrored to +x.
# ("capsule", p0, p1, r0, r1): a round tapered capsule; ("ellipsoid", center, radii);
# ("box", center, half sizes); ("hand", wrist, end, half thickness, half width).
PRIMITIVES = [
    ("ellipsoid", (0, 1.625, 0.01), (0.108, 0.135, 0.12)),        # head
    ("ellipsoid", (0, 1.66, 0.025), (0.118, 0.105, 0.125)),       # hair
    ("ellipsoid", (0, 1.585, -0.105), (0.016, 0.02, 0.018)),      # nose
    ("ellipsoid", (-0.11, 1.592, 0.02), (0.018, 0.03, 0.022)),     # ear
    ("ellipsoid", (0, 0.86, 0.01), (0.16, 0.1, 0.11)),            # pelvis
    ("capsule", (0, 1.42, 0.01), (0, 1.52, 0.0), 0.05, 0.048),    # neck
    ("ellipsoid", (-0.165, 1.37, 0.0), (0.055, 0.05, 0.06)),      # shoulder
    ("capsule", SHOULDER, ELBOW, 0.047, 0.037),                   # upper arm
    ("capsule", ELBOW, WRIST, 0.039, 0.028),                      # forearm
    ("hand", WRIST, HAND_END, 0.02, 0.045),                       # mitten hand
    ("capsule", (-0.095, 0.86, 0.0), (-0.1, 0.47, -0.005), 0.085, 0.055),    # thigh
    ("capsule", (-0.103, 0.42, 0.015), (-0.106, 0.25, 0.015), 0.057, 0.05),  # calf
    ("capsule", (-0.1, 0.47, -0.005), (-0.11, 0.09, 0.0), 0.055, 0.035),     # shin
    ("ellipsoid", (-0.11, 0.05, -0.06), (0.055, 0.05, 0.13)),     # shoe
    ("box", (-0.11, 0.0125, -0.06), (0.055, 0.0125, 0.135)),      # sole
]

# Torso rings: y, half width (x), front (z, negative), back (z).
TORSO = [(0.80, 0.15, -0.09, 0.10), (0.92, 0.165, -0.10, 0.125), (1.02, 0.145, -0.095, 0.095),
         (1.13, 0.15, -0.10, 0.095), (1.24, 0.17, -0.12, 0.10), (1.33, 0.185, -0.105, 0.10),
         (1.385, 0.185, -0.09, 0.09), (1.42, 0.16, -0.07, 0.075), (1.45, 0.09, -0.05, 0.06),
         (1.46, 0.05, -0.04, 0.05)]


# The Realistic Human: an average adult man, 1.75 m to the top of the (short) hair, the skull's
# top at 1.743, the chin at 1.51 (head 0.233 m = 1/7.5 of the height). Chin -1 head: nipples
# (1.28); -2: navel (1.04); -3: crotch (0.81); pubis ~0.87 (half the height). Shoulder joint
# 1.43, upper arm 0.31 m (45 degrees out), forearm 0.255 m (40 degrees), hand 0.19 m. Hip joint
# 0.91, knee 0.48 (thigh 0.43 m, shin + ankle 0.405 m), ankle 0.08.
R_SHOULDER = (-0.178, 1.43, 0.005)
R_UPPER = normalize((-math.sin(math.radians(45)), -math.cos(math.radians(45)), 0.0))
R_ELBOW = add(R_SHOULDER, R_UPPER, 0.31)
R_LOWER = normalize((-math.sin(math.radians(40)), -math.cos(math.radians(40)), -0.12))
R_WRIST = add(R_ELBOW, R_LOWER, 0.255)
R_HAND_END = add(R_WRIST, R_LOWER, 0.19)

REALISTIC = [
    ("ellipsoid", (0, 1.653, 0.006), (0.077, 0.09, 0.1)),         # cranium (top 1.743)
    ("ellipsoid", (0, 1.567, -0.022), (0.061, 0.058, 0.077)),     # face and jaw (chin 1.509)
    ("ellipsoid", (0, 1.668, 0.012), (0.081, 0.082, 0.104)),      # short hair (top 1.75)
    ("ellipsoid", (0, 1.598, -0.103), (0.012, 0.026, 0.016)),     # nose
    ("ellipsoid", (-0.074, 1.61, 0.018), (0.012, 0.033, 0.02)),   # ear
    ("capsule", (0, 1.43, 0.018), (0, 1.54, 0.008), 0.058, 0.054),  # neck
    ("ellipsoid", (-0.188, 1.42, 0.004), (0.05, 0.062, 0.058)),   # deltoid
    ("capsule", R_SHOULDER, R_ELBOW, 0.047, 0.036),               # upper arm
    ("capsule", R_ELBOW, R_WRIST, 0.039, 0.027),                  # forearm
    ("hand", R_WRIST, R_HAND_END, 0.017, 0.044),                  # hand, palm toward the thigh
    ("ellipsoid", (-0.07, 0.9, 0.062), (0.075, 0.095, 0.07)),     # buttock
    ("capsule", (-0.093, 0.88, 0.008), (-0.098, 0.49, -0.004), 0.083, 0.054),   # thigh
    ("capsule", (-0.1, 0.4, 0.022), (-0.103, 0.22, 0.015), 0.056, 0.043),       # calf
    ("capsule", (-0.098, 0.48, -0.004), (-0.104, 0.09, 0.008), 0.05, 0.032),     # shin
    ("ellipsoid", (-0.106, 0.055, 0.0), (0.045, 0.055, 0.08)),    # shoe: heel and instep
    ("ellipsoid", (-0.106, 0.034, -0.12), (0.048, 0.034, 0.085)), # shoe: toe box
    ("box", (-0.106, 0.012, -0.062), (0.047, 0.012, 0.142)),      # sole (heel z 0.08, toe -0.204)
]

# Torso rings: y, half width (x), front (z, negative), back (z).
REALISTIC_TORSO = [(0.83, 0.16, -0.08, 0.095), (0.9, 0.176, -0.095, 0.118), (0.96, 0.17, -0.1, 0.11),
                   (1.04, 0.148, -0.104, 0.084), (1.1, 0.144, -0.104, 0.076), (1.18, 0.154, -0.11, 0.08),
                   (1.26, 0.165, -0.122, 0.096), (1.33, 0.17, -0.116, 0.1), (1.4, 0.176, -0.096, 0.094),
                   (1.45, 0.17, -0.07, 0.075), (1.48, 0.12, -0.042, 0.06), (1.505, 0.07, -0.032, 0.05)]

FIGURES = {"stylized": (PRIMITIVES, TORSO), "realistic": (REALISTIC, REALISTIC_TORSO)}


def project(p, view):
    # Front from -Z: image u grows toward -x. Right from +X: image u grows toward -z.
    return (-p[0], p[1]) if view == "front" else (-p[2], p[1])


def mirrored(prim):
    kind = prim[0]
    if kind in ("capsule", "hand"):
        return (kind, (-prim[1][0], prim[1][1], prim[1][2]), (-prim[2][0], prim[2][1], prim[2][2])) + prim[3:]
    return (kind, (-prim[1][0], prim[1][1], prim[1][2]), prim[2])


def shapes(view, figure):
    out = []
    primitives, torso = FIGURES[figure]
    for prim in primitives:
        kind = prim[0]
        copies = [prim] + ([mirrored(prim)] if abs(prim[1][0]) > 1e-6 else [])
        for c in copies:
            if kind in ("ellipsoid", "box"):
                (u, v) = project(c[1], view)
                r = c[2]
                out.append(("ellipse" if kind == "ellipsoid" else "rect", u, v, r[0] if view == "front" else r[2], r[1]))
            elif kind == "capsule":
                out.append(("capsule", project(c[1], view), project(c[2], view), c[3], c[4]))
            else:
                # The palm faces the thigh: thin seen from the front, wide from the side.
                r = c[3] if view == "front" else c[4]
                end = add(c[2], normalize(tuple(b - a for a, b in zip(c[1], c[2]))), -r * 0.85)
                out.append(("capsule", project(c[1], view), project(end, view), r, r * 0.85))
    for a, b in zip(torso, torso[1:]):
        if view == "front":
            poly = [(-a[1], a[0]), (a[1], a[0]), (b[1], b[0]), (-b[1], b[0])]
        else:
            poly = [(-a[2], a[0]), (-a[3], a[0]), (-b[3], b[0]), (-b[2], b[0])]
        out.append(("poly", poly))
    return out


def inside(shape, x, y):
    kind = shape[0]
    if kind == "ellipse":
        _, u, v, rx, ry = shape
        return ((x - u) / rx) ** 2 + ((y - v) / ry) ** 2 <= 1
    if kind == "rect":
        _, u, v, rx, ry = shape
        return abs(x - u) <= rx and abs(y - v) <= ry
    if kind == "capsule":
        _, (ax, ay), (bx, by), r0, r1 = shape
        dx, dy = bx - ax, by - ay
        length2 = dx * dx + dy * dy
        t = 0 if length2 == 0 else max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / length2))
        px, py = ax + dx * t, ay + dy * t
        return (x - px) ** 2 + (y - py) ** 2 <= (r0 + (r1 - r0) * t) ** 2
    poly = shape[1]
    result = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            result = not result
        j = i
    return result


def bounds(shape):
    kind = shape[0]
    if kind in ("ellipse", "rect"):
        _, u, v, rx, ry = shape
        return u - rx, v - ry, u + rx, v + ry
    if kind == "capsule":
        _, (ax, ay), (bx, by), r0, r1 = shape
        r = max(r0, r1)
        return min(ax, bx) - r, min(ay, by) - r, max(ax, bx) + r, max(ay, by) + r
    xs = [p[0] for p in shape[1]]
    ys = [p[1] for p in shape[1]]
    return min(xs), min(ys), max(xs), max(ys)


def render(view, path, color, figure="stylized"):
    items = shapes(view, figure)
    boxes = [bounds(s) for s in items]
    margin = 0.05
    x0 = min(b[0] for b in boxes) - margin
    y0 = min(b[1] for b in boxes) - margin
    x1 = max(b[2] for b in boxes) + margin
    y1 = max(b[3] for b in boxes) + margin
    width = int(math.ceil((x1 - x0) * PIXELS_PER_METER))
    height = int(math.ceil((y1 - y0) * PIXELS_PER_METER))
    samples = ((0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75))
    rows = []
    for row in range(height):
        line = bytearray([0])
        for col in range(width):
            hits = 0
            for (sx, sy) in samples:
                x = x0 + (col + sx) / PIXELS_PER_METER
                y = y1 - (row + sy) / PIXELS_PER_METER
                for s, b in zip(items, boxes):
                    if b[0] <= x <= b[2] and b[1] <= y <= b[3] and inside(s, x, y):
                        hits += 1
                        break
            line += bytes((color[0], color[1], color[2], hits * 255 // 4))
        rows.append(bytes(line))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)
    print(f"{path}: {width}x{height} px, subject {x1 - x0 - 2 * margin:.3f} x {y1 - y0 - 2 * margin:.3f} m")


if __name__ == "__main__":
    args = sys.argv[1:]
    figure = "realistic" if "--realistic" in args else "stylized"
    args = [a for a in args if a != "--realistic"]
    folder = args[0] if args else "."
    os.makedirs(folder, exist_ok=True)
    render("front", os.path.join(folder, "front.png"), (40, 44, 52), figure)
    render("right", os.path.join(folder, "right.png"), (40, 44, 52), figure)
