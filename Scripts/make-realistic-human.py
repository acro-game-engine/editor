#!/usr/bin/env python3
"""Builds the Mesh Builder's Realistic Human example (a .meshbuild JSON) from subdivision cages,
with only the standard library.

    Scripts/make-realistic-human.py > human.meshbuild
    Scripts/make-realistic-human.py --swift   # the JSON as the Swift literal in MeshBuildExamples+Cage.swift

How the cages are made: each body piece is described as a signed distance field (smooth unions of
ellipsoids and tapered capsules: skull, jaw, cheekbones, brow ridge, nose, lips; ribcage, pecs,
shoulder blades, pelvis, buttocks; thigh, knee, calf ...). A grid of rays from an axis inside the
piece finds the surface, and the hit points become the cage's points, joined by quads row to row.
The grid's rows and columns are placed on the features (a row on the brow, the lid margins, the
nose tip, the nostrils, the lip lines; a column on the nose wing, the eye corners, the mouth
corner), the rings round the eyes and mouth are pulled into ellipses so the loops run round them,
and the cage points are then moved so the limit surface (not the cage) passes through the hit
points (a few rounds of inverse Catmull-Clark: p += target - limit(p)).

Proportions: an average adult man, 1.75 m to the top of the hair, 7.5 heads (John Richer's
average figure, https://www.proko.com/course-lesson/human-proportions-average-figure/notes);
the face: eyes halfway down the head, one eye width between the eyes, hairline / brow / nose
base / chin a third apart (https://courses.cs.washington.edu/courses/cse458/23au/content/projects/project2).
Reference silhouettes: Projects/SampleGame/References/RealisticHuman in the samples repository (Scripts/make-human-reference.py --realistic).
"""
import json
import math
import sys
import textwrap

# ---------------------------------------------------------------- vectors


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mul(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def length(a):
    return math.sqrt(dot(a, a))


def norm(a):
    n = length(a)
    return (a[0] / n, a[1] / n, a[2] / n) if n > 0 else a


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def mix(a, b, t):
    return a + (b - a) * t


def clamp(x, lo, hi):
    return lo if x < lo else hi if x > hi else x


def smoothstep(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)

# ---------------------------------------------------------------- distance fields


def ellipsoid(c, r):
    def f(p):
        q = ((p[0] - c[0]) / r[0], (p[1] - c[1]) / r[1], (p[2] - c[2]) / r[2])
        k0 = length(q)
        k1 = length((q[0] / r[0], q[1] / r[1], q[2] / r[2]))
        return k0 * (k0 - 1.0) / k1 if k1 > 0 else -min(r)
    return f


def capsule(a, b, ra, rb):
    ab = sub(b, a)
    l2 = dot(ab, ab)

    def f(p):
        t = clamp(dot(sub(p, a), ab) / l2, 0.0, 1.0)
        return length(sub(p, add(a, mul(ab, t)))) - (ra + (rb - ra) * t)
    return f


def smin(a, b, k):
    if k <= 0:
        return min(a, b)
    h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return mix(b, a, h) - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def union(k, *fs):
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            d = smin(d, g(p), k)
        return d
    return f


def mirrored(f):
    """f made symmetric about x = 0 (f describes the +x side)."""
    return lambda p: f((abs(p[0]), p[1], p[2]))


def raycast(sdf, origin, direction, tmax=0.4, step=0.0015):
    """The first point leaving the inside (sdf < 0) along the ray, or None."""
    d0 = sdf(origin)
    if d0 >= 0:
        raise ValueError(f"ray origin {origin} is outside ({d0:.4f})")
    t0, t = 0.0, step
    while t <= tmax:
        if sdf(add(origin, mul(direction, t))) >= 0:
            lo, hi = t0, t
            for _ in range(30):
                m = 0.5 * (lo + hi)
                if sdf(add(origin, mul(direction, m))) >= 0:
                    hi = m
                else:
                    lo = m
            return add(origin, mul(direction, 0.5 * (lo + hi)))
        t0 = t
        t += step
    return None

# ---------------------------------------------------------------- cages


class Cage:
    def __init__(self):
        self.points = []
        self.faces = []
        self.creases = []
        self.fixed = set()  # points the limit fit leaves alone

    def point(self, p):
        self.points.append(tuple(p))
        return len(self.points) - 1

    def quad(self, a, b, c, d):
        self.faces.append([a, b, c, d])

    def json_points(self):
        return [[round(c, 4) + 0.0 for c in p] for p in self.points]


def limit_positions(points, faces, seam_axis=None):
    """Catmull-Clark limit positions of the cage's points (Halstead et al. masks: interior points
    (n^2 v + 4 sum e + sum f) / (n (n + 5)) with face centroids for f in non-quads; boundary
    points (e1 + 4 v + e2) / 6). With seam_axis 0, points with x = 0 are interior points of the
    welded mirror (their mirrored neighbors are counted)."""
    n = len(points)
    nbr = [set() for _ in range(n)]
    vfaces = [[] for _ in range(n)]
    edge_count = {}
    for fi, f in enumerate(faces):
        for k, v in enumerate(f):
            w = f[(k + 1) % len(f)]
            nbr[v].add(w)
            nbr[w].add(v)
            vfaces[v].append(fi)
            key = (min(v, w), max(v, w))
            edge_count[key] = edge_count.get(key, 0) + 1
    boundary = [False] * n
    bnbr = [[] for _ in range(n)]
    for (a, b), c in edge_count.items():
        if c == 1:
            on_seam = seam_axis is not None and abs(points[a][0]) < 1e-7 and abs(points[b][0]) < 1e-7
            if on_seam:
                continue
            boundary[a] = boundary[b] = True
            bnbr[a].append(b)
            bnbr[b].append(a)

    def mirror(p):
        return (-p[0], p[1], p[2])

    out = []
    for i, v in enumerate(points):
        if not vfaces[i]:
            out.append(v)
            continue
        if boundary[i]:
            if len(bnbr[i]) == 2:
                e1, e2 = points[bnbr[i][0]], points[bnbr[i][1]]
                out.append(mul(add(add(e1, e2), mul(v, 4)), 1 / 6))
            else:
                out.append(v)
            continue
        es = [points[j] for j in nbr[i]]
        fs = []
        for fi in vfaces[i]:
            f = faces[fi]
            if len(f) == 4:
                k = f.index(i)
                fs.append(points[f[(k + 2) % 4]])
            else:
                c = (0.0, 0.0, 0.0)
                for j in f:
                    c = add(c, points[j])
                fs.append(mul(c, 1 / len(f)))
        if seam_axis is not None and abs(v[0]) < 1e-7:
            es = es + [mirror(e) for e in es if abs(e[0]) > 1e-7]
            fs = fs + [mirror(f) for f in fs]
        nv = len(es)
        s = mul(v, nv * nv)
        for e in es:
            s = add(s, mul(e, 4))
        for f in fs:
            s = add(s, f)
        out.append(mul(s, 1 / (nv * (nv + 5))))
    return out


def fit_limit(cage, rounds=6, rate=0.8, seam=True, weight=None, smooth=1):
    """Moves the cage points so their limit positions land on where the points started. The
    corrections are smoothed over neighbors `smooth` times (so the fit doesn't amplify ripples)
    and scaled by weight(point) (0..1)."""
    target = list(cage.points)
    pts = list(cage.points)
    nbr = [set() for _ in pts]
    for f in cage.faces:
        for k, v in enumerate(f):
            w = f[(k + 1) % len(f)]
            nbr[v].add(w)
            nbr[w].add(v)
    wts = [weight(p) if weight else 1.0 for p in pts]
    for _ in range(rounds):
        lim = limit_positions(pts, cage.faces, 0 if seam else None)
        delta = [sub(target[i], lim[i]) for i in range(len(pts))]
        for _ in range(smooth):
            sm = []
            for i, d in enumerate(delta):
                if not nbr[i]:
                    sm.append(d)
                    continue
                acc = (0.0, 0.0, 0.0)
                for j in nbr[i]:
                    acc = add(acc, delta[j])
                sm.append(lerp(d, mul(acc, 1 / len(nbr[i])), 0.5))
            delta = sm
        new = []
        for i, p in enumerate(pts):
            if i in cage.fixed:
                new.append(p)
                continue
            q = add(p, mul(delta[i], rate * wts[i]))
            if seam and abs(p[0]) < 1e-7:
                q = (0.0, q[1], q[2])
            elif seam and q[0] < 0.0004:
                q = (0.0004, q[1], q[2])
            new.append(q)
        pts = new
    cage.points = pts


def grid_cage(cage, grid, holes=(), close_pole=None):
    """Quads between grid rows (lists of point indices, column 0 the front seam). `holes`:
    (row, col) cells left out. `close_pole`: a point joined to row 0 by triangles."""
    rows = len(grid)
    if close_pole is not None:
        top = grid[0]
        for c in range(len(top) - 1):
            cage.faces.append([close_pole, top[c + 1], top[c]])
    for r in range(rows - 1):
        a, b = grid[r], grid[r + 1]
        for c in range(len(a) - 1):
            if (r, c) in holes:
                continue
            cage.quad(a[c], a[c + 1], b[c + 1], b[c])

def cap_half_disc(cage, ring, center, project, b=7):
    """Closes a half ring of 2b + a + 1 points (front seam, round the side, back seam; seam points
    on x = 0) with an a x b quad grid instead of a pole: Coons-blended directions from `center`,
    each placed by project(direction)."""
    a = len(ring) - 1 - 2 * b
    dirs = [norm(sub(cage.points[i], center)) for i in ring]
    F = [dirs[j] for j in range(b + 1)]
    E = [dirs[b + i] for i in range(a + 1)]
    B = [dirs[len(ring) - 1 - j] for j in range(b + 1)]

    def S(u):
        return norm(lerp(dirs[0], dirs[-1], u))
    grid = [[None] * (b + 1) for _ in range(a + 1)]
    for j in range(b + 1):
        grid[0][j] = ring[j]
        grid[a][j] = ring[len(ring) - 1 - j]
    for i in range(a + 1):
        grid[i][b] = ring[b + i]
    p00, pa0, p0b, pab = dirs[0], dirs[-1], dirs[b], dirs[b + a]
    for i in range(1, a):
        for j in range(0, b):
            u, v = i / a, j / b
            c = add(add(mul(S(u), 1 - v), mul(E[i], v)), add(mul(F[j], 1 - u), mul(B[j], u)))
            c = sub(c, add(add(mul(p00, (1 - u) * (1 - v)), mul(pa0, u * (1 - v))), add(mul(p0b, (1 - u) * v), mul(pab, u * v))))
            d = norm(c)
            if j == 0:
                d = norm((0.0, d[1], d[2]))
            q = project(d)
            if j == 0:
                q = (0.0, q[1], q[2])
            grid[i][j] = cage.point(q)
    for i in range(a):
        for j in range(b):
            cage.quad(grid[i][j + 1], grid[i][j], grid[i + 1][j], grid[i + 1][j + 1])

# ---------------------------------------------------------------- the head


def spline(table, x):
    """Piecewise cubic Hermite through (x, values...) rows (x ascending), clamped at the ends."""
    xs = [r[0] for r in table]
    if x <= xs[0]:
        return list(table[0][1:])
    if x >= xs[-1]:
        return list(table[-1][1:])
    i = 0
    while xs[i + 1] < x:
        i += 1
    x0, x1 = xs[i], xs[i + 1]
    t = (x - x0) / (x1 - x0)
    h00, h10, h01, h11 = 2 * t ** 3 - 3 * t ** 2 + 1, t ** 3 - 2 * t ** 2 + t, -2 * t ** 3 + 3 * t ** 2, t ** 3 - t ** 2
    out = []
    for k in range(1, len(table[0])):
        def slope(j):
            if j == 0:
                return (table[1][k] - table[0][k]) / (xs[1] - xs[0])
            if j == len(xs) - 1:
                return (table[j][k] - table[j - 1][k]) / (xs[j] - xs[j - 1])
            return (table[j + 1][k] - table[j - 1][k]) / (xs[j + 1] - xs[j - 1])
        y0, y1 = table[i][k], table[i + 1][k]
        out.append(h00 * y0 + h10 * (x1 - x0) * slope(i) + h01 * y1 + h11 * (x1 - x0) * slope(i + 1))
    return out


def section_field(table, top=None):
    """An implicit swept from horizontal sections: at height y the half section (x >= 0) runs from
    the front (x 0, z zf) out to its widest (x w at z zw) and back to (0, zb), each half a
    superellipse of exponent nf (front) / nb (back). `top` (y0, y1, zc): above y0 the sections
    shrink like a dome to the point (0, y1, zc). Roughly meters near the surface."""
    def f(p):
        x, y, z = abs(p[0]), p[1], p[2]
        lo, hi = table[0][0], (top[1] if top else table[-1][0])
        if y < lo or y > hi:
            return 0.05 + max(lo - y, y - hi)
        if top and y > top[0]:
            zf, w, zw, zb, nf, nb = spline(table, top[0])
            t = (y - top[0]) / (top[1] - top[0])
            s = math.sqrt(max(1 - t * t, 0.0))
            zc = top[2]
            zf, zb, w, zw = zc + (zf - zc) * s, zc + (zb - zc) * s, w * s, zc + (zw - zc) * s
            if s < 1e-4:
                return 0.01
        else:
            zf, w, zw, zb, nf, nb = spline(table, y)
        # The depth in front of and behind the widest point blends over a wide band, so the two
        # halves meet without a curvature step (a step showed as a strap from the ear to the jaw).
        df, db = zw - zf, zb - zw
        k = smoothstep(zw - 0.8 * df, zw + 0.8 * db, z)
        depth = mix(df, db, k)
        n = mix(nf, nb, k)
        dz = abs(z - zw) / depth
        rho = ((x / w) ** n + dz ** n) ** (1 / n)
        return (rho - 1) * min(w, depth)
    return f


def bump(c, r, amount):
    """A smooth Gaussian bump (amount > 0 adds, < 0 hollows) of radii r about c, +x side and mirror."""
    def g(p):
        q = ((abs(p[0]) - c[0]) / r[0], (p[1] - c[1]) / r[1], (p[2] - c[2]) / r[2])
        e = dot(q, q)
        return amount * math.exp(-e) if e < 12 else 0.0
    return g


def ridge(a, b, r, amount):
    """A Gaussian ridge of radius r along the segment a-b (+x side and mirror)."""
    ab = sub(b, a)
    l2 = dot(ab, ab)

    def g(p):
        q = (abs(p[0]), p[1], p[2])
        t = clamp(dot(sub(q, a), ab) / l2, 0.0, 1.0)
        d = sub(q, add(a, mul(ab, t)))
        e = dot(d, d) / (r * r)
        return amount * math.exp(-e) if e < 12 else 0.0
    return g


EYE_C = (0.0318, 1.6225, -0.0718)     # eyeball center (the +x side's eye)
EYE_R = 0.0120
LID_R = EYE_R + 0.0019

# Head sections, y: front z at x = 0 (no nose or lips), half width, z where widest, back z, exponents.
HEAD_TABLE = [
    (1.5050, -0.074, 0.020, -0.040, 0.022, 2.0, 2.0),
    (1.5125, -0.0895, 0.038, -0.026, 0.036, 2.05, 2.05),
    (1.5230, -0.0975, 0.0485, -0.014, 0.046, 2.15, 2.15),
    (1.5327, -0.0955, 0.0545, -0.004, 0.054, 2.2, 2.2),
    (1.5463, -0.0985, 0.0585, 0.006, 0.062, 2.25, 2.25),
    (1.560, -0.1012, 0.0620, 0.008, 0.073, 2.3, 2.3),
    (1.575, -0.0975, 0.0657, 0.010, 0.085, 2.35, 2.35),
    (1.590, -0.0935, 0.0690, 0.012, 0.095, 2.4, 2.4),
    (1.610, -0.0905, 0.0702, 0.015, 0.101, 2.4, 2.4),
    (1.630, -0.0895, 0.0726, 0.013, 0.104, 2.45, 2.45),
    (1.645, -0.0925, 0.0743, 0.012, 0.1055, 2.45, 2.45),
    (1.660, -0.0905, 0.0750, 0.011, 0.105, 2.4, 2.4),
]
HEAD_TOP = (1.655, 1.743, 0.010)


def head_base():
    sections = section_field(HEAD_TABLE, HEAD_TOP)
    neck = capsule((0, 1.36, 0.024), (0, 1.585, 0.02), 0.0575, 0.0525)
    # The sternocleidomastoid from behind the ear (under the skull, behind the jaw) to the sternum.
    scm = capsule((0.044, 1.555, 0.052), (0.016, 1.43, -0.03), 0.0085, 0.0075)
    # Under the chin: fills the corner between the jaw's underside and the throat a little.
    submental = ellipsoid((0, 1.503, -0.05), (0.03, 0.012, 0.026))

    def f(p):
        q = (abs(p[0]), p[1], p[2])
        d = smin(sections(p), neck(p), 0.028)
        d = smin(d, submental(p), 0.014)
        return smin(d, scm(q), 0.02)
    return f


def head_sdf():
    base = head_base()
    bumps = [
        ridge((0.010, 1.6445, -0.091), (0.045, 1.6475, -0.075), 0.0075, 0.0028),  # brow ridge
        bump((0.046, 1.598, -0.06), (0.026, 0.022, 0.024), 0.0016),              # cheekbone: one broad convex plane
        bump((0.067, 1.652, -0.036), (0.014, 0.018, 0.018), -0.0012),             # temple
        bump((0.042, 1.57, -0.064), (0.028, 0.032, 0.028), 0.0026),               # cheek fullness (broad)
        bump((0.05, 1.54, 0.012), (0.018, 0.018, 0.02), 0.0016),                  # jaw angle: a soft corner
        bump((0.0, 1.5225, -0.0935), (0.016, 0.0105, 0.012), 0.0042),             # chin, forward under the lip
        ridge((0.0, 1.5305, -0.092), (0.014, 1.531, -0.089), 0.0045, -0.0018),    # under the lower lip
        ridge((0.0185, 1.582, -0.092), (0.0285, 1.5545, -0.088), 0.005, -0.0008),  # nasolabial fold
        bump((0.0266, 1.5502, -0.0895), (0.003, 0.0032, 0.004), -0.0016),        # mouth corner (the fold)
        ridge((0.0, 1.5735, -0.0985), (0.0, 1.5625, -0.1012), 0.0032, -0.0007),   # philtrum groove
        ridge((0.0055, 1.5735, -0.098), (0.0055, 1.5625, -0.1005), 0.0026, 0.0006),  # philtrum columns
    ]
    socket = ellipsoid((0.0325, 1.6255, -0.0815), (0.0175, 0.0122, 0.0115))
    lids = ellipsoid(EYE_C, (LID_R, LID_R, LID_R))
    bridge = capsule((0, 1.6345, -0.0895), (0, 1.5935, -0.1100), 0.005, 0.0066)
    nose_side = capsule((0.003, 1.628, -0.0866), (0.0085, 1.5885, -0.0985), 0.0042, 0.0058)
    tip = ellipsoid((0, 1.5895, -0.1078), (0.0092, 0.0082, 0.0084))
    septum = capsule((0, 1.63, -0.087), (0, 1.586, -0.1), 0.0062, 0.0066)
    ala = ellipsoid((0.0138, 1.5838, -0.0968), (0.0066, 0.0069, 0.0079))

    def upper_lip(p):  # forward bulge of the upper lip's red, tapering to the corners
        x = abs(p[0])
        if x > 0.026 or p[2] > -0.07:
            return 0.0
        a = 0.0042 * (1 - (x / 0.026) ** 2) ** 0.8
        yc = 1.5562 - 0.0012 * (x / 0.026) ** 2
        return a * math.exp(-((p[1] - yc) / 0.0042) ** 2)

    def lower_lip(p):
        x = abs(p[0])
        if x > 0.0245 or p[2] > -0.07:
            return 0.0
        a = 0.0048 * (1 - (x / 0.0245) ** 2) ** 0.7
        yc = 1.5432 + 0.0022 * (x / 0.0245) ** 2
        return a * math.exp(-((p[1] - yc) / 0.0048) ** 2)

    def f(p):
        q = (abs(p[0]), p[1], p[2])
        d = base(p)
        for g in bumps:
            d -= g(p)
        d -= 0.55 * (upper_lip(p) + lower_lip(p))
        d = smax(d, -socket(q), 0.0055)
        d = smin(d, lids(q), 0.003)
        nose = smin(bridge(p), nose_side(q), 0.009)
        nose = smin(nose, tip(p), 0.0045)
        nose = smin(nose, septum(p), 0.004)
        nose = smin(nose, ala(q), 0.0026)
        d = smin(d, nose, 0.012)
        return d
    return f


def lip_cage(stations, protrude):
    """A welded half lip (x >= 0): rings of an egg-shaped section along the mouth from the middle
    (a ring on x = 0) to the corner, sunk into the face so only the red bulges out; the vermilion
    border is where it meets the skin. stations: (x, center y, vertical radius)."""
    base = head_base()
    cage = Cage()
    rings = []
    m = 10
    xmax = stations[-1][0]
    for (x, yc, ry) in stations:
        hit = raycast(base, (0.0, yc, -0.05), norm((x, 0.0, -0.06)))
        nrm = gradient(base, hit)
        nrm = norm((nrm[0], 0.0, nrm[2]))
        p = protrude * max(0.0, 1 - (x / xmax) ** 2) ** 0.6
        rz = max(ry * 0.95, 0.0009)
        c = add(hit, mul(nrm, p - rz))
        if x == 0.0:
            c = (0.0, c[1], c[2])
            nrm = (0.0, 0.0, -1.0)
        up = (0.0, 1.0, 0.0)
        ring = []
        for k in range(m):
            a = 2 * math.pi * k / m
            q = add(c, add(mul(nrm, rz * math.cos(a)), mul(up, ry * math.sin(a))))
            if x == 0.0:
                q = (0.0, q[1], q[2])
            ring.append(cage.point(q))
        rings.append(ring)
    ring_cage(cage, rings, False, True)
    if orient_check_half(cage) < 0:
        cage.faces = [list(reversed(f)) for f in cage.faces]
    return cage


UPPER_LIP = [(0.0, 1.5548, 0.0050), (0.005, 1.5553, 0.0049), (0.01, 1.5549, 0.0044), (0.015, 1.5540, 0.0036),
             (0.0195, 1.5529, 0.0026), (0.0232, 1.5518, 0.0016), (0.0258, 1.5509, 0.0008)]
LOWER_LIP = [(0.0, 1.5456, 0.0053), (0.0055, 1.5458, 0.0051), (0.011, 1.5465, 0.0045), (0.016, 1.5480, 0.0035),
             (0.0205, 1.5498, 0.0024), (0.0242, 1.5518, 0.0011)]


def gradient(f, p, h=0.0005):
    return norm(((f(add(p, (h, 0, 0))) - f(sub(p, (h, 0, 0)))),
                 (f(add(p, (0, h, 0))) - f(sub(p, (0, h, 0)))),
                 (f(add(p, (0, 0, h))) - f(sub(p, (0, 0, h))))))


def shoot(sdf, base, p0, depth=0.018):
    """The point of sdf straight out from p0 (on the base surface) along the base's normal."""
    n = gradient(base, p0)
    if p0[0] == 0.0:
        n = (0.0, n[1], n[2])
        n = norm(n)
    hit = raycast(sdf, sub(p0, mul(n, depth)), n, tmax=0.06, step=0.0008)
    return hit if hit else p0


# Columns: degrees round the vertical axis from the front (0) to the back (180).
HEAD_COLS = [0, 2.5, 5, 7.5, 10, 12.5, 15.5, 18.5, 22, 25.5, 29, 33, 38, 44, 51, 59, 68, 78, 90, 106, 124, 143, 162, 180]
CRANIUM_C = (1.652, 0.009)


def head_rows():
    """Each row: (front origin (y, z), front elevation, back origin, back elevation)."""
    rows = []
    for phi in (76, 63, 51, 40, 30):
        rows.append(((CRANIUM_C, phi), (CRANIUM_C, phi)))
    for y in (1.684, 1.669, 1.656, 1.6455, 1.6365, 1.628, 1.616, 1.6065, 1.5975, 1.589, 1.5855, 1.5815, 1.578, 1.5745,
              1.5665, 1.5600, 1.5535, 1.5470, 1.5405, 1.5345, 1.5285, 1.5235, 1.5160):
        rows.append((((y, 0.0), 0), ((y, 0.0), 0)))
    rows.append((((1.540, -0.02), -50), ((1.50, 0.02), 0)))
    rows.append((((1.525, -0.02), -62), ((1.487, 0.02), 0)))
    for y in (1.458, 1.44, 1.42, 1.40):
        rows.append((((y, 0.0), 0), ((y, 0.02), 0)))
    return rows


# Rows under the nose tip: their heights -> the elevation (degrees) of rays from inside the nose.
NOSE_C = (0.0, 1.5965, -0.0975)
NOSE_UNDERSIDE = {1.589: -12.0, 1.5855: -34.0, 1.5815: -54.0, 1.578: -70.0, 1.5745: -84.0}
# The nostrils: cage points on the nose's underside pushed up and back into a pocket.
NOSTRIL_PUSH = [(16, 2, (0.0, 0.0028, 0.0012)), (16, 3, (-0.0004, 0.0026, 0.0012))]
EYE_ROWS = (10, 11)     # the eye hole between these rows (1.628 and 1.616)
EYE_COLS = (5, 10)      # and these columns (12.5 and 29 degrees)


RELAX_ROUNDS = 6


def relax_grid(grid, keep, rounds=6, lam=0.5, mu=-0.53):
    """Taubin smoothing of a grid of points (rows x columns, column 0 and the last on x = 0): each
    round moves every free point toward the mean of its 4 neighbors by lam, then away by mu."""
    rows, cols = len(grid), len(grid[0])

    def step(f):
        new = [list(r) for r in grid]
        for r in range(rows):
            for c in range(cols):
                if (r, c) in keep:
                    continue
                nb = []
                if r > 0:
                    nb.append(grid[r - 1][c])
                if r < rows - 1:
                    nb.append(grid[r + 1][c])
                if c > 0:
                    nb.append(grid[r][c - 1])
                elif True:  # the seam: the mirrored neighbor
                    q = grid[r][1]
                    nb.append((-q[0], q[1], q[2]))
                if c < cols - 1:
                    nb.append(grid[r][c + 1])
                else:
                    q = grid[r][cols - 2]
                    nb.append((-q[0], q[1], q[2]))
                m = mul(reduce_add(nb), 1.0 / len(nb))
                p = add(grid[r][c], mul(sub(m, grid[r][c]), f))
                if c == 0 or c == cols - 1:
                    p = (0.0, p[1], p[2])
                new[r][c] = p
        for r in range(rows):
            grid[r] = new[r]

    for _ in range(rounds):
        step(lam)
        step(mu)


def eye_border(t, upper):
    """A point of the lid margin: t 0 inner corner .. 1 outer corner, on the lid sphere."""
    inner = (0.0172, 1.6205)
    outer = (0.0462, 1.6238)
    x = mix(inner[0], outer[0], t)
    yb = mix(inner[1], outer[1], t)
    if upper:  # the upper lid's arc peaks a little toward the inner side
        y = yb + 0.0007 + 0.0061 * math.sin(math.pi * (t ** 0.85))
    else:
        y = yb - 0.0007 - 0.0044 * math.sin(math.pi * t) ** 0.9
    dx, dy = x - EYE_C[0], y - EYE_C[1]
    dz = math.sqrt(max(LID_R ** 2 - dx * dx - dy * dy, 1e-8))
    return (x, y, EYE_C[2] - dz)


def head_cage():
    sdf = head_sdf()
    base = head_base()
    rows = head_rows()
    cage = Cage()
    grid = []
    for r, (front, back) in enumerate(rows):
        line = []
        for c, theta in enumerate(HEAD_COLS):
            th = math.radians(theta)
            w = (1 - math.cos(th)) / 2
            (fy, fz), fphi = front
            (by, bz), bphi = back
            oy, oz = mix(fy, by, w), mix(fz, bz, w)
            phi = math.radians(mix(fphi, bphi, w))
            d = (math.sin(th) * math.cos(phi), math.sin(phi), -math.cos(th) * math.cos(phi))
            seam = c == 0 or c == len(HEAD_COLS) - 1
            if seam:
                d = (0.0, d[1], d[2])
            p0 = raycast(base, (0.0, oy, oz), norm(d))
            if p0 is None:
                raise ValueError(f"head ray {r},{c} missed")
            if seam:
                p0 = (0.0, p0[1], p0[2])
            p = shoot(sdf, base, p0)
            # Under the nose tip, rays fan down from inside the nose so the rows spread over its
            # underside (the columella, nostrils and wings) instead of bunching at the tip.
            y_row = front[0][0]
            if y_row in NOSE_UNDERSIDE and theta < 20.0:
                el = math.radians(NOSE_UNDERSIDE[y_row])
                ta = math.radians(min(theta * 4.0, 75.0))
                dn = (math.sin(ta), math.cos(ta) * math.sin(el), -math.cos(ta) * math.cos(el))
                hit = raycast(sdf, NOSE_C, norm(dn), tmax=0.05, step=0.0004)
                wgt = smoothstep(19.0, 9.0, theta)
                if hit:
                    p = lerp(p, hit, wgt)
            if seam:
                p = (0.0, p[1], p[2])
            line.append(p)
        grid.append(line)
    # Lid margins: the eye hole's border on the lid sphere, as an almond.
    (r0, r1), (c0, c1) = EYE_ROWS, EYE_COLS
    n = c1 - c0
    for k in range(n + 1):
        t = k / n
        grid[r0][c0 + k] = eye_border(t, True)
        grid[r1][c0 + k] = eye_border(t, False)
    # The rings round the margin pulled toward a wider almond (loops round the eye), on the face.
    for k in range(n + 1):
        t = k / n
        up, lo = eye_border(t, True), eye_border(t, False)
        mid_y = 0.5 * (up[1] + lo[1])
        # (row, margin, spread, pull toward it, lift, sink: the upper lid's crease and the tear trough)
        for row, src, scale, pull, lift, sink in ((r0 - 1, up, 1.9, 0.75, 0.0014, 0.0), (r1 + 1, lo, 1.9, 0.7, -0.0006, 0.0),
                                                  (r0 - 2, up, 2.75, 0.4, 0.0, 0.0011), (r1 + 2, lo, 2.9, 0.3, 0.0, 0.0004)):
            g = grid[row][c0 + k]
            ty = mid_y + (src[1] - mid_y) * scale + lift
            pull_x = pull * 0.8 if row in (r0 - 1, r1 + 1) else 0.0   # the outer rings keep their columns
            # The inner corner's column (beside the nose) is pulled less, so no crease runs down the nose.
            corner = 0.45 if k == 0 else 1.0
            want = (mix(g[0], src[0], pull_x * corner), mix(g[1], ty, pull * corner), g[2])
            p0 = raycast(base, (0.0, want[1], 0.0), norm((want[0], 0.0, want[2])))
            p = shoot(sdf, base, p0)
            if sink:
                fade = math.sin(math.pi * t) ** 0.7
                p = sub(p, mul(gradient(sdf, p), sink * fade))
            grid[row][c0 + k] = p

    # Relax: Taubin smoothing (shrink-free Laplacian) over the grid, so single points that the rays
    # put a little off (streaks under the eye, ripples in the cheek) settle into their neighbors.
    # The lid margins and the rows next to the nose tip's underside stay put.
    keep = {(r0, c) for c in range(c0, c1 + 1)} | {(r1, c) for c in range(c0, c1 + 1)}
    relax_grid(grid, keep, rounds=RELAX_ROUNDS)
    for (r, c, push) in NOSTRIL_PUSH:
        grid[r][c] = add(grid[r][c], push)
    index = [[cage.point(p) for p in line] for line in grid]
    holes = {(r0, c) for c in range(c0, c1)}
    # The crown (under the hair) closes with a pole; the hair's shell gets a quad-grid cap.
    center = (0.0, CRANIUM_C[0], CRANIUM_C[1])
    pole = cage.point(shoot(sdf, base, raycast(base, center, (0.0, 1.0, 0.0))))
    grid_cage(cage, index, holes, close_pole=pole)
    # Eye: the lid margin turns in behind itself, into the eyeball.
    loop = [index[r0][c] for c in range(c0, c1 + 1)] + [index[r1][c] for c in range(c1, c0 - 1, -1)]
    inner = []
    for i in loop:
        p = cage.points[i]
        d = norm(sub(p, EYE_C))
        q = add(EYE_C, mul(d, EYE_R - 0.0022))
        inner.append(cage.point(q))
    m = len(loop)
    for k in range(m):
        a, b = loop[k], loop[(k + 1) % m]
        cage.quad(a, b, inner[(k + 1) % m], inner[k])
    cage.grid = index
    return cage


def oellipsoid(c, axes, r):
    """An ellipsoid with radii r along the unit axes (a1, a2, a3)."""
    def f(p):
        d = sub(p, c)
        q = (dot(d, axes[0]) / r[0], dot(d, axes[1]) / r[1], dot(d, axes[2]) / r[2])
        k0 = length(q)
        k1 = length((q[0] / r[0], q[1] / r[1], q[2] / r[2]))
        return k0 * (k0 - 1.0) / k1 if k1 > 0 else -min(r)
    return f


def obox(c, axes, half, r):
    """A box with rounded edges (radius r) of half sizes `half` along the unit axes."""
    def f(p):
        d = sub(p, c)
        q = [abs(dot(d, axes[k])) - half[k] for k in range(3)]
        out = length((max(q[0], 0.0), max(q[1], 0.0), max(q[2], 0.0)))
        return out + min(max(q[0], q[1], q[2]), 0.0) - r
    return f


def frame(d, hint=(0.0, 0.0, -1.0)):
    """Two unit vectors perpendicular to d (u toward hint)."""
    d = norm(d)
    u = sub(hint, mul(d, dot(hint, d)))
    if length(u) < 1e-6:
        u = sub((1.0, 0.0, 0.0), mul(d, d[0]))
    u = norm(u)
    v = cross(d, u)
    return u, v


def ring_cage(cage, rings, cap_start=True, cap_end=True, start_point=None, end_point=None):
    """Quads between closed rings (lists of point indices, all the same length, each running
    counter-clockwise seen from the end the rings advance toward); n-gon or fan caps."""
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            cage.quad(a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])
    if cap_start:
        if start_point is not None:
            for k in range(n):
                cage.faces.append([start_point, rings[0][(k + 1) % n], rings[0][k]])
        else:
            cage.faces.append(list(reversed(rings[0])))
    if cap_end:
        if end_point is not None:
            for k in range(n):
                cage.faces.append([end_point, rings[-1][k], rings[-1][(k + 1) % n]])
        else:
            cage.faces.append(list(rings[-1]))


def tube(sdf, centers, around, hint=(0.0, 0.0, -1.0), cage=None, caps=(True, True), tips=(None, None), radius_hint=0.2):
    """A tube cage round a path: at each center a ring of rays perpendicular to the path, `around`
    angles (degrees from the hint direction, toward u x d...), hits on sdf. tips: extra points
    (pole) for fan caps."""
    cage = cage or Cage()
    rings = []
    for i, c in enumerate(centers):
        if i == 0:
            d = sub(centers[1], centers[0])
        elif i == len(centers) - 1:
            d = sub(centers[-1], centers[-2])
        else:
            d = sub(centers[i + 1], centers[i - 1])
        u, v = frame(d, hint)
        ring = []
        for a in around:
            ar = math.radians(a)
            dirn = add(mul(u, math.cos(ar)), mul(v, math.sin(ar)))
            hit = raycast(sdf, c, dirn, tmax=radius_hint, step=0.001)
            if hit is None:
                raise ValueError(f"tube ray missed at {c} angle {a}")
            ring.append(cage.point(hit))
        rings.append(ring)
    sp = cage.point(tips[0]) if tips[0] else None
    ep = cage.point(tips[1]) if tips[1] else None
    ring_cage(cage, rings, caps[0], caps[1], sp, ep)
    cage.rings = rings
    return cage


def flip_x(cage):
    """The cage mirrored to the other side (x negated, faces reversed)."""
    out = Cage()
    out.points = [(-p[0], p[1], p[2]) for p in cage.points]
    out.faces = [list(reversed(f)) for f in cage.faces]
    out.creases = cage.creases
    return out


def orient_check(cage):
    """Sum of signed volume (positive: faces wind outward)."""
    vol = 0.0
    for f in cage.faces:
        p0 = cage.points[f[0]]
        for k in range(1, len(f) - 1):
            vol += dot(p0, cross(cage.points[f[k]], cage.points[f[k + 1]])) / 6
    return vol

# ---------------------------------------------------------------- eyes, ears, brows, hair


def eye_parts():
    ex, ey, ez = -EYE_C[0], EYE_C[1], EYE_C[2]
    lash = []
    for k in range(9):
        t = 0.04 + 0.92 * k / 8
        p = eye_border(t, True)
        d = norm(sub(p, EYE_C))
        q = add(p, mul(d, 0.0004))
        lash.append([round(-q[0], 5), round(q[1] + 0.0002, 5), round(q[2], 5)])
    return [
        # One sphere per eye with the eye look: the engine's eye shading draws the iris (refracted under a
        # wet cornea, with a pupil and a darker limbal ring), the veined sclera and the glint.
        {"name": "Eye Left", "shape": "sphere", "parent": "Head", "position": [ex, ey, ez], "size": [2 * EYE_R] * 3,
         "mirror": "x", "segments": 40, "look": "eye", "eye": {"iris": IRIS, "pupilSize": 0.38}},
        {"name": "Lashes Left", "shape": "sweep", "parent": "Head", "mirror": "x", "path": lash, "radius": 0.0006,
         "radii": [0.4, 0.8, 1, 1, 1, 1, 1, 0.9, 0.5], "color": [0.07, 0.05, 0.04], "roughness": 0.7},
    ]


def ear_cage():
    """The +x ear: concentric rings in the ear's plane from the rim to the concha, raised into
    the helix rim, scapha, antihelix and concha, with a back that sinks into the head."""
    # Outline (u forward = -z, v up), the ear's attachment near the tragus at the origin.
    outline = [(0.004, 0.010), (-0.001, 0.025), (-0.010, 0.0325), (-0.019, 0.0305), (-0.0255, 0.022),
               (-0.0285, 0.009), (-0.0265, -0.005), (-0.021, -0.017), (-0.014, -0.0275), (-0.006, -0.029),
               (-0.0005, -0.022), (0.002, -0.012), (0.0065, -0.004), (0.006, 0.003)]
    n = len(outline)
    cu, cv = -0.009, 0.002   # concha center
    # (scale toward the center, height out of the head, a slight lift)
    front_rings = [(1.0, 0.0075), (0.88, 0.0108), (0.72, 0.0074), (0.56, 0.0090), (0.42, 0.0052), (0.26, 0.0012)]
    back_rings = [(1.03, 0.0045), (0.86, 0.0012), (0.6, -0.003)]
    origin = (0.0705, 1.611, 0.012)
    tilt = math.radians(18)   # the top leans back
    flare = math.radians(3)   # the back edge stands off the head (more casts a long shadow on the cheek)
    cage = Cage()

    def place(u, v, h):
        # Rotate the outline so the top leans back, then out of the head plane (+x) by h, more at the back.
        ur = u * math.cos(tilt) - v * math.sin(tilt)
        vr = u * math.sin(tilt) + v * math.cos(tilt)
        out = h + max(0.0, -ur) * math.tan(flare)
        if h < 0.003:
            out = h + max(0.0, -ur) * math.tan(flare) * (h / 0.003 if h > 0 else 0.0)
        return (origin[0] + out, origin[1] + vr, origin[2] - ur)

    rings = []
    for s, h in reversed(back_rings):
        rings.append([cage.point(place(cu + (u - cu) * s, cv + (v - cv) * s, h)) for (u, v) in outline])
    for s, h in front_rings:
        hh = h
        rings.append([cage.point(place(cu + (u - cu) * s, cv + (v - cv) * s, hh)) for (u, v) in outline])
    # Concha floor.
    floor = cage.point(place(cu, cv, -0.0005))
    back = cage.point(place(cu, cv, -0.0045))
    # Rings run back (inside the head) to front; each runs round the outline.
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            cage.quad(a[k], b[k], b[(k + 1) % n], a[(k + 1) % n])
    for k in range(n):
        cage.faces.append([floor, rings[-1][(k + 1) % n], rings[-1][k]])
        cage.faces.append([back, rings[0][k], rings[0][(k + 1) % n]])
    if orient_check(cage) < 0:
        cage.faces = [list(reversed(f)) for f in cage.faces]
    return cage


HAIR_COLS = [9.0 * k for k in range(21)]   # even, so the crown's quad-grid cap is balanced
HAIRLINE = [  # (degrees round from the front, elevation of the hairline seen from the cranium center)
    (0, 30.5), (14, 31.5), (26, 34), (38, 29), (50, 17), (62, 8), (72, -4), (80, -14), (88, -6), (100, 2),
    (112, -8), (126, -22), (142, -30), (160, -35), (180, -37)]


def hair_cage():
    base = head_base()
    cage = Cage()
    cols = HAIR_COLS
    nrows = 9
    rows = []
    center = (0.0, CRANIUM_C[0], CRANIUM_C[1])
    first = []

    def place(d, k, theta, phi, t, last, col=0):
        p = raycast(base, center, d)
        nrm = gradient(base, p)
        th = math.radians(theta)
        # Thickness: fuller on top, short at the sides and nape, thin at the hairline.
        top = smoothstep(-0.3, 0.9, math.sin(phi))
        thick = mix(0.0045, 0.0098, top) * (1.0 + 0.3 * math.cos(th) * top)
        edge = smoothstep(1.0, 0.72, t)
        thick *= mix(0.25, 1.0, edge)
        # Clumps: a low-frequency ripple, and grooves between strands of clumps along the
        # columns (which run from the crown to the hairline, the way the hair is combed).
        thick += 0.0022 * edge * top * math.sin(theta * 0.21 + k * 1.7) * math.sin(k * 2.3 + theta * 0.05)
        if 0 < col < len(HAIR_COLS) - 1:
            thick += 0.0011 * edge * (1 if col % 2 else -1) * smoothstep(0.1, 0.35, t)
        # A little lift at the front, combed up and back.
        thick += 0.004 * math.exp(-(theta / 35.0) ** 2) * math.exp(-((t - 0.7) / 0.2) ** 2)
        if t >= 1.0:
            thick = 0.0012
        if last:
            thick = -0.0045
        return add(p, mul(nrm, thick))

    for k in range(2, nrows + 2):
        line = []
        for c, theta in enumerate(cols):
            phi_h = spline([(t, e) for t, e in HAIRLINE], theta)[0]
            t = k / nrows
            last = k == nrows + 1
            if last:
                t = 1.0
            phi = math.radians(mix(90.0, phi_h, t ** 0.9))
            th = math.radians(theta)
            d = (math.sin(th) * math.cos(phi), math.sin(phi), -math.cos(th) * math.cos(phi))
            if c == 0 or c == len(cols) - 1:
                d = (0.0, d[1], d[2])
            q = place(norm(d), k, theta, phi, t, last, c)
            if c == 0 or c == len(cols) - 1:
                q = (0.0, q[1], q[2])
            line.append(q)
        rows.append([cage.point(q) for q in line])
    grid_cage(cage, rows)
    cap_half_disc(cage, rows[0], center, lambda d: place(d, 0, 0.0, math.asin(clamp(d[1], -1, 1)), 0.0, False))
    return cage


def brow_cage():
    """The +x eyebrow: a flattened strip of hair on the brow ridge, thick at the inner end."""
    sdf = head_sdf()
    pts = []
    cage = Cage()
    n = 7
    top_ring, bot_ring, top_in, bot_in = [], [], [], []
    for k in range(n):
        t = k / (n - 1)
        x = mix(0.0115, 0.050, t)
        y = 1.6405 + 0.0034 * math.sin(math.pi * min(1.0, t * 1.2)) - 0.0035 * t * t
        half = mix(0.0036, 0.0013, t ** 0.8)
        for (dy, lst, h) in ((half, top_ring, 0.0002), (-half, bot_ring, 0.0002), (half * 0.6, top_in, -0.0012), (-half * 0.6, bot_in, -0.0012)):
            o = (x * 0.35, y + dy, -0.02)
            hit = raycast(sdf, o, norm(sub((x, y + dy, -0.09), o)))
            nrm = gradient(sdf, hit)
            lst.append(cage.point(add(hit, mul(nrm, h + (0.0005 if lst in (top_ring, bot_ring) and 0 < k < n - 1 else 0.0)))))
    rings = [top_ring, bot_ring, bot_in, top_in]
    for k in range(n - 1):
        for a, b in zip(rings, rings[1:] + rings[:1]):
            cage.quad(a[k], a[k + 1], b[k + 1], b[k])
    cage.faces.append([top_ring[0], bot_ring[0], bot_in[0], top_in[0]])
    cage.faces.append([top_in[-1], bot_in[-1], bot_ring[-1], top_ring[-1]])
    if orient_check(cage) < 0:
        cage.faces = [list(reversed(f)) for f in cage.faces]
    return cage

# ---------------------------------------------------------------- the shirt


def torso_sdf(ease=0.0):
    ribcage = ellipsoid((0, 1.265, 0.0), (0.142, 0.2, 0.102))
    abdomen = ellipsoid((0, 1.08, -0.016), (0.136, 0.17, 0.096))
    pelvis = ellipsoid((0, 0.94, 0.005), (0.158, 0.11, 0.105))

    def side(q):
        chest = ellipsoid((0.06, 1.33, -0.052), (0.074, 0.07, 0.062))(q)
        delt = ellipsoid((0.17, 1.415, 0.004), (0.056, 0.07, 0.062))(q)
        trap = capsule((0.035, 1.478, 0.032), (0.158, 1.445, 0.012), 0.03, 0.027)(q)
        blade = ellipsoid((0.072, 1.335, 0.05), (0.062, 0.085, 0.045))(q)
        lat = ellipsoid((0.118, 1.25, 0.018), (0.04, 0.11, 0.058))(q)
        d = smin(chest, delt, 0.04)
        d = smin(d, trap, 0.04)
        d = smin(d, blade, 0.035)
        d = smin(d, lat, 0.04)
        return d

    def f(p):
        q = (abs(p[0]), p[1], p[2])
        d = smin(ribcage(p), abdomen(p), 0.06)
        d = smin(d, pelvis(p), 0.05)
        d = smin(d, side(q), 0.03)
        return d - ease
    return f


TORSO_C = (0.0, 1.30, 0.005)
SHIRT_COLS = [0, 12, 24, 36, 48, 60, 72, 84, 96, 108, 120, 135, 150, 165, 180]


def collar_point(theta):
    """Where the crew neck's rim sits round the base of the neck."""
    th = math.radians(theta)
    w = (1 - math.cos(th)) / 2
    x = 0.066 * math.sin(th)
    z = mix(-0.058, 0.074, w)
    y = mix(1.446, 1.497, smoothstep(0.0, 0.65, w))
    return (x, y, z)


def shirt_sdf():
    torso = torso_sdf(0.0)
    hips = legs_sdf(0.0)

    def f(p):
        d = torso(p)
        if p[1] < 1.08:
            d = smin(d, hips(p) + 0.007, 0.02)
        return d - (0.005 + 0.007 * smoothstep(1.06, 0.9, p[1]))
    return f


def shirt_cage():
    sdf = shirt_sdf()
    cage = Cage()
    rows = []
    cols = SHIRT_COLS
    # The collar's rim hugs the neck: the neck's surface at the rim's height, 3.5 mm out.
    neck = head_base()
    rim = []
    for c, theta in enumerate(cols):
        th = math.radians(theta)
        y = collar_point(theta)[1]
        d = (math.sin(th), 0.0, -math.cos(th))
        if c == 0 or c == len(cols) - 1:
            d = (0.0, 0.0, d[2])
        hit = raycast(neck, (0.0, y, 0.022), d)
        p = add(hit, mul(d, 0.0035))
        rim.append((0.0, p[1], p[2]) if c in (0, len(cols) - 1) else p)
    rows.append(rim)
    # Rows from the collar out: elevations from the torso center blended from the collar's.
    fracs = [0.12, 0.28, 0.45, 0.62, 0.78, 1.0]
    for k, fr in enumerate(fracs):
        line = []
        for c, theta in enumerate(cols):
            th = math.radians(theta)
            cp = collar_point(theta)
            dc = norm(sub(cp, TORSO_C))
            phi_c = math.asin(dc[1])
            phi = mix(phi_c, math.radians(4), fr ** 0.9)
            d = (math.sin(th) * math.cos(phi), math.sin(phi), -math.cos(th) * math.cos(phi))
            if c == 0 or c == len(cols) - 1:
                d = (0.0, d[1], d[2])
            hit = raycast(sdf, TORSO_C, norm(d))
            if c == 0 or c == len(cols) - 1:
                hit = (0.0, hit[1], hit[2])
            line.append(hit)
        rows.append(line)
    for y in (1.255, 1.205, 1.15, 1.09, 1.03, 0.98, 0.94, 0.912):
        line = []
        for c, theta in enumerate(cols):
            th = math.radians(theta)
            d = (math.sin(th), 0.0, -math.cos(th))
            hit = raycast(sdf, (0.0, y, 0.0), d)
            if c == 0 or c == len(cols) - 1:
                hit = (0.0, hit[1], hit[2])
            line.append(hit)
        rows.append(line)
    # The collar rim turns in and runs down inside; the hem turns in and runs up inside.
    rim = rows[0]
    inner = []
    for p in rim:
        to_axis = norm((-p[0], 0.0, 0.022 - p[2]))
        inner.append(add(add(p, mul(to_axis, 0.0025)), (0, -0.004, 0)))
    inner2 = [add(p, (0, -0.02, 0)) for p in inner]
    hem = rows[-1]
    hem_in = []
    for p in hem:
        to_axis = norm((-p[0], 0.0, -p[2]))
        hem_in.append(add(add(p, mul(to_axis, 0.004)), (0, 0.003, 0)))
    hem_in2 = [add(p, (0, 0.02, 0)) for p in hem_in]
    all_rows = [inner2, inner] + rows + [hem_in, hem_in2]
    for line in all_rows:
        for c in (0, len(cols) - 1):
            line[c] = (0.0, line[c][1], line[c][2])
    index = [[cage.point(p) for p in line] for line in all_rows]
    grid_cage(cage, index)
    if orient_check_half(cage) < 0:
        cage.faces = [list(reversed(f)) for f in cage.faces]
    return cage


def orient_check_half(cage):
    full = Cage()
    full.points = cage.points + [(-p[0], p[1], p[2]) for p in cage.points]
    n = len(cage.points)
    full.faces = cage.faces + [[i + n for i in reversed(f)] for f in cage.faces]
    return orient_check(full)

# ---------------------------------------------------------------- the trousers


def legs_sdf(ease=0.0):
    pelvis = ellipsoid((0, 0.95, 0.004), (0.156, 0.12, 0.104))

    def side(q):
        hip = ellipsoid((0.11, 0.9, 0.0), (0.075, 0.1, 0.09))(q)
        glute = ellipsoid((0.068, 0.892, 0.06), (0.074, 0.088, 0.068))(q)
        thigh = capsule((0.094, 0.86, 0.006), (0.098, 0.5, -0.004), 0.079, 0.051)(q)
        quad = oellipsoid((0.1, 0.67, -0.022), ((1, 0, 0), (0, 1, 0), (0, 0, 1)), (0.056, 0.16, 0.053))(q)
        knee = ellipsoid((0.099, 0.475, -0.012), (0.047, 0.05, 0.048))(q)
        calf = ellipsoid((0.1, 0.335, 0.022), (0.049, 0.11, 0.048))(q)
        shin = capsule((0.099, 0.48, -0.004), (0.104, 0.075, 0.008), 0.048, 0.034)(q)
        d = smin(hip, glute, 0.04)
        d = smin(d, thigh, 0.04)
        d = smin(d, quad, 0.04)
        d = smin(d, knee, 0.03)
        d = smin(d, calf, 0.04)
        d = smin(d, shin, 0.03)
        return d

    def f(p):
        q = (abs(p[0]), p[1], p[2])
        d = smin(pelvis(p), side(q), 0.035)
        return d - ease
    return f


PANTS_COLS = [0, 15, 30, 45, 60, 75, 90, 105, 120, 135, 150, 165, 180]
LEG_X = lambda y: mix(0.097, 0.104, clamp((0.86 - y) / 0.78, 0, 1))
LEG_Z = lambda y: mix(0.004, 0.008, clamp((0.86 - y) / 0.78, 0, 1))


def pants_cage():
    sdf = legs_sdf(0.003)
    cage = Cage()
    cols = PANTS_COLS
    hip_rows = []
    for y in (0.985, 0.955, 0.925, 0.893, 0.862):
        line = []
        for c, theta in enumerate(cols):
            th = math.radians(theta)
            d = (math.sin(th), 0.0, -math.cos(th))
            hit = raycast(sdf, (0.0, y, 0.01), d)
            if c == 0 or c == len(cols) - 1:
                hit = (0.0, hit[1], hit[2])
            line.append(hit)
        hip_rows.append(line)
    # The crotch seam (x = 0) from the back to the front under the crotch.
    seam_z = [0.05, 0.016, -0.018, -0.05]
    seam_y = [0.828, 0.805, 0.805, 0.83]
    seam = []
    for z, y in zip(seam_z, seam_y):
        o = (0.0, y + 0.06, z * 0.6)
        hit = raycast(sdf, o, (0.0, -1.0, 0.0))
        seam.append((0.0, hit[1], hit[2]) if hit else (0.0, y, z))
    # Leg rings: angles round the leg (0 front, 90 outside, 180 back, 270 inside). The first
    # len(cols) match the hip rows' columns (front seam -> back seam), the rest the seam points.
    alphas = [-46, -10, 18, 42, 64, 84, 102, 120, 140, 160, 182, 204, 226] + [242, 262, 282, 300]
    assert len(alphas) == len(cols) + len(seam)
    leg_rows = []
    for y in (0.79, 0.74, 0.68, 0.62, 0.565, 0.525, 0.495, 0.47, 0.445, 0.415, 0.375, 0.33, 0.28, 0.23, 0.175, 0.135, 0.108, 0.092):
        c = (LEG_X(y), y, LEG_Z(y))
        line = []
        for a in alphas:
            ar = math.radians(a)
            d = (math.sin(ar), 0.0, -math.cos(ar))
            hit = raycast(sdf, c, d, tmax=0.2)
            if hit is None:
                raise ValueError(f"leg ray missed {y} {a}")
            line.append(hit)
        leg_rows.append(line)
    # The hem turns in and up.
    hem = leg_rows[-1]
    hem_in = [add(lerp(p, (LEG_X(0.092), p[1], LEG_Z(0.092)), 0.1), (0, 0.004, 0)) for p in hem]
    hem_in2 = [add(p, (0, 0.02, 0)) for p in hem_in]
    hip_idx = [[cage.point(p) for p in line] for line in hip_rows]
    grid_cage(cage, hip_idx)
    seam_idx = [cage.point(p) for p in seam]
    loop0 = hip_idx[-1] + seam_idx   # front seam .. back seam, then under the crotch back to front
    leg_idx = [[cage.point(p) for p in line] for line in leg_rows + [hem_in, hem_in2]]
    rings = [loop0] + leg_idx
    n = len(loop0)
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            if a is loop0 and k == n - 1:
                cage.quad(a[k], a[0], b[0], b[k])  # the last seam point back to the front seam
            else:
                cage.quad(a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])
    if orient_check_half(cage) < 0:
        cage.faces = [list(reversed(f)) for f in cage.faces]
    return cage

# ---------------------------------------------------------------- arms and hands


SHOULDER = (0.176, 1.43, 0.004)
UPPER_DIR = norm((math.sin(math.radians(45)), -math.cos(math.radians(45)), 0.0))
ELBOW = add(SHOULDER, mul(UPPER_DIR, 0.31))
FORE_DIR = norm((math.sin(math.radians(40)), -math.cos(math.radians(40)), -0.12))
WRIST = add(ELBOW, mul(FORE_DIR, 0.255))
PALM_N = norm(cross(FORE_DIR, (0.0, 0.0, 1.0)))       # the palm faces down and in
HAND_W = norm(cross(FORE_DIR, PALM_N))                 # across the knuckles
if HAND_W[2] > 0:
    HAND_W = mul(HAND_W, -1.0)                         # toward the front (the thumb's side)
KNUCKLES = add(WRIST, mul(FORE_DIR, 0.095))


def arm_sdf():
    up = UPPER_DIR
    u1, v1 = frame(up, (0.0, 0.0, -1.0))
    fore = FORE_DIR
    u2, v2 = frame(fore, (0.0, 0.0, -1.0))
    upper = capsule(add(SHOULDER, mul(up, -0.03)), ELBOW, 0.047, 0.035)
    biceps = oellipsoid(add(add(SHOULDER, mul(up, 0.15)), mul(u1, 0.012)), (up, u1, v1), (0.085, 0.034, 0.034))
    triceps = oellipsoid(add(add(SHOULDER, mul(up, 0.12)), mul(u1, -0.012)), (up, u1, v1), (0.09, 0.034, 0.036))
    elbow = ellipsoid(add(ELBOW, mul(u1, 0.012)), (0.03, 0.03, 0.03))
    forearm = capsule(ELBOW, WRIST, 0.037, 0.024)
    flexor = oellipsoid(add(add(ELBOW, mul(fore, 0.07)), mul(PALM_N, 0.008)), (fore, u2, v2), (0.075, 0.036, 0.036))
    wrist = oellipsoid(add(WRIST, mul(fore, 0.004)), (fore, HAND_W, PALM_N), (0.02, 0.029, 0.018))
    palm = obox(add(add(WRIST, mul(fore, 0.05)), mul(PALM_N, 0.0015)), (fore, HAND_W, PALM_N), (0.038, 0.034, 0.0045), 0.0095)
    thenar = oellipsoid(add(add(add(WRIST, mul(fore, 0.036)), mul(HAND_W, 0.022)), mul(PALM_N, 0.008)),
                        (norm(add(fore, mul(HAND_W, 0.45))), HAND_W, PALM_N), (0.036, 0.018, 0.0155))

    def f(p):
        d = smin(upper(p), biceps(p), 0.02)
        d = smin(d, triceps(p), 0.02)
        d = smin(d, elbow(p), 0.015)
        d = smin(d, forearm(p), 0.02)
        d = smin(d, flexor(p), 0.025)
        d = smin(d, wrist(p), 0.02)
        d = smin(d, palm(p), 0.018)
        d = smin(d, thenar(p), 0.012)
        return d
    return f


def boundary_loop(faces):
    """The boundary of a patch of faces as one loop, in the faces' winding."""
    directed = {}
    for f in faces:
        for k in range(len(f)):
            directed[(f[k], f[(k + 1) % len(f)])] = True
    nxt = {a: b for (a, b) in directed if (b, a) not in directed}
    start = next(iter(nxt))
    loop = [start]
    while nxt[loop[-1]] != start:
        loop.append(nxt[loop[-1]])
    return loop


def extrude(cage, faces, rings_for):
    """Replaces `faces` (a patch of the cage) by a tube grown out of its boundary loop and capped:
    rings_for(loop points) returns the new rings' points, each in the loop's order."""
    loop = boundary_loop(faces)
    for f in faces:
        cage.faces.remove(f)
    prev = loop
    for ring in rings_for([cage.points[i] for i in loop]):
        idx = [cage.point(p) for p in ring]
        n = len(prev)
        for k in range(n):
            cage.quad(prev[k], prev[(k + 1) % n], idx[(k + 1) % n], idx[k])
        prev = idx
    cage.faces.append(list(prev))


def digit_rings(base, direction, bend_toward, stations, joints, curl, across):
    """Rings for a finger or thumb grown out of the loop `base`: the loop's points keep their angle
    round the digit; stations are (distance along the digit, half width, half thickness); the
    digit bends toward `bend_toward` by `curl` degrees at each of the `joints` (distances)."""
    c0 = mul(reduce_add(base), 1.0 / len(base))
    u0 = norm(sub(across, mul(direction, dot(across, direction))))
    v0 = cross(direction, u0)
    if dot(v0, bend_toward) < 0:
        v0 = mul(v0, -1.0)
    angles = [math.atan2(dot(sub(p, c0), v0), dot(sub(p, c0), u0)) for p in base]

    def frame_at(s):
        d, v, c = direction, v0, c0
        travelled = 0.0
        for j in sorted(joints) + [1e9]:
            step = min(s, j) - travelled
            if step <= 0:
                break
            c = add(c, mul(d, step))
            travelled += step
            if travelled >= s:
                break
            ang = math.radians(curl)
            d, v = norm(add(mul(d, math.cos(ang)), mul(v, math.sin(ang)))), norm(sub(mul(v, math.cos(ang)), mul(d, math.sin(ang))))
        return c, d, v

    rings = []
    for (s, hw, ht) in stations:
        c, d, v = frame_at(s)
        u = norm(cross(v, d))
        if dot(u, u0) < 0:
            u = mul(u, -1.0)
        rings.append([add(c, add(mul(u, hw * math.cos(a)), mul(v, ht * math.sin(a)))) for a in angles])
    return rings


def reduce_add(points):
    s = (0.0, 0.0, 0.0)
    for p in points:
        s = add(s, p)
    return s


# Across the palm's end (toward the thumb, +): where the four fingers' bases divide it.
KNUCKLE_COLS = [1.0, 0.5, 0.0, -0.5, -1.0]
FINGERS = [  # (segment lengths, half width, half thickness at the base, spread degrees)
    ("Index", (0.042, 0.025, 0.020), 0.0098, 0.0100, 1.5),
    ("Middle", (0.046, 0.028, 0.021), 0.0100, 0.0102, 0.0),
    ("Ring", (0.043, 0.027, 0.020), 0.0095, 0.0097, -1.5),
    ("Pinky", (0.033, 0.020, 0.018), 0.0084, 0.0087, -4.0),
]


def palm_ring(t, hw, dorsal, palmar, arch, thenar=0.0, side_out=1.06):
    """A ring of 12 across the palm at `t` along the hand: the back of the hand in 5 points (thumb
    side first), the little-finger side, the palm in 5 points back, the thumb side."""
    c = add(WRIST, mul(FORE_DIR, t))
    pts = []
    for s in KNUCKLE_COLS:
        pts.append(add(add(c, mul(HAND_W, hw * s)), mul(PALM_N, -(dorsal + arch * (1 - s * s)))))
    pts.append(add(c, mul(HAND_W, -hw * side_out)))
    for s in reversed(KNUCKLE_COLS):
        # The thenar mound: the palm side swells toward the thumb near the wrist.
        mound = thenar * max(0.0, s) ** 0.7
        pts.append(add(add(c, mul(HAND_W, hw * s)), mul(PALM_N, palmar + mound - 0.35 * arch * (1 - s * s))))
    pts.append(add(c, mul(HAND_W, hw * side_out)))
    return pts


# The palm from the wrist to the knuckles: (along the hand, half width, back, palm, arch of the
# back, thenar mound).
PALM_STATIONS = [(0.012, 0.0285, 0.0135, 0.0135, 0.002, 0.004), (0.034, 0.035, 0.0122, 0.0145, 0.0045, 0.009),
                 (0.056, 0.039, 0.0112, 0.0135, 0.0055, 0.0075), (0.076, 0.041, 0.0106, 0.0122, 0.0055, 0.002),
                 (0.092, 0.0415, 0.0110, 0.0112, 0.0055, 0.0)]


def arm_cage():
    """The +x arm and hand as one cage: rings round the arm (rays at the angles of the palm's ring,
    so they line up) into analytic palm rings; the palm's end is a 4 x 2 grid whose cell pairs grow
    into the fingers, and two faces on the thumb side near the wrist grow into the thumb."""
    sdf = arm_sdf()
    cage = Cage()
    # The palm ring's angles round the forearm axis, for the arm's rays.
    ref = palm_ring(0.0, 0.03, 0.014, 0.014, 0.0)
    u0 = HAND_W
    v0 = cross(FORE_DIR, HAND_W)
    angles = [math.degrees(math.atan2(dot(sub(p, WRIST), v0), dot(sub(p, WRIST), u0))) for p in ref]
    centers = [add(SHOULDER, mul(UPPER_DIR, t)) for t in (0.04, 0.09, 0.15, 0.21, 0.26, 0.30)]
    centers.append(ELBOW)
    centers += [add(ELBOW, mul(FORE_DIR, t)) for t in (0.03, 0.07, 0.12, 0.17, 0.21, 0.24)]
    rings = []
    for i, c in enumerate(centers):
        d = sub(centers[min(i + 1, len(centers) - 1)], centers[max(i - 1, 0)])
        u, v = frame(d, HAND_W)
        ring = []
        for a in angles:
            ar = math.radians(a)
            hit = raycast(sdf, c, add(mul(u, math.cos(ar)), mul(v, math.sin(ar))), tmax=0.12, step=0.001)
            ring.append(cage.point(hit))
        rings.append(ring)
    for (t, hw, dorsal, palmar, arch, thenar) in PALM_STATIONS:
        rings.append([cage.point(p) for p in palm_ring(t, hw, dorsal, palmar, arch, thenar)])
    n = 12
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            cage.quad(a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])
    cage.faces.append(list(reversed(rings[0])))
    # The palm's end: D (back) 0-4, M (middle) 0-4, P (palm) 0-4; the ring is D0-4, M4, P4-0, M0.
    end = rings[-1]
    D = end[0:5]
    P = list(reversed(end[6:11]))
    M = [end[11]] + [cage.point(lerp(cage.points[D[j]], cage.points[P[j]], 0.5)) for j in (1, 2, 3)] + [end[5]]
    # The webs: the points between two fingers move out along the hand (and the web thins), so the
    # gaps between the fingers start about a third of the way up their first segments, as a U.
    for j in (1, 2, 3):
        for i, thin in ((D[j], 0.0035), (M[j], 0.0), (P[j], -0.0025)):
            cage.points[i] = add(add(cage.points[i], mul(FORE_DIR, 0.016)), mul(PALM_N, thin))
    cells = []
    for j in range(4):
        top = [D[j], D[j + 1], M[j + 1], M[j]]
        bottom = [M[j], M[j + 1], P[j + 1], P[j]]
        cage.faces += [top, bottom]
        cells.append((top, bottom))
    for (top, bottom), (name, lengths, hw, ht, spread) in zip(cells, FINGERS):
        sp = math.radians(spread)
        d = norm(add(mul(FORE_DIR, math.cos(sp)), mul(HAND_W, math.sin(sp))))
        j1, j2 = lengths[0], lengths[0] + lengths[1]
        total = sum(lengths)
        stations = [(0.004, hw * 0.9, ht * 0.95), (0.012, hw * 0.92, ht * 0.9),
                    (j1 * 0.55, hw * 0.93, ht * 0.86), (j1 - 0.004, hw * 0.95, ht * 0.9), (j1 + 0.003, hw * 0.94, ht * 0.88),
                    (j1 + lengths[1] * 0.5, hw * 0.88, ht * 0.83), (j2 - 0.003, hw * 0.9, ht * 0.85), (j2 + 0.003, hw * 0.88, ht * 0.83),
                    (j2 + lengths[2] * 0.5, hw * 0.84, ht * 0.78), (total - 0.005, hw * 0.74, ht * 0.68),
                    (total - 0.0015, hw * 0.5, ht * 0.46)]
        extrude(cage, [top, bottom], lambda base, d=d, st=stations, j=(j1, j2):
                digit_rings(base, d, PALM_N, st, list(j), 13.0, HAND_W))
    # The thumb: the two faces on the thumb side between the second and third palm rings. It leaves
    # the palm outward and toward the palm side (the metacarpal), then bends toward the fingers.
    a, b = rings[len(centers) + 1], rings[len(centers) + 2]
    thumb_faces = [f for f in cage.faces if f in ([a[10], a[11], b[11], b[10]], [a[11], a[0], b[0], b[11]])]
    assert len(thumb_faces) == 2
    td = norm(add(add(mul(FORE_DIR, 0.55), mul(HAND_W, 0.5)), mul(PALM_N, 0.67)))
    thumb = [(0.004, 0.0150, 0.0160), (0.011, 0.0148, 0.0150), (0.018, 0.0138, 0.0136), (0.023, 0.0130, 0.0126),
             (0.029, 0.0129, 0.0122), (0.036, 0.0124, 0.0114), (0.041, 0.0122, 0.0112), (0.048, 0.0114, 0.0104),
             (0.053, 0.0094, 0.0088), (0.056, 0.0064, 0.0060)]
    extrude(cage, thumb_faces, lambda base: digit_rings(base, td, FORE_DIR, thumb, [0.02, 0.039], 22.0,
                                                         cross(td, FORE_DIR)))
    if orient_check(cage) < 0:
        cage.faces = [list(reversed(f)) for f in cage.faces]
    return cage


def sleeve_cage():
    """The +x short sleeve: a tube round the upper arm from inside the shoulder, its hem turned in."""
    up = UPPER_DIR
    arm = arm_sdf()
    sdf = lambda p: arm(p) - 0.0085
    centers = [add(SHOULDER, mul(up, t)) for t in (0.0, 0.035, 0.07, 0.1, 0.13, 0.155)]
    around = [0, 30, 60, 90, 120, 150, 180, 210, 240, 270, 300, 330]
    cage = tube(sdf, centers, around, hint=(0.0, 0.0, -1.0), caps=(True, False), radius_hint=0.15)
    hem = cage.rings[-1]
    axis_end = centers[-1]
    inner = []
    for i in hem:
        p = cage.points[i]
        q = add(lerp(p, axis_end, 0.07), mul(up, -0.003))
        inner.append(cage.point(q))
    inner2 = [cage.point(add(cage.points[i], mul(up, -0.02))) for i in inner]
    n = len(hem)
    for ra, rb in ((hem, inner), (inner, inner2)):
        for k in range(n):
            cage.quad(ra[k], ra[(k + 1) % n], rb[(k + 1) % n], rb[k])
    if orient_check(cage) < 0:
        cage.faces = [list(reversed(f)) for f in cage.faces]
    return cage

# ---------------------------------------------------------------- shoes


def shoe_cage():
    """The +x shoe: rings across the foot from heel to toe (closed), flat underneath."""
    cx = 0.106
    stations = [  # z, half width, top height, bottom y, roundness of the top
        (0.068, 0.018, 0.055, 0.03, 2.0),
        (0.062, 0.033, 0.098, 0.026, 2.2),
        (0.045, 0.038, 0.108, 0.024, 2.4),
        (0.02, 0.04, 0.11, 0.024, 2.4),
        (-0.01, 0.042, 0.104, 0.024, 2.6),
        (-0.045, 0.045, 0.082, 0.022, 2.6),
        (-0.085, 0.049, 0.068, 0.02, 2.8),
        (-0.125, 0.052, 0.058, 0.018, 2.8),
        (-0.16, 0.051, 0.054, 0.018, 2.8),
        (-0.19, 0.046, 0.05, 0.019, 2.6),
        (-0.21, 0.036, 0.046, 0.021, 2.4),
        (-0.222, 0.02, 0.04, 0.024, 2.2),
    ]
    cage = Cage()
    rings = []
    m = 12
    for z, w, top, bot, n in stations:
        ring = []
        # inner side a little straighter (the foot's arch side)
        for k in range(m):
            a = 2 * math.pi * k / m
            s, c = math.sin(a), math.cos(a)
            x = w * (abs(c) ** (2 / n)) * (1 if c >= 0 else -1)
            ytop = top
            yy = s
            if s >= 0:
                y = bot + (ytop - bot) * (0.35 + 0.65 * abs(s) ** (2 / n))
            else:
                y = bot + (ytop - bot) * 0.35 * (1 - abs(s) ** 0.5)
            if x < 0:
                x *= 0.92
            ring.append(cage.point((cx + x, y, mix(0.08, -0.204, (0.068 - z) / 0.29))))
        rings.append(ring)
    ring_cage(cage, rings, True, True)
    if orient_check(cage) < 0:
        cage.faces = [list(reversed(f)) for f in cage.faces]
    return cage


def sole_cage():
    """The +x sole: a slab under the shoe; the heel and forefoot touch the ground, the arch is lifted."""
    cx = 0.106
    stations = [  # z, half width, top, bottom
        (0.072, 0.02, 0.03, 0.002),
        (0.064, 0.036, 0.031, 0.0),
        (0.04, 0.041, 0.03, 0.0),
        (0.012, 0.042, 0.029, 0.0),
        (-0.02, 0.041, 0.027, 0.004),
        (-0.05, 0.044, 0.025, 0.005),
        (-0.09, 0.052, 0.022, 0.0),
        (-0.13, 0.055, 0.02, 0.0),
        (-0.17, 0.054, 0.02, 0.0),
        (-0.2, 0.048, 0.022, 0.003),
        (-0.222, 0.036, 0.025, 0.008),
        (-0.232, 0.02, 0.027, 0.013),
    ]
    cage = Cage()
    rings = []
    for z, w, top, bot in stations:
        ring = []
        # inner side: the arch lifts the inner edge in the midfoot
        arch = 0.006 if -0.06 < z < 0.0 else 0.0
        for (x, y) in ((w, bot + 0.002), (w * 1.02, (bot + top) / 2), (w, top), (0, top), (-w * 0.92, top),
                       (-w * 0.94, (bot + top) / 2 + arch * 0.5), (-w * 0.92, bot + 0.002 + arch), (0, bot + arch * 0.4)):
            ring.append(cage.point((cx + x, y - 0.0005, mix(0.083, -0.207, (0.072 - z) / 0.304))))
        rings.append(ring)
    ring_cage(cage, rings, True, True)
    if orient_check(cage) < 0:
        cage.faces = [list(reversed(f)) for f in cage.faces]
    cage.creases = []
    return cage

# ---------------------------------------------------------------- the build


def part(name, cage, color, roughness, levels=None, mirror=True, parent=None, extra=None, weld=True):
    out = {"name": name, "shape": "cage"}
    if parent:
        out["parent"] = parent
    if mirror:
        out["mirror"] = "x"
        if not weld:
            out["weld"] = False
    out["levels"] = LEVELS if levels is None else levels
    out["color"] = color
    out["roughness"] = roughness
    out.update(extra or {})
    out["points"] = cage.json_points()
    out["faces"] = cage.faces
    if cage.creases:
        out["creases"] = cage.creases
    return out


SKIN = [0.8, 0.6, 0.49]   # a warm light-medium tone
SKIN_ROUGHNESS = 0.5
# Skin parts use the engine's skin shading (subsurface scattering, two specular lobes, pores); the lips
# the lips preset (smoother, glossier, finer creases).
SKIN_LOOK = {"look": "skin"}
LIPS_LOOK = {"look": "lips"}
IRIS = [0.46, 0.31, 0.15]  # a hazel brown (sRGB)
HAIR = [0.2, 0.14, 0.095]
LIPS = [0.7, 0.47, 0.43]  # a deeper, desaturated rose near the skin
BROWS = [0.24, 0.17, 0.12]
SHIRT = [0.36, 0.39, 0.35]
JEANS = [0.17, 0.2, 0.27]
LEATHER = [0.28, 0.17, 0.1]
SOLE = [0.13, 0.11, 0.1]
FIT_ROUNDS = next((a.split("=")[1] for a in sys.argv if a.startswith("--fit=")), "2")
# Subdivision levels: 1 keeps the whole figure under 60k triangles (the cages are dense, and the
# result sits on the limit surface with its exact normals); --levels=2 for a ~180k close-up version.
LEVELS = int(next((a.split("=")[1] for a in sys.argv if a.startswith("--levels=")), "1"))


def spot(center, radius, color, strength, mode="multiply", falloff=None, roughness=None):
    """A paint stroke (MeshBuildPaint.swift): a soft spot in the part's space."""
    out = {"center": [round(c, 4) for c in center],
           "radius": round(radius, 4) if isinstance(radius, (int, float)) else [round(r, 4) for r in radius],
           "color": color, "strength": strength}
    if mode != "mix":
        out["mode"] = mode
    if falloff is not None:
        out["falloff"] = falloff
    if roughness is not None:
        out["roughness"] = roughness
    return out


# Skin colour variation (paint: multiplied into the skin tone, so it suits any tone). After the colour
# zones of a face (painters' and texture artists' references: a lighter, yellower forehead, a red
# middle band of cheeks, nose and ears where blood is near the surface, a cooler, darker jaw and
# upper lip on a man) and hemoglobin maps of real faces (Jimenez et al. 2010, "A Practical
# Appearance Model for Dynamic Facial Color"): redness on the cheeks, nose tip, nose wings, ears and
# lips; darker nostrils and eye sockets. Kept subtle: no part changes by more than about 15%.
def on_face(x, y, origin_z=-0.02, direction=(0.0, 0.0, -1.0)):
    """Where a ray from inside the head toward the front (or `direction`) leaves the face's surface."""
    hit = raycast(head_sdf(), (x, y, origin_z), direction, tmax=0.2, step=0.0008)
    if hit is None:
        raise ValueError(f"no face at {x}, {y}")
    return hit


def head_paint():
    return [
        spot(on_face(0.0, 1.676), (0.07, 0.03, 0.06), [1.0, 0.97, 0.9], 0.6),                # forehead: lighter, yellower
        spot(on_face(0.036, 1.588), 0.03, [1.0, 0.82, 0.78], 0.65),                          # cheek
        spot(on_face(0.0, 1.592), 0.014, [1.0, 0.84, 0.79], 0.65),                             # nose tip
        spot(on_face(0.0138, 1.5838), 0.009, [1.0, 0.82, 0.78], 0.6),                        # nose wing
        # nostril: up from the underside into the pocket, not down onto the lip
        spot(add(on_face(0.0062, 1.6, -0.1, (0.0, -1.0, 0.0)), (0.0, 0.0022, 0.0)), (0.0055, 0.0032, 0.0075), [0.42, 0.3, 0.28], 0.85),
        spot(on_face(0.032, 1.622), (0.022, 0.016, 0.02), [0.9, 0.82, 0.83], 0.6),           # eye socket
        spot(on_face(0.016, 1.625), 0.009, [0.86, 0.76, 0.75], 0.5),                         # inner eye corner
        spot(on_face(0.0, 1.522), (0.06, 0.03, 0.06), [0.95, 0.94, 0.96], 0.6),              # jaw and chin: cooler
        spot(on_face(0.0, 1.566), (0.022, 0.007, 0.02), [0.96, 0.93, 0.94], 0.5),            # upper lip (above the red)
        spot(on_face(0.0, 1.55), (0.031, 0.014, 0.025), [1.0, 0.9, 0.88], 0.45),             # round the mouth: the border blends
    ]
# The ear (the left one, x < 0; its mirror copy is reflected with it): redder all over, more at
# the rim, the concha darker.
EAR_PAINT = [
    spot((-0.074, 1.612, 0.02), (0.012, 0.03, 0.026), [1.0, 0.86, 0.82], 0.7),
    spot((-0.077, 1.6125, 0.0205), (0.004, 0.009, 0.007), [0.7, 0.55, 0.52], 0.6),   # concha
]
# The left arm and hand (x < 0): a little redness over the knuckles and at the finger joints.
ARM_PAINT = [
    spot((-(KNUCKLES[0] - PALM_N[0] * 0.012), KNUCKLES[1] - PALM_N[1] * 0.012, KNUCKLES[2] - PALM_N[2] * 0.012),
         0.03, [1.0, 0.86, 0.83], 0.5),
]
# The lips: deeper toward the parting line and the corners (where they fold in), so they read as
# part of the face rather than a uniform pink inlay; their outer border fades toward the skin's tone.
LIP_PAINT = [
    spot((0.0, 1.551, -0.1), 0.05, [0.92, 0.8, 0.78], 0.8),                                # deeper, warmer red
    spot((0.0, 1.551, -0.1), (0.034, 0.0032, 0.03), [0.8, 0.64, 0.64], 0.6),            # the parting line
    spot((0.026, 1.551, -0.088), (0.008, 0.007, 0.012), [0.84, 0.72, 0.7], 0.6),         # mouth corner
]
UPPER_LIP_PAINT = LIP_PAINT + [spot((0.0, 1.5605, -0.1), (0.032, 0.0022, 0.03), [0.8, 0.6, 0.5], 0.3, mode="mix")]
LOWER_LIP_PAINT = LIP_PAINT + [spot((0.0, 1.5398, -0.1), (0.032, 0.0026, 0.03), [0.8, 0.6, 0.5], 0.3, mode="mix")]


def build():
    parts = []
    head = head_cage()
    def detail(p):  # full fit round the eyes, nose and mouth; a light one elsewhere
        face = math.exp(-((p[0] / 0.05) ** 2 + ((p[1] - 1.59) / 0.055) ** 2)) if p[2] < -0.05 else 0.0
        return 0.35 + 0.65 * face
    fit_limit(head, rounds=int(FIT_ROUNDS), rate=0.8, weight=detail)
    parts.append(part("Head", head, SKIN, SKIN_ROUGHNESS, levels=2, extra=dict(SKIN_LOOK, paint=head_paint())))
    parts.append(part("Upper Lip", lip_cage(UPPER_LIP, 0.0038), LIPS, 0.4, parent="Head", levels=2,
                      extra=dict(LIPS_LOOK, paint=UPPER_LIP_PAINT)))
    parts.append(part("Lower Lip", lip_cage(LOWER_LIP, 0.0048), LIPS, 0.4, parent="Head", levels=2,
                      extra=dict(LIPS_LOOK, paint=LOWER_LIP_PAINT)))
    parts += eye_parts()
    parts.append(part("Ear Left", flip_x(ear_cage()), SKIN, SKIN_ROUGHNESS, parent="Head", weld=False, levels=1,
                       extra=dict(SKIN_LOOK, paint=EAR_PAINT)))
    parts.append(part("Brow Left", flip_x(brow_cage()), BROWS, 0.85, parent="Head", weld=False, levels=1))
    parts.append(part("Hair", hair_cage(), HAIR, 0.62, parent="Head"))
    shirt = shirt_cage()
    parts.append(part("Shirt", shirt, SHIRT, 0.9))
    pants = pants_cage()
    parts.append(part("Trousers", pants, JEANS, 0.85))
    parts.append(part("Sleeve Left", flip_x(sleeve_cage()), SHIRT, 0.9, weld=False))
    parts.append(part("Arm Left", flip_x(arm_cage()), SKIN, SKIN_ROUGHNESS, weld=False, levels=2,
                      extra=dict(SKIN_LOOK, paint=ARM_PAINT)))
    parts.append(part("Shoe Left", flip_x(shoe_cage()), LEATHER, 0.45, weld=False))
    parts.append(part("Sole Left", flip_x(sole_cage()), SOLE, 0.8, parent="Shoe Left", mirror=False, levels=1))
    return {"ao": True, "parts": parts}


ABOUT = (
    "1.75 m adult man (7.5 heads), front toward -Z, in an A-pose, fitted to the front and side silhouettes in "
    "References/RealisticHuman with meshBuild.compare (IoU about 0.93 front, 0.90 side). Proportions after John Richer's "
    "average figure (proko.com/course-lesson/human-proportions-average-figure: from the chin, one head down to the "
    "nipples, two to the navel, three to the crotch; the pubis at half the height; the knee halfway from the hip joint "
    "to the soles); the face after courses.cs.washington.edu/courses/cse458/23au (eyes halfway down the head and one "
    "eye width apart; hairline, brow, nose base and chin a third apart). Every skin and cloth piece is a `cage` made by "
    "Scripts/make-realistic-human.py from rings of rays cast at smooth shapes. The `Head` is a welded half cage of "
    "33 rows by 22 columns placed on the features (rows on the brow, lid margins, nose tip, nostrils and lips; columns "
    "on the nose wing, eye corners and mouth corner). Each eye is an "
    "almond hole whose lid margins turn in behind themselves round the eyeball, with the rings round it pulled into "
    "ellipses and the upper lid's crease sunk; the neck runs on into the shirt's collar. The lips are welded cages "
    "sunk into the face so the vermilion border is a clean line (the upper one with a cupid's bow); the eyes are "
    "spheres with the `eye` look (the eye shader draws the iris under a wet cornea, the pupil, the limbal ring, the "
    "veined white and the glint) and a lash line `sweep`; ears are ring cages (helix rim, antihelix, concha); the hair is a shell that "
    "follows the scalp with clump ripples and comb grooves, closed at the crown by a quad grid (no pole) and its edge "
    "tucked under the skin. The T-shirt (collar "
    "hugging the neck, hem turned in; chest, deltoids, trapezius and shoulder blades in its loops), the trousers (one "
    "welded cage over both legs with a crotch seam: buttocks, knees, calves; turned-in hems), each arm and hand one "
    "cage (the palm's end row splits into four finger extrusions with knuckle loops and rounded tips, the thumb "
    "grows from the palm's side near the wrist, the forearm runs into the hand without a seam), "
    "the sleeves and the shoes (a sole with a raised arch) are cages too. The head, "
    "lips and arms are at `levels` 2, the rest at 1 (about 126k triangles). The head, ears and arms use the `skin` "
    "look in a warm light-medium tone (subsurface scattering, two specular lobes, "
    "pores) and the lips the `lips` look (smoother and glossier). The "
    "nostrils are pockets pushed into the nose's underside; the lips are sunk with a mouth-corner fold. `paint` spots "
    "vary the skin's colour like an albedo map: a lighter, yellower forehead, redder cheeks, nose tip, nose wings and "
    "ears, darker nostrils, eye sockets and concha, a cooler jaw, lips deeper toward the parting line and corners, "
    "a little redness over the knuckles"
)

SWIFT_HEADER = """import EditorCore
import Engine
import Foundation

// The Realistic Human cage example, generated by Scripts/make-realistic-human.py --swift (edit the
// script and run it again rather than editing the points here).

extension MeshBuildExamples {
    /// A realistic adult man built from subdivision cages, fitted to reference silhouettes.
    public static var realisticHuman: MeshBuildExample {
        MeshBuildExample(name: "Realistic Human", about: \"\"\"\n""" + " \\\n".join(
    "            " + line for line in textwrap.wrap(ABOUT, 100, break_on_hyphens=False)) + """
            \"\"\", build: decoded(realisticHumanJSON))
    }

    static let realisticHumanJSON = #\"\"\"
"""


if __name__ == "__main__":
    b = build()
    focus = [a for a in sys.argv[1:] if a.startswith("--focus=")]
    if focus:  # development: only these parts (and their children), moved down to the ground
        names = set(focus[0].split("=", 1)[1].split(","))
        keep = [p for p in b["parts"] if p["name"] in names or p.get("parent") in names
                or any(q["name"] == p.get("parent") and q.get("parent") in names for q in b["parts"])]
        lowest = float(sys.argv[sys.argv.index("--drop") + 1]) if "--drop" in sys.argv else 0.0
        keep_names = {p["name"] for p in keep}
        for p in keep:
            if "parent" not in p or p["parent"] not in keep_names:
                p["parent"] = "Focus"
        b["parts"] = [{"name": "Focus", "shape": "group", "position": [0, -lowest, 0]}] + keep
    if "--swift" in sys.argv:
        print(SWIFT_HEADER, end="")
        print("        {\"ao\":true,\"parts\":[".replace("\\", ""))
        lines = [json.dumps(p, separators=(",", ":")) for p in b["parts"]]
        print(",\n".join("          " + ln for ln in lines))
        print("        ]}\n        \"\"\"#\n}")
    else:
        print(json.dumps(b))
