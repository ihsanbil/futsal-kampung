"""Animasi gocek (trik) pemain futsal.

Tiap trik ditulis sebagai kunci waktu (detik) dalam kerangka awal trik (x = depan, y = kiri, z = atas):
  root  (x, y, yaw)     posisi dan arah pinggul di lantai
  L, R  (x, y, z)       pergelangan kaki kiri/kanan di dunia (kaki menapak = diam di tempat)
  toe   (kiri, kanan)   jinjit (+ ujung kaki turun)
  fyaw  (kiri, kanan)   arah telapak di dunia
  dan parameter badan anim_lib (lean, side, twist, pyaw, drop, sh, ab, el, head, hyaw, ...)
Bola: kunci (t, (x, y, z)) bergerak lurus di antara sentuhan; (t, (x, y, z), h) melambung parabola.
Kurva Catmull-Rom, kecuali dua kunci yang sama: ditahan diam persis (kaki menapak tidak meluncur).
Hasilnya: pose per bingkai untuk Blender + lintasan akar dan bola per bingkai untuk Godot.
"""
import math

FPS = 30
R_B = 0.11
FZ = 0.086
BODY = ["lean", "side", "twist", "pyaw", "proll", "drop", "head", "hyaw", "sh", "ab", "el", "shz", "fist", "air"]
DEF = dict(root=(0.0, 0.0, 0.0), toe=(0.0, 0.0), fyaw=(0.05, -0.05), lean=0.22, side=0.0, twist=0.0, pyaw=0.0, proll=0.0,
           drop=0.1, head=0.22, hyaw=0.0, sh=(0.1, 0.1), ab=(0.45, 0.45), el=(0.9, 0.9), shz=(0.0, 0.0), fist=0.5, air=0.0)


def _vec(v):
    return tuple(v) if isinstance(v, (tuple, list)) else (v,)


def _same(a, b):
    return all(abs(x - y) < 1e-9 for x, y in zip(a, b))


TUPLE = {"root", "L", "R", "toe", "fyaw", "sh", "ab", "el", "shz"}


def channel(keys, name, t):
    pts = [(k[0], _vec(k[1][name])) for k in keys if name in k[1]]
    if not pts:
        return DEF[name]
    if t <= pts[0][0]:
        out = pts[0][1]
    elif t >= pts[-1][0]:
        out = pts[-1][1]
    else:
        i = max(j for j in range(len(pts) - 1) if pts[j][0] <= t)
        (t0, p0), (t1, p1) = pts[i], pts[i + 1]
        if _same(p0, p1):
            out = p0
        else:
            h = t1 - t0
            u = (t - t0) / h

            def tang(j):
                if j <= 0 or j >= len(pts) - 1:
                    return tuple(0.0 for _ in pts[j][1])
                a, b, c = pts[j - 1][1], pts[j][1], pts[j + 1][1]
                if _same(a, b) or _same(b, c):
                    return tuple(0.0 for _ in b)
                dt = pts[j + 1][0] - pts[j - 1][0]
                return tuple((z - x) / dt for x, z in zip(a, c))
            m0, m1 = tang(i), tang(i + 1)
            h00 = 2 * u ** 3 - 3 * u ** 2 + 1; h10 = u ** 3 - 2 * u ** 2 + u
            h01 = -2 * u ** 3 + 3 * u ** 2; h11 = u ** 3 - u ** 2
            out = tuple(h00 * a + h10 * h * ma + h01 * b + h11 * h * mb for a, b, ma, mb in zip(p0, p1, m0, m1))
    return out if name in TUPLE else out[0]


def ball_at(bkeys, t):
    if t <= bkeys[0][0]:
        return bkeys[0][1]
    for i in range(len(bkeys) - 1):
        t0, p0 = bkeys[i][0], bkeys[i][1]
        t1, p1 = bkeys[i + 1][0], bkeys[i + 1][1]
        if t <= t1:
            u = (t - t0) / (t1 - t0)
            x = p0[0] + (p1[0] - p0[0]) * u
            y = p0[1] + (p1[1] - p0[1]) * u
            z = p0[2] + (p1[2] - p0[2]) * u
            if len(bkeys[i + 1]) > 2:
                z += 4 * bkeys[i + 1][2] * u * (1 - u)
            return (x, y, z)
    return bkeys[-1][1]


def pose(trick, t):
    """Pose anim_lib dalam kerangka akar (pinggul) pada waktu t."""
    keys = trick["keys"]
    rx, ry, ryaw = channel(keys, "root", t)
    c, s = math.cos(-ryaw), math.sin(-ryaw)
    ik = []
    for n in ("L", "R"):
        fx, fy, fz = channel(keys, n, t)
        dx, dy = fx - rx, fy - ry
        ik.append((c * dx - s * dy, s * dx + c * dy, fz))
    fy_ = channel(keys, "fyaw", t)
    P = dict(ik=tuple(ik), toe=channel(keys, "toe", t), fyaw=(fy_[0] - ryaw, fy_[1] - ryaw))
    for k in BODY:
        P[k] = channel(keys, k, t)
    return P


def frames(trick):
    n = int(round(trick["dur"] * FPS))
    out = []
    for f in range(n + 1):
        t = f / FPS
        rx, ry, ryaw = channel(trick["keys"], "root", t)
        out.append(dict(t=t, root=(rx, ry, ryaw), ball=ball_at(trick["ball"], t)))
    return n, out


def mirror(trick, name):
    def mk(d):
        o = {}
        for k, v in d.items():
            if k == "root":
                o[k] = (v[0], -v[1], -v[2])
            elif k in ("L", "R"):
                o["R" if k == "L" else "L"] = (v[0], -v[1], v[2])
            elif k == "fyaw":
                o[k] = (-v[1], -v[0])
            elif k in ("toe", "sh", "ab", "el", "shz"):
                o[k] = (v[1], v[0])
            elif k in ("side", "twist", "pyaw", "proll", "hyaw"):
                o[k] = -v
            else:
                o[k] = v
        return o
    m = dict(trick)
    m["name"] = name
    m["keys"] = [(t, mk(d)) for t, d in trick["keys"]]
    m["ball"] = [tuple([b[0], (b[1][0], -b[1][1], b[1][2])] + list(b[2:])) for b in trick["ball"]]
    m["exit"] = (trick["exit"][0], -trick["exit"][1], trick["exit"][2])
    return m


# ----------------------------------------------------------------------------------- trik
# Semua mulai dari pemain yang menggiring pelan (~2 m/s), bola 0,45 m di depan.
ARMS_OUT = dict(sh=(0.15, 0.1), ab=(0.75, 0.7), el=(0.7, 0.7))

STEPOVER = dict(name="trik_stepover_ka", dur=1.0, release=0.72, free=False,
    # setelah sentuhan terakhir bola bergerak (depan, kiri) m/s; yaw akhir = arah lari baru
    exit=(2.4, 1.8, 0.0),
    keys=[
        (0.00, dict(root=(0.0, 0.0, 0.0), L=(0.12, 0.11, FZ), R=(-0.16, -0.11, 0.15), toe=(0.0, 0.35), fyaw=(0.08, -0.05),
                    lean=0.24, drop=0.1, sh=(-0.35, 0.4), ab=(0.3, 0.3), el=(1.0, 1.0), head=0.25)),
        (0.07, dict(L=(0.12, 0.11, FZ))),
        (0.16, dict(root=(0.30, 0.0, 0.0), R=(0.30, -0.07, 0.13), toe=(0.0, 0.3), lean=0.26)),
        (0.21, dict(L=(0.40, 0.16, FZ + 0.08))),
        (0.26, dict(R=(0.60, 0.11, 0.21), fyaw=(0.1, 0.2), pyaw=0.12, side=-0.05)),
        (0.29, dict(L=(0.50, 0.14, FZ), toe=(0.0, 0.55))),
        (0.35, dict(R=(0.82, 0.03, 0.31), fyaw=(0.1, -0.2), toe=(0.0, 0.6), drop=0.12, pyaw=0.0)),
        (0.38, dict(root=(0.50, -0.06, -0.15), **ARMS_OUT)),
        (0.43, dict(R=(0.84, -0.22, 0.21), fyaw=(0.1, -0.45), side=0.12, pyaw=-0.2, twist=-0.1)),
        (0.51, dict(R=(0.72, -0.34, FZ), toe=(0.0, 0.0), fyaw=(0.1, -0.5))),
        (0.55, dict(root=(0.58, -0.14, -0.25), side=0.2, drop=0.17, lean=0.3, pyaw=-0.28, twist=-0.12, hyaw=-0.15,
                    sh=(0.35, -0.1), ab=(0.9, 0.55), el=(0.6, 0.9))),
        (0.57, dict(L=(0.50, 0.14, FZ))),
        (0.66, dict(L=(0.66, -0.04, 0.13), toe=(0.3, 0.0), fyaw=(-0.45, -0.5), side=0.05)),
        (0.70, dict(root=(0.70, -0.10, 0.0))),
        (0.72, dict(L=(0.73, -0.13, 0.10), fyaw=(-0.55, -0.45), pyaw=0.05, twist=0.1)),
        (0.74, dict(R=(0.72, -0.34, FZ))),
        (0.82, dict(L=(0.92, 0.10, 0.13), toe=(0.2, 0.4), side=-0.1, lean=0.3, sh=(0.4, -0.45), ab=(0.4, 0.4), el=(1.2, 1.2))),
        (0.85, dict(root=(0.88, 0.04, 0.3), R=(0.95, -0.17, 0.16), fyaw=(0.2, 0.0), pyaw=0.15, hyaw=0.1)),
        (0.91, dict(L=(1.03, 0.22, FZ), toe=(0.0, 0.4), fyaw=(0.45, 0.2))),
        (1.00, dict(root=(1.10, 0.20, 0.5), R=(1.30, 0.06, 0.15), fyaw=(0.5, 0.45), L=(1.03, 0.22, FZ), toe=(0.1, 0.35),
                    lean=0.26, side=-0.03, pyaw=0.0, twist=0.0, drop=0.1, hyaw=0.0, sh=(0.45, -0.35), ab=(0.3, 0.3), el=(1.0, 1.0))),
    ],
    ball=[(0.0, (0.45, 0.0, R_B)), (0.15, (0.60, 0.0, R_B)), (0.30, (0.70, 0.0, R_B)), (0.50, (0.78, 0.01, R_B)),
          (0.72, (0.83, 0.02, R_B)), (1.0, (1.50, 0.52, R_B))])

# Elastico: luar kaki kanan mendorong bola ke kanan, lalu kaki melingkar dan bagian dalam menarik ke kiri.
ELASTICO = dict(name="trik_elastico_ka", dur=0.8, release=0.4, free=False, exit=(2.6, 2.5, 0.0),
    keys=[
        (0.00, dict(root=(0.0, 0.0, 0.0), L=(0.12, 0.11, FZ), R=(-0.16, -0.11, 0.15), toe=(0.0, 0.35), fyaw=(0.08, -0.05),
                    lean=0.24, drop=0.1, sh=(-0.35, 0.4), ab=(0.3, 0.3), el=(1.0, 1.0), head=0.25)),
        (0.06, dict(L=(0.12, 0.11, FZ))),
        (0.14, dict(root=(0.26, 0.0, 0.0), R=(0.30, -0.12, 0.11), toe=(0.0, 0.2))),
        (0.18, dict(L=(0.36, 0.13, FZ + 0.06))),
        (0.22, dict(R=(0.52, -0.08, 0.10), fyaw=(0.1, 0.35), side=-0.06, pyaw=0.1)),     # luar kaki di sisi kiri-belakang bola
        (0.24, dict(L=(0.42, 0.14, FZ))),
        (0.28, dict(root=(0.40, -0.04, -0.08), R=(0.58, -0.22, 0.10), fyaw=(0.1, 0.3), side=0.12, pyaw=-0.15,
                    sh=(0.3, -0.1), ab=(0.85, 0.6), el=(0.6, 0.9), drop=0.15)),
        (0.33, dict(R=(0.70, -0.30, 0.12), fyaw=(0.1, 0.1), toe=(0.0, 0.3))),             # kaki melingkar ke kanan bola
        (0.40, dict(R=(0.70, -0.13, 0.10), fyaw=(0.1, -0.6), pyaw=0.05)),                 # bagian dalam menarik ke kiri
        (0.42, dict(root=(0.48, -0.04, 0.05), L=(0.42, 0.14, FZ))),
        (0.50, dict(R=(0.70, 0.08, 0.14), side=-0.12, pyaw=0.25, twist=0.15, sh=(0.45, -0.4), ab=(0.4, 0.5), el=(1.1, 1.1))),
        (0.55, dict(L=(0.62, 0.38, FZ + 0.08), toe=(0.3, 0.3), fyaw=(0.6, -0.3))),
        (0.62, dict(R=(0.62, 0.05, FZ), toe=(0.3, 0.0), fyaw=(0.6, 0.3), lean=0.32)),
        (0.64, dict(L=(0.80, 0.52, FZ))),
        (0.70, dict(root=(0.74, 0.30, 0.75))),
        (0.80, dict(root=(0.90, 0.50, 0.75), L=(0.80, 0.52, FZ), R=(1.0, 0.55, 0.16), toe=(0.3, 0.35), fyaw=(0.75, 0.75),
                    lean=0.3, side=0.0, pyaw=0.0, twist=0.0, sh=(-0.4, 0.45), ab=(0.3, 0.3), el=(1.0, 1.0), drop=0.11)),
    ],
    ball=[(0.0, (0.45, 0.0, R_B)), (0.22, (0.66, 0.0, R_B)), (0.33, (0.72, -0.10, R_B)), (0.40, (0.76, -0.12, R_B)),
          (0.80, (0.76 + 0.4 * 2.6, -0.12 + 0.4 * 2.5, R_B))])

# Roulette: telapak kanan menarik bola sambil berputar 360 derajat ke kanan, telapak kiri meneruskan.
ROULETTE = dict(name="trik_roulette_ka", dur=1.1, release=0.82, free=False, exit=(2.3, -1.2, 0.0),
    keys=[
        (0.00, dict(root=(0.0, 0.0, 0.0), L=(0.12, 0.11, FZ), R=(-0.16, -0.11, 0.15), toe=(0.0, 0.35), fyaw=(0.08, -0.05),
                    lean=0.24, drop=0.1, sh=(-0.35, 0.4), ab=(0.3, 0.3), el=(1.0, 1.0), head=0.25)),
        (0.06, dict(L=(0.12, 0.11, FZ))),
        (0.15, dict(root=(0.24, 0.0, 0.0), L=(0.30, 0.14, FZ + 0.06))),
        (0.22, dict(L=(0.40, 0.17, FZ), R=(0.38, -0.06, 0.24), toe=(0.0, 0.1), fyaw=(0.1, 0.0), lean=0.16)),
        (0.30, dict(root=(0.36, 0.0, -0.3), R=(0.48, -0.02, 0.30), toe=(0.0, 0.2), fyaw=(-0.2, -0.3),          # telapak di atas bola
                    **ARMS_OUT, drop=0.12)),
        (0.36, dict(L=(0.40, 0.17, FZ))),
        (0.44, dict(root=(0.42, 0.0, -1.3), R=(0.40, 0.08, 0.22), fyaw=(-0.9, -1.3), toe=(0.0, 0.05),          # tarik ke belakang
                    lean=0.12, sh=(0.5, 0.3), ab=(0.9, 1.0), el=(0.6, 0.6), head=0.15)),
        (0.48, dict(L=(0.40, 0.17, FZ + 0.04))),
        (0.54, dict(root=(0.48, -0.06, -2.4), R=(0.52, -0.18, FZ), toe=(0.0, 0.0), fyaw=(-2.2, -2.4),          # kaki kanan menapak
                    L=(0.40, 0.17, 0.2), lean=0.14)),
        (0.62, dict(L=(0.66, 0.10, 0.25), fyaw=(-3.3, -2.4), toe=(0.15, 0.0), pyaw=0.1)),                      # telapak kiri di bola
        (0.70, dict(root=(0.60, -0.22, -3.6), R=(0.52, -0.18, FZ))),
        (0.80, dict(L=(0.80, -0.04, 0.2), fyaw=(-4.6, -3.0), toe=(0.0, 0.0), lean=0.2, pyaw=0.0)),
        (0.86, dict(root=(0.76, -0.32, -5.0), R=(0.70, -0.42, FZ + 0.08), fyaw=(-5.4, -4.6))),
        (0.92, dict(L=(0.86, -0.20, FZ), toe=(0.0, 0.3))),
        (1.00, dict(root=(0.94, -0.42, -5.9), R=(1.06, -0.55, FZ))),
        (1.10, dict(root=(1.12, -0.52, -2 * math.pi + 0.0), L=(0.86, -0.20, FZ + 0.05), R=(1.06, -0.55, FZ),
                    fyaw=(-6.2, -6.3), toe=(0.3, 0.0), lean=0.26, sh=(-0.35, 0.4), ab=(0.3, 0.3), el=(1.0, 1.0), drop=0.1, head=0.22)),
    ],
    ball=[(0.0, (0.45, 0.0, R_B)), (0.30, (0.58, 0.0, R_B)), (0.44, (0.50, 0.10, R_B)), (0.62, (0.74, 0.04, R_B)),
          (0.82, (0.88, -0.10, R_B)), (1.10, (0.88 + 0.28 * 2.3, -0.10 - 0.28 * 1.2, R_B))])

# Tarik balik: telapak kanan menarik bola ke belakang, badan berbalik 180 derajat ke kiri.
DRAGBACK = dict(name="trik_tarikbalik_ka", dur=0.85, release=0.42, free=False, exit=(-2.6, 0.2, 0.0),
    keys=[
        (0.00, dict(root=(0.0, 0.0, 0.0), L=(0.12, 0.11, FZ), R=(-0.16, -0.11, 0.15), toe=(0.0, 0.35), fyaw=(0.08, -0.05),
                    lean=0.24, drop=0.1, sh=(-0.35, 0.4), ab=(0.3, 0.3), el=(1.0, 1.0), head=0.25)),
        (0.06, dict(L=(0.12, 0.11, FZ))),
        (0.16, dict(root=(0.24, 0.0, 0.0), L=(0.32, 0.15, FZ + 0.05), R=(0.25, -0.1, 0.18))),
        (0.22, dict(L=(0.38, 0.16, FZ), lean=0.1, drop=0.08)),
        (0.28, dict(R=(0.50, -0.02, 0.30), toe=(0.0, 0.25), fyaw=(0.08, 0.0), lean=0.05, **ARMS_OUT)),    # telapak di bola
        (0.34, dict(root=(0.30, 0.0, 0.2))),
        (0.42, dict(R=(0.26, 0.0, 0.22), toe=(0.0, 0.0), lean=0.0, pyaw=0.3, head=0.3)),                 # tarik
        (0.43, dict(L=(0.38, 0.16, FZ))),
        (0.52, dict(root=(0.22, 0.04, 1.6), L=(0.30, 0.20, FZ + 0.05), fyaw=(1.2, 0.5), R=(0.16, -0.12, 0.15), pyaw=0.0)),
        (0.60, dict(L=(0.12, 0.18, FZ), fyaw=(2.4, 1.6), R=(0.08, -0.12, FZ + 0.04))),
        (0.66, dict(root=(0.08, 0.06, 2.9))),
        (0.72, dict(R=(-0.12, 0.0, FZ), fyaw=(2.6, 3.0), toe=(0.0, 0.0), lean=0.3, sh=(0.4, -0.4), ab=(0.3, 0.3), el=(1.1, 1.1))),
        (0.76, dict(L=(0.12, 0.18, FZ))),
        (0.85, dict(root=(-0.20, 0.06, math.pi), L=(-0.38, 0.0, 0.15), R=(-0.12, 0.0, FZ), toe=(0.3, 0.1), fyaw=(3.1, 3.1),
                    lean=0.28, side=0.0, drop=0.1, sh=(0.4, -0.4), ab=(0.3, 0.3), el=(1.0, 1.0), head=0.22)),
    ],
    ball=[(0.0, (0.45, 0.0, R_B)), (0.28, (0.62, 0.0, R_B)), (0.42, (0.36, 0.0, R_B)), (0.85, (0.36 - 0.43 * 2.6, 0.08, R_B))])

# Kolong (nutmeg): sentuhan cepat ujung kaki kanan lurus ke depan (lewat kolong lawan), badan memutar ke kanan.
KOLONG = dict(name="trik_kolong", dur=0.7, release=0.3, free=True, exit=(6.5, 0.0, 0.0),
    keys=[
        (0.00, dict(root=(0.0, 0.0, 0.0), L=(0.12, 0.11, FZ), R=(-0.16, -0.11, 0.15), toe=(0.0, 0.35), fyaw=(0.08, -0.05),
                    lean=0.24, drop=0.1, sh=(-0.35, 0.4), ab=(0.3, 0.3), el=(1.0, 1.0), head=0.25)),
        (0.06, dict(L=(0.12, 0.11, FZ))),
        (0.14, dict(root=(0.22, 0.04, 0.1), L=(0.30, 0.18, FZ + 0.06), side=-0.08)),     # kecoh sedikit ke kiri
        (0.20, dict(L=(0.40, 0.18, FZ), R=(0.20, -0.08, 0.16), toe=(0.0, 0.3))),
        (0.30, dict(R=(0.52, -0.02, 0.11), toe=(0.0, 0.7), fyaw=(0.1, 0.0), lean=0.3, **ARMS_OUT)),   # sentuh
        (0.34, dict(root=(0.40, 0.0, -0.1))),
        (0.40, dict(R=(0.78, -0.12, 0.15), side=0.1, pyaw=-0.15)),
        (0.44, dict(L=(0.40, 0.18, FZ))),
        (0.48, dict(R=(0.92, -0.42, FZ), toe=(0.0, 0.2), fyaw=(0.1, -0.4))),            # langkah ke kanan memutari lawan
        (0.56, dict(root=(0.80, -0.35, -0.2), L=(0.98, -0.12, FZ + 0.1), toe=(0.3, 0.0), fyaw=(0.2, -0.3))),
        (0.62, dict(L=(1.25, -0.28, FZ))),
        (0.70, dict(root=(1.25, -0.48, -0.1), L=(1.25, -0.28, FZ), R=(1.45, -0.56, 0.16), toe=(0.0, 0.35), fyaw=(0.0, -0.1),
                    lean=0.32, side=0.0, pyaw=0.0, sh=(-0.4, 0.45), ab=(0.3, 0.3), el=(1.0, 1.0), drop=0.1)),
    ],
    ball=[(0.0, (0.45, 0.0, R_B)), (0.30, (0.62, 0.0, R_B)), (0.70, (0.62 + 0.4 * 6.5, 0.0, R_B))])

# Angkat bola melewati kepala: kaki kiri menggulirkan bola ke betis kanan, tumit kanan mencungkil ke depan.
RAINBOW = dict(name="trik_angkat", dur=0.95, release=0.52, free=True, exit=(1.4, 0.0, 7.6),
    keys=[
        (0.00, dict(root=(0.0, 0.0, 0.0), L=(0.12, 0.11, FZ), R=(-0.16, -0.11, 0.15), toe=(0.0, 0.35), fyaw=(0.08, -0.05),
                    lean=0.24, drop=0.1, sh=(-0.35, 0.4), ab=(0.3, 0.3), el=(1.0, 1.0), head=0.25)),
        (0.06, dict(L=(0.12, 0.11, FZ))),
        (0.18, dict(root=(0.32, 0.0, 0.0), R=(0.62, -0.05, FZ), toe=(0.0, 0.0), fyaw=(0.08, 0.0), lean=0.2)),   # kanan di depan bola
        (0.24, dict(L=(0.36, 0.01, 0.11), toe=(0.45, 0.0), lean=0.16, **ARMS_OUT)),
        (0.30, dict(R=(0.62, -0.05, FZ))),
        (0.34, dict(L=(0.48, -0.01, 0.20), fyaw=(-0.3, 0.0))),                                               # gulir bola ke betis kanan
        (0.38, dict(L=(0.40, 0.08, FZ), toe=(0.0, 0.0), fyaw=(0.1, 0.0), root=(0.42, 0.03, 0.0))),
        (0.46, dict(R=(0.28, -0.05, 0.38), toe=(0.0, -0.5), lean=0.4, head=0.1, sh=(0.6, 0.6), ab=(0.9, 0.9), el=(0.5, 0.5))),
        (0.52, dict(root=(0.48, 0.02, 0.0), R=(0.18, -0.06, 0.55), toe=(0.0, -0.4))),                         # tumit mencungkil
        (0.62, dict(R=(0.32, -0.09, 0.32), head=-0.35, lean=0.2)),
        (0.70, dict(root=(0.62, 0.0, 0.0), R=(0.66, -0.11, FZ), toe=(0.0, 0.0), head=-0.45, lean=0.1)),
        (0.72, dict(L=(0.40, 0.08, FZ))),
        (0.84, dict(L=(0.85, 0.12, FZ + 0.12), toe=(0.4, 0.0), R=(0.66, -0.11, FZ))),
        (0.95, dict(root=(0.95, 0.0, 0.0), L=(1.12, 0.11, FZ + 0.03), R=(0.80, -0.11, 0.14), toe=(0.1, 0.4), fyaw=(0.05, -0.05),
                    lean=0.3, head=-0.3, sh=(0.45, -0.4), ab=(0.3, 0.3), el=(1.0, 1.0), drop=0.08)),
    ],
    ball=[(0.0, (0.45, 0.0, R_B)), (0.24, (0.50, -0.03, R_B)), (0.34, (0.53, -0.04, 0.28)), (0.46, (0.36, -0.04, 0.50)),
          (0.52, (0.24, -0.04, 0.70)), (0.95, (0.24 + 0.43 * 1.4, -0.04, 0.70 + 0.43 * 7.6 - 0.5 * 9.8 * 0.43 ** 2))])

# Geser: bola digulir telapak kanan ke kiri lalu dipindah ke kaki kiri, badan bergeser satu langkah ke kiri.
GESER = dict(name="trik_geser_ka", dur=0.7, release=0.45, free=False, exit=(2.0, 1.6, 0.0),
    keys=[
        (0.00, dict(root=(0.0, 0.0, 0.0), L=(0.12, 0.11, FZ), R=(-0.16, -0.11, 0.15), toe=(0.0, 0.35), fyaw=(0.08, -0.05),
                    lean=0.24, drop=0.1, sh=(-0.35, 0.4), ab=(0.3, 0.3), el=(1.0, 1.0), head=0.25)),
        (0.06, dict(L=(0.12, 0.11, FZ))),
        (0.16, dict(root=(0.24, 0.0, 0.0), L=(0.34, 0.16, FZ + 0.05), R=(0.30, -0.10, 0.16))),
        (0.22, dict(L=(0.40, 0.18, FZ))),
        (0.28, dict(R=(0.52, -0.02, 0.26), toe=(0.0, 0.15), fyaw=(0.1, 0.4), drop=0.14, **ARMS_OUT)),       # telapak di bola
        (0.36, dict(root=(0.38, 0.12, 0.1), R=(0.50, 0.18, 0.24), side=-0.12)),                                # gulir ke kiri
        (0.40, dict(L=(0.40, 0.18, FZ + 0.05))),
        (0.46, dict(L=(0.52, 0.42, FZ + 0.06), R=(0.42, 0.08, FZ), toe=(0.2, 0.0), fyaw=(0.2, 0.2))),          # kiri menerima, kanan menapak
        (0.52, dict(L=(0.62, 0.50, FZ), side=-0.06)),
        (0.60, dict(root=(0.56, 0.40, 0.5))),
        (0.70, dict(root=(0.70, 0.50, 0.6), L=(0.62, 0.50, FZ), R=(0.78, 0.48, 0.15), toe=(0.0, 0.35), fyaw=(0.6, 0.6),
                    lean=0.28, side=0.0, drop=0.1, sh=(-0.4, 0.45), ab=(0.3, 0.3), el=(1.0, 1.0))),
    ],
    ball=[(0.0, (0.45, 0.0, R_B)), (0.28, (0.62, 0.0, R_B)), (0.45, (0.62, 0.30, R_B)), (0.70, (0.62 + 0.25 * 2.0, 0.30 + 0.25 * 1.6, R_B))])

BASE = [STEPOVER, ELASTICO, ROULETTE, DRAGBACK, GESER]
TRICKS = []
for tr in BASE:
    TRICKS.append(tr)
    TRICKS.append(mirror(tr, tr["name"].replace("_ka", "_ki")))
TRICKS += [KOLONG, RAINBOW]


def anims():
    """Entri untuk anim_lib.ANIMS: (nama, fungsi pose t 0..1, jumlah bingkai, berulang)."""
    out = []
    for tr in TRICKS:
        n = int(round(tr["dur"] * FPS))
        out.append((tr["name"], (lambda tt, tr=tr: pose(tr, tt * tr["dur"])), n, False))
    return out


def export_paths():
    """Lintasan akar dan bola per bingkai untuk Godot (depan, kiri, atas; yaw ke kiri positif)."""
    data = {}
    for tr in TRICKS:
        n, fr = frames(tr)
        data[tr["name"]] = dict(dur=tr["dur"], fps=FPS, release=tr["release"], free=tr["free"], exit=list(tr["exit"]),
                                root=[[round(v, 4) for v in f["root"]] for f in fr],
                                ball=[[round(v, 4) for v in f["ball"]] for f in fr])
    return data
