"""MVB rebuild v2: true-size exterior shell + ground floor section 1 (entrance by Source Cafe).

Master plan frame = zoomed ground-floor image pixels ("Z"). Full GF image px -> Z: Zx=(Gx-502)/0.556, Zy=(Gy-62)/0.556.
World: x = X0 + Zx*K, z = Z0 + Zy*K  (no rotation; plan south = +z = street side).
"""
import json, math, sys
import numpy as np, cv2

K = 0.256                       # studs per Z px  (~0.46 studs per GF px, ~4 studs/m)
X0 = 42 - 830 * K               # entrance (Z x 830) lands at world x 42
Z0 = -6 - 724 * K               # front-most point (Z y 724) at world z -6
def gz2z(p): return ((p[0] - 502) / 0.556, (p[1] - 62) / 0.556)
def W(p): return (X0 + p[0] * K, Z0 + p[1] * K)
def Zinv(x, z): return ((x - X0) / K, (z - Z0) / K)

# ---------------- footprint (clockwise, Z coords) ----------------
GF_TOP = [(19, 98), (100, 80), (250, 58), (400, 51), (580, 55), (757, 64), (760, 59), (950, 66), (951, 75), (1008, 77),
          (1008, 54), (1088, 57), (1088, 73), (1135, 77), (1135, 95), (1151, 97), (1148, 142), (1145, 170), (1130, 170)]
Z_EAST_SOUTH = [(1129, 200), (1129, 350), (1115, 350), (1115, 413), (1150, 413), (1150, 550), (1113, 553), (1113, 668),
                (1100, 682), (1085, 690), (1022, 690), (998, 688), (872, 687), (872, 663), (788, 663), (788, 692),
                (740, 695), (700, 697), (667, 698), (573, 702), (527, 703), (522, 692), (478, 689), (478, 724), (446, 721),
                (400, 712), (351, 690), (300, 645), (243, 620), (239, 604), (194, 603)]
GF_WEST = [(497, 332), (490, 318), (488, 300), (500, 272), (540, 232), (540, 170), (457, 167), (455, 177), (450, 197),
           (440, 203), (392, 203), (392, 227), (267, 230), (265, 170), (262, 170), (127, 190), (118, 148), (100, 147),
           (32, 158)]
FOOT = [gz2z(p) for p in GF_TOP] + Z_EAST_SOUTH + [gz2z(p) for p in GF_WEST]

# ---------------- massing zones ----------------
ATRIUM = (170, 903, 205, 397)   # Z rect, glass barrel vault
def zone(zx, zy):
    if zy > 397 and zx < 790:
        return "podium", 16
    if ATRIUM[0] <= zx < ATRIUM[1] and ATRIUM[2] <= zy <= ATRIUM[3]:
        return "atrium", 48
    if 1008 <= zx <= 1116 and 345 <= zy <= 414:
        return "core", 96
    if zx < 0:
        return "west", 64
    return "main", 80

# ---------------- section 1 rooms (Z polygons) ----------------
ROOMS = [
    # name, kind, floor style, polygon
    ("Foyer", "corridor", "floor_foyer", [(727, 325), (790, 325), (790, 228), (867, 228), (903, 228), (903, 342), (1003, 342),
        (1010, 348), (1018, 380), (1008, 412), (1082, 415), (1082, 447), (1007, 447), (1003, 560), (880, 560), (880, 592),
        (790, 592), (790, 548), (803, 520), (800, 490), (795, 467), (727, 465)]),
    ("Entrance Lobby", "room", "floor_foyer", [(790, 592), (880, 592), (880, 617), (875, 617), (875, 660), (790, 660)]),
    ("Room S1 (unlabelled)", "room", "floor_room", [(727, 465), (795, 467), (800, 490), (803, 520), (790, 548), (788, 565), (727, 565)]),
    ("Room S2 (unlabelled)", "room", "floor_room", [(727, 565), (788, 565), (788, 618), (727, 618)]),
    ("Room S3 (unlabelled)", "room", "floor_room", [(727, 618), (773, 618), (773, 645), (727, 645)]),
    ("Room S4 (unlabelled)", "room", "floor_room", [(773, 618), (788, 618), (788, 645), (773, 645)]),
    ("2.02", "room", "floor_room", [(667, 645), (788, 645), (788, 692), (740, 695), (700, 697), (667, 698)]),
    ("Source Cafe", "room", "floor_cafe", [(875, 617), (998, 617), (998, 688), (872, 687), (872, 660), (875, 660)]),
    ("Cafe Store (unlabelled)", "room", "floor_room", [(998, 620), (1022, 620), (1022, 690), (998, 688)]),
    ("B.2.005", "room", "floor_room", [(880, 560), (1003, 560), (1057, 562), (1057, 553), (1113, 553), (1113, 668), (1100, 682),
        (1085, 690), (1022, 690), (1022, 620), (998, 617), (880, 617)]),
    ("B.2.005 Annex (unlabelled)", "room", "floor_room", [(1003, 542), (1057, 542), (1057, 562), (1003, 560)]),
    ("B.2.002", "room", "floor_green", [(1007, 467), (1150, 467), (1150, 550), (1113, 553), (1057, 553), (1057, 542), (1003, 542)]),
    ("B.2.002 North (unlabelled)", "room", "floor_room", [(1007, 447), (1150, 447), (1150, 467), (1007, 467)]),
    ("Room NE (unlabelled)", "room", "floor_room", [(1082, 415), (1150, 413), (1150, 447), (1082, 447)]),
    ("Stair Core", "room", "floor_core", [(1010, 348), (1115, 350), (1115, 413), (1082, 415), (1008, 412), (1018, 380)]),
    ("2.19A", "room", "floor_room", [(1010, 232), (1129, 232), (1129, 345), (1010, 345)]),
]
# extra wall segments that belong to the foyer edge (rooms not yet built on the other side)
EXTRA_WALLS = [("Foyer", [(727, 397), (727, 465)]),           # 2.11 east wall
               ("Foyer", [(790, 228), (903, 228)]),           # 2.25 south wall
               ("Foyer", [(903, 228), (903, 342)]),           # 2.19 west wall (void side)
               ("Foyer", [(903, 342), (1003, 342)])]          # 2.19 south wall (lifts)
SECTION_EDGES = [[(727, 325), (727, 397)], [(727, 325), (790, 325)], [(790, 325), (790, 228)]]
VOID = (867, 903, 228, 342)
# doors: (Z point, width studs, label)
DOORS = [((832, 660), 10, ""), ((835, 592), 18, ""), ((801, 505), 4, "S1"), ((788, 605), 4, "S2"),
         ((773, 632), 3, "S3"), ((788, 632), 3, "S4"), ((788, 653), 3, "2.02"), ((875, 640), 5, "Source Cafe"),
         ((1010, 620), 3, "Store"), ((940, 560), 5, "B.2.005"), ((1030, 561), 3, "Annex"),
         ((1100, 467), 5, "B.2.002"), ((1040, 447), 4, "B.2.002 N"), ((1082, 431), 4, "Room NE"),
         ((1013, 396), 4, "Stairs"), ((1010, 290), 4, "2.19A")]
LIFT_X = [920, 953, 986]; LIFT_WALL_ZY = 342
RETURN_PT = (900, 480)

# door cutting
DW = [(W(p), w, lab) for p, w, lab in DOORS]
def cut(a, b, tol=0.9):
    """return list of (a,b,isdoor) pieces"""
    L = math.hypot(b[0] - a[0], b[1] - a[1]); ux, uz = (b[0] - a[0]) / L, (b[1] - a[1]) / L
    gaps = []
    for (px, pz), w, lab in DW:
        t = (px - a[0]) * ux + (pz - a[1]) * uz
        d = abs((px - a[0]) * uz - (pz - a[1]) * ux)
        if d < tol and -w / 2 < t < L + w / 2:
            gaps.append((max(0, t - w / 2), min(L, t + w / 2)))
    gaps.sort(); pieces = []; t = 0
    for g0, g1 in gaps:
        if g0 > t:
            pieces.append((t, g0, False))
        pieces.append((g0, g1, True)); t = max(t, g1)
    if t < L:
        pieces.append((t, L, False))
    return [((a[0] + ux * t0, a[1] + uz * t0), (a[0] + ux * t1, a[1] + uz * t1), dr) for t0, t1, dr in pieces if t1 - t0 > 0.05]

# ---------------- output ----------------
STY = {}  # name -> index
STYLES = []
def sty(name, mat, col, t=0, collide=True):
    STY[name] = len(STYLES) + 1
    STYLES.append([name, mat, col, t, collide])
sty("sandstone", "Sandstone", [214, 196, 160])
sty("brick", "Cobblestone", [125, 62, 52])
sty("slab", "Concrete", [165, 165, 165])
sty("roof", "Slate", [105, 108, 112])
sty("glass", "Glass", [120, 150, 170], 0.25)
sty("white", "SmoothPlastic", [242, 242, 240])
sty("slate", "Slate", [42, 44, 50])
sty("iwall", "SmoothPlastic", [236, 234, 228])
sty("floor_room", "Carpet", [78, 80, 88])
sty("floor_foyer", "SmoothPlastic", [148, 148, 150])
sty("floor_green", "SmoothPlastic", [176, 196, 168])
sty("floor_core", "Concrete", [200, 190, 175])
sty("floor_cafe", "WoodPlanks", [196, 160, 118])
sty("void", "SmoothPlastic", [176, 188, 200])
sty("section", "SmoothPlastic", [110, 170, 255], 0.75)
sty("orange", "Wood", [205, 112, 40])
sty("wood", "Wood", [150, 95, 50])
sty("balustrade", "Glass", [200, 225, 235], 0.55)
sty("pavement", "Pavement", [178, 175, 168])
sty("fill", "SmoothPlastic", [205, 192, 165])
sty("rail", "Metal", [245, 245, 245])
sty("terrace", "Pavement", [160, 150, 140])

GROUPS = []
def grp(path):
    if path not in GROUPS:
        GROUPS.append(path)
    return GROUPS.index(path) + 1
P = []
def part(g, name, cx, cy, cz, sx, sy, sz, yaw, st, shape=0):
    P.append([round(cx, 2), round(cy, 2), round(cz, 2), round(sx, 2), round(sy, 2), round(sz, 2), round(yaw, 1), STY[st], g, name, shape])
def box(g, name, x1, x2, y1, y2, z1, z2, st):
    part(g, name, (x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2, x2 - x1, y2 - y1, z2 - z1, 0, st)
def seg(g, name, a, b, y1, y2, thick, st, off=0.0):
    """wall along world segment a->b; off shifts along the left normal (for clockwise polygons in x/z, left normal = outward)"""
    (x1, z1), (x2, z2) = a, b
    L = math.hypot(x2 - x1, z2 - z1)
    if L < 0.05:
        return
    ux, uz = (x2 - x1) / L, (z2 - z1) / L
    nx, nz = uz, -ux  # right-hand normal in x/z with y up and z toward viewer... computed numerically below
    cx, cz = (x1 + x2) / 2 + nx * off, (z1 + z2) / 2 + nz * off
    yaw = math.degrees(math.atan2(-uz, ux))  # rotate box X axis onto (ux,uz)
    part(g, name, cx, (y1 + y2) / 2, cz, L, y2 - y1, thick, yaw, st)

WIN = []  # window strips: [x1,z1,x2,z2,nx,nz,y0,storeys,kind]
def winstrip(a, b, n, y0, storeys, kind, face=1.4):
    WIN.append([round(a[0], 2), round(a[1], 2), round(b[0], 2), round(b[1], 2), round(n[0], 3), round(n[1], 3), y0, storeys, kind, face])

# raster ------------------------------------------------------------
FW = [W(p) for p in FOOT]
xs = [p[0] for p in FW]; zs = [p[1] for p in FW]
RX0, RZ0 = math.floor(min(xs)) - 4, math.floor(min(zs)) - 4
NX, NZ = math.ceil(max(xs)) + 4 - RX0, math.ceil(max(zs)) + 4 - RZ0
def rast(poly_world):
    m = np.zeros((NZ, NX), np.uint8)
    pts = np.array([[(x - RX0) * 16, (z - RZ0) * 16] for x, z in poly_world], np.int32)
    cv2.fillPoly(m, [pts], 1, shift=4)
    return m
# cell (i=z,j=x) covers [RX0+j, RX0+j+1] ; fillPoly samples pixel centres at integer coords -> shift by .5
def rast_c(poly_world):
    return rast([(x - 0.5, z - 0.5) for x, z in poly_world])
inside = rast_c(FW)
zoneH = np.zeros((NZ, NX), np.int16); zoneN = np.empty((NZ, NX), object)
for i in range(NZ):
    for j in range(NX):
        if inside[i, j]:
            zx, zy = Zinv(RX0 + j + 0.5, RZ0 + i + 0.5)
            n, h = zone(zx, zy)
            zoneH[i, j] = h; zoneN[i, j] = n

def greedy(mask):
    used = np.zeros_like(mask, bool); out = []
    H, Wd = mask.shape
    for i in range(H):
        j = 0
        while j < Wd:
            if mask[i, j] and not used[i, j]:
                j2 = j
                while j2 < Wd and mask[i, j2] and not used[i, j2]:
                    j2 += 1
                i2 = i + 1
                while i2 < H and mask[i2, j:j2].all() and not used[i2, j:j2].any():
                    i2 += 1
                used[i:i2, j:j2] = True
                out.append((RX0 + j, RX0 + j2, RZ0 + i, RZ0 + i2))
                j = j2
            else:
                j += 1
    return out

GE = grp(("MVB", "Exterior"))
GS = grp(("MVB", "Exterior", "Shell"))
GR = grp(("MVB", "Exterior", "Roofs"))
RECTS = {}
def rl(mask): return [[int(a), int(b), int(c), int(d)] for a, b, c, d in greedy(mask)]
RECTS["ground"] = rl(inside.astype(bool))
RECTS["ff"] = rl(inside.astype(bool) & (zoneN != "atrium"))
RECTS["terrace"] = rl(zoneN == "podium")
RECTS["sealed"] = {str(h): rl(zoneH == h) for h in sorted(set(int(v) for v in np.unique(zoneH)) - {0, 16, 48})}
wm = (zoneN == "west").astype(np.uint8)
RECTS["overhang"] = rl(cv2.dilate(wm, np.ones((5, 5), np.uint8)).astype(bool))

# exterior walls along footprint ------------------------------------
def inside_pt(x, z):
    j, i = int(math.floor(x - RX0)), int(math.floor(z - RZ0))
    return 0 <= i < NZ and 0 <= j < NX and inside[i, j]
def zone_at(x, z):
    j, i = int(math.floor(x - RX0)), int(math.floor(z - RZ0))
    if 0 <= i < NZ and 0 <= j < NX and inside[i, j]:
        return zoneN[i, j], int(zoneH[i, j])
    return None
area = 0
for k in range(len(FW)):
    a, b = FW[k], FW[(k + 1) % len(FW)]
    area += a[0] * b[1] - b[0] * a[1]
orient = 1 if area > 0 else -1   # sign used to pick the outward normal
EXT_RUNS = []
for k in range(len(FW)):
    a, b = FW[k], FW[(k + 1) % len(FW)]
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    if L < 0.05:
        continue
    ux, uz = (b[0] - a[0]) / L, (b[1] - a[1]) / L
    # outward normal: test both
    n1 = (uz, -ux); n2 = (-uz, ux)
    mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
    out = n1 if not inside_pt(mx + n1[0] * 1.5, mz + n1[1] * 1.5) and inside_pt(mx - n1[0] * 1.5, mz - n1[1] * 1.5) else n2
    if inside_pt(mx + out[0] * 1.5, mz + out[1] * 1.5):
        out = n1 if out == n2 else n2
    nsteps = max(1, int(L))
    runs = []
    for s in range(nsteps):
        t = (s + 0.5) / nsteps
        px, pz = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        zz = None
        for d in (1.5, 3, 5, 0.6):
            zz = zone_at(px - out[0] * d, pz - out[1] * d)
            if zz:
                break
        zz = zz or ("main", 80)
        if runs and runs[-1][2] == zz:
            runs[-1][1] = (s + 1) / nsteps
        else:
            runs.append([s / nsteps, (s + 1) / nsteps, zz])
    for t0, t1, (zn, h) in runs:
        pa = (a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0)
        pb = (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)
        EXT_RUNS.append((pa, pb, out, zn, h))

def wall_out(g, name, pa, pb, out, y1, y2, thick, st, push):
    (x1, z1), (x2, z2) = pa, pb
    L = math.hypot(x2 - x1, z2 - z1)
    ux, uz = (x2 - x1) / L, (z2 - z1) / L
    cx, cz = (x1 + x2) / 2 + out[0] * push, (z1 + z2) / 2 + out[1] * push
    yaw = math.degrees(math.atan2(-uz, ux))
    part(g, name, cx, (y1 + y2) / 2, cz, L + (0.6 if thick > 0.5 else 0), y2 - y1, thick, yaw, st)

ENTR = (W((790, 663)), W((872, 663)))   # white bay frontage (world)
GW = grp(("MVB", "Exterior", "Walls"))
GD = grp(("MVB", "Exterior", "Details"))
for pa, pb, out, zn, h in EXT_RUNS:
    L = math.hypot(pb[0] - pa[0], pb[1] - pa[1])
    if zn == "podium":
        wall_out(GW, "PodiumWall", pa, pb, out, 0, 19.5, 1.4, "brick", 0.7)
        wall_out(GD, "PodiumCoping", pa, pb, out, 19.5, 20.1, 1.8, "sandstone", 0.7)
        winstrip(pa, pb, out, 0, 1, "podium")
        # terrace railing
        wall_out(GD, "TerraceRailTop", pa, pb, out, 22.6, 22.9, 0.25, "rail", 0.7)
        wall_out(GD, "TerraceRailMid", pa, pb, out, 21.3, 21.5, 0.2, "rail", 0.7)
        winstrip(pa, pb, out, 20.1, 0, "posts")
    else:
        top = 48 if zn == "atrium" else h
        for qa, qb, dr in cut(pa, pb, 2.5):
            wall_out(GW, "EntranceLintel" if dr else "ExteriorWall", qa, qb, out, 13.5 if dr else 0, top, 1.4, "sandstone", 0.7)
        if zn != "atrium":
            wall_out(GD, "RoofParapet", pa, pb, out, top, top + 1.2, 1.6, "slate" if zn in ("west", "core") else "sandstone", 0.7)
        mx_, mz_ = (pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2
        if not (29 < mx_ < 56 and mz_ > -26):
            winstrip(pa, pb, out, 0, top // 16, "std")

# zone boundary walls (taller zone faces shorter) -------------------
def zone_walls():
    walls = {}
    for i in range(NZ):
        for j in range(NX):
            if not inside[i, j]:
                continue
            for di, dj in ((0, 1), (1, 0)):
                i2, j2 = i + di, j + dj
                if i2 >= NZ or j2 >= NX or not inside[i2, j2]:
                    continue
                h1, h2 = int(zoneH[i, j]), int(zoneH[i2, j2])
                if h1 == h2:
                    continue
                lo, hi = min(h1, h2), max(h1, h2)
                lo_side = 1 if h2 < h1 else -1   # +1 => lower zone is at (i2,j2) side
                if dj:  # vertical line x = RX0+j+1, cell row i
                    key = ("v", j + 1, lo, hi, lo_side)
                    walls.setdefault(key, []).append(i)
                else:
                    key = ("h", i + 1, lo, hi, lo_side)
                    walls.setdefault(key, []).append(j)
    out = []
    for (o, line, lo, hi, side), cells in walls.items():
        cells.sort()
        s = cells[0]; p = cells[0]
        for c in cells[1:] + [None]:
            if c is not None and c == p + 1:
                p = c; continue
            out.append((o, line, s, p + 1, lo, hi, side))
            if c is not None:
                s = p = c
    return out
GZ = grp(("MVB", "Exterior", "SetbackWalls"))
for o, line, s, e, lo, hi, side in zone_walls():
    if o == "v":
        x = RX0 + line; pa, pb = (x, RZ0 + s), (x, RZ0 + e); n = (side, 0)
    else:
        z = RZ0 + line; pa, pb = (RX0 + s, z), (RX0 + e, z); n = (0, side)
    if math.hypot(pb[0] - pa[0], pb[1] - pa[1]) < 1:
        continue
    base = 17 if lo == 16 else lo
    wall_out(GZ, "SetbackWall", pa, pb, (n[0], n[1]), base, hi, 1.0, "sandstone", -0.5)
    if hi - lo >= 16:
        winstrip(pa, pb, n, 16 if lo == 16 else lo, (hi - lo) // 16, "std", 0.0)

# atrium glass barrel vault -----------------------------------------
GA = grp(("MVB", "Exterior", "AtriumRoof"))
(ax1, az1), (ax2, az2) = W((ATRIUM[0], ATRIUM[2])), W((ATRIUM[1], ATRIUM[3]))
span = az2 - az1; rise = 11; ys = 48
R = (span ** 2 / 4 + rise ** 2) / (2 * rise); cz0 = (az1 + az2) / 2; cy0 = ys + rise - R
half = math.asin((span / 2) / R); NSEG = 10
pts = [(cz0 + R * math.sin(-half + 2 * half * s / NSEG), cy0 + R * math.cos(-half + 2 * half * s / NSEG)) for s in range(NSEG + 1)]
for s in range(NSEG):
    (za, ya), (zb, yb) = pts[s], pts[s + 1]
    L = math.hypot(zb - za, yb - ya); ang = math.degrees(math.atan2(yb - ya, zb - za))
    P.append([round((ax1 + ax2) / 2, 2), round((ya + yb) / 2, 2), round((za + zb) / 2, 2), round(ax2 - ax1, 2), 0.3, round(L + 0.1, 2),
              0, STY["glass"], GA, "VaultGlass", 0, round(-ang, 2)])
VAULT = dict(x1=round(ax1, 2), x2=round(ax2, 2), pts=[[round(z, 2), round(y, 2)] for z, y in pts], nrib=int((ax2 - ax1) // 10), g=GA)
box(GA, "VaultSpringer", ax1, ax2, 47, 48, az1 - 0.5, az1 + 0.8, "white")
box(GA, "VaultSpringer", ax1, ax2, 47, 48, az2 - 0.8, az2 + 0.5, "white")

# entrance white bay, balconies, signs, doors --------------------------
(ex1, ez), (ex2, _) = ENTR
fz = ez + 1.4    # front face of exterior wall
box(GD, "WhiteBay", ex1 - 1, ex2 + 1, 16, 80, fz - 0.2, fz + 1.2, "white")
for y in (32, 48, 64):
    box(GD, "BayWindow", ex1 + 2, ex2 - 2, y - 13, y - 4, fz + 1.2, fz + 1.4, "glass")
    box(GD, "BalconyFloor", ex1 + 1, ex2 - 1, y - 0.5, y, fz + 1.2, fz + 4, "white")
    box(GD, "BalconyRail", ex1 + 1, ex2 - 1, y + 3, y + 3.3, fz + 3.8, fz + 4, "rail")
    box(GD, "BalconyRailL", ex1 + 1, ex1 + 1.3, y, y + 3.3, fz + 1.2, fz + 4, "rail")
    box(GD, "BalconyRailR", ex2 - 1.3, ex2 - 1, y, y + 3.3, fz + 1.2, fz + 4, "rail")
box(GD, "BayWindow", ex1 + 2, ex2 - 2, 67, 76, fz + 1.2, fz + 1.4, "glass")
box(GD, "EntranceCanopy", ex1 - 1, ex2 + 1, 13.5, 14.2, fz - 0.2, fz + 3, "white")
box(GD, "EntranceTransom", 36.5, 47.5, 10, 13.5, fz - 0.1, fz + 0.1, "glass")
box(GD, "DoorTimberL", ex1 + 1, 36.5, 0, 13.5, fz, fz + 0.35, "wood")
box(GD, "DoorTimberR", 47.5, ex2 - 1, 0, 13.5, fz, fz + 0.35, "wood")
SIGNS_EXT = [("MERCHANT VENTURERS BUILDING", (44.5, 15.0, fz + 3.05), 12, 1.2), ("FACULTY OF ENGINEERING", (36.5, 12.0, fz + 0.45), 8, 1.0)]

# tower cap over stair core and rounded SE tower ----------------------
(cx1, cz1), (cx2, cz2) = W((1010, 348)), W((1116, 414))
P.append([round((cx1 + cx2) / 2, 2), 100, round((cz1 + cz2) / 2, 2), round(cz2 - cz1 + 3, 2), 8, round(cx2 - cx1 + 3, 2), 90, STY["slate"], GR, "TowerCap", 2])
rx, rz = W((1098, 676))
P.append([round(rx, 2), 50, round(rz, 2), 68, 13, 13, 0, STY["sandstone"], GD, "RoundTower", 1, 90])
P.append([round(rx, 2), 84.5, round(rz, 2), 1, 17, 17, 0, STY["slate"], GD, "RoundTowerRoof", 1, 90])
# louvres + glazing strip on central block face above atrium
lz = W((0, ATRIUM[2]))[1] + 0.6
for zx1, zx2 in ((420, 520), (560, 660)):
    box(GD, "Louvre", W((zx1, 0))[0], W((zx2, 0))[0], 70, 75, lz, lz + 0.3, "slate")
box(GD, "GlazingStrip", W((300, 0))[0], W((312, 0))[0], 50, 78, lz, lz + 0.3, "glass")

# forecourt paving -------------------------------------------------
GF_ = grp(("MVB", "Exterior", "Forecourt"))
fzf = W((0, 663))[1] + 1.4
box(GF_, "EntrancePaving", W((760, 0))[0], W((1000, 0))[0], 0, 0.15, fzf, 40, "pavement")
box(GF_, "FrontPaving", W((480, 0))[0], W((1120, 0))[0], 0, 0.12, W((0, 700))[1] + 1, 40, "pavement")

# ---------------- section 1 interior ----------------
GI = ("MVB", "Interior", "GroundFloor")
SIGNS = []; LIGHTS = []
walls = []   # (group, name, a_world, b_world)
def roomgrp(name, kind):
    return grp(GI + (("Rooms" if kind == "room" else "Circulation"), name))
for name, kind, fst, poly in ROOMS:
    g = roomgrp(name, kind)
    pw = [W(p) for p in poly]
    m = rast_c(pw).astype(bool)
    for x1, x2, z1, z2 in greedy(m):
        box(g, "Floor", x1, x2, 0.05, 0.25, z1, z2, fst)
    cells = np.argwhere(m)
    if len(cells):
        ci, cj = cells.mean(0)
        LIGHTS.append([g, round(RX0 + cj + 0.5, 2), 15.6, round(RZ0 + ci + 0.5, 2), round(min(60, 16 + math.sqrt(len(cells))), 1)])
    if kind == "room":
        for k in range(len(pw)):
            walls.append((g, pw[k], pw[(k + 1) % len(pw)]))
for owner, seg_ in EXTRA_WALLS:
    walls.append((roomgrp(owner, "corridor"), W(seg_[0]), W(seg_[1])))
# dedupe identical segments
seen = set(); W2 = []
for g, a, b in walls:
    key = tuple(sorted([(round(a[0], 1), round(a[1], 1)), (round(b[0], 1), round(b[1], 1))]))
    if key in seen:
        continue
    seen.add(key); W2.append((g, a, b))
for g, a, b in W2:
    for pa, pb, dr in cut(a, b):
        if dr:
            seg(g, "DoorLintel", pa, pb, 13.5 if abs(pa[1] - W((0, 660))[1]) < 0.3 else 9.5, 16, 0.7, "iwall")
        else:
            seg(g, "Wall", pa, pb, 0, 16, 0.7, "iwall")
# exterior wall door cut at main entrance: handled in Luau by removing/splitting the exterior wall piece that covers the door
GSx = grp(GI + ("SectionEdges",))
for a, b in SECTION_EDGES:
    seg(GSx, "SectionEdge (next section)", W(a), W(b), 0, 16, 0.4, "section")
# void marker + balustrade
gv = roomgrp("Foyer", "corridor")
(vx1, vz1), (vx2, vz2) = W((VOID[0], VOID[2])), W((VOID[1], VOID[3]))
box(gv, "VoidFloor (open later to lower ground)", vx1, vx2, 0.06, 0.27, vz1, vz2, "void")
box(gv, "Balustrade", vx1 - 0.2, vx1 + 0.2, 0.25, 3.8, vz1, vz2, "balustrade")
box(gv, "Balustrade", vx1, vx2, 0.25, 3.8, vz2 - 0.2, vz2 + 0.2, "balustrade")
# signs
for name, kind, fst, poly in ROOMS:
    if kind != "room" or name in ("Entrance Lobby",):
        continue
# sign per door on corridor side: put sign above door, offset both sides (simple)
for (px, pz), w, lab in DW:
    if lab:
        SIGNS.append([round(px, 2), round(pz, 2), lab])

lifts = [W((x, LIFT_WALL_ZY)) for x in LIFT_X]
ret = W(RETURN_PT)

out = dict(rects=RECTS, vault=VAULT, gS=GS, gR=GR, styles=STYLES, groups=[list(g) for g in GROUPS], parts=P, win=WIN, lights=LIGHTS,
           lifts=[[round(x, 2), round(z + 0.7, 2)] for x, z in lifts], ret=[round(ret[0], 2), round(ret[1], 2)],
           extsigns=SIGNS_EXT, signs=SIGNS, doors=[[round(p[0], 2), round(p[1], 2), w, lab] for p, w, lab in DW],
           foot=[[round(x, 2), round(z, 2)] for x, z in FW])
json.dump(out, open(sys.argv[1], "w"), separators=(",", ":"))
print("parts", len(P), "winstrips", len(WIN), "lights", len(LIGHTS))
print("world bbox x", min(xs), max(xs), "z", min(zs), max(zs))
print("entrance bay x", ex1, ex2, "front z", ez)
print("lifts", lifts, "return", ret)
