"""Gerakan pemain v4: kerangka FK + IK kaki, pinggul berputar, kurva Hermite (bukan interpolasi linear)."""
import math
from mathutils import Vector, Matrix

PEL_H, HIPDZ, THIGH, SHIN = 0.97, -0.05, 0.44, 0.43
TAU = 2 * math.pi
NEUTRAL = dict(lean=0.0, twist=0.0, side=0.0, hip=(0.0, 0.0), knee=(0.06, 0.06), toe=(0.0, 0.0), sh=(0.0, 0.0), ab=(0.32, 0.32),
               el=(0.2, 0.2), shz=(0.0, 0.0), head=0.0, hyaw=0.0, drop=0.0, spread=0.105, pel_fwd=0.0, pel_lat=0.0,
               pyaw=0.0, proll=0.0, air=0.0, ik=None, fyaw=(0.0, 0.0), fist=0.42, _gait=False)

def to_world(v):  # local (fwd, left, up) -> blender (x=left, y=-fwd, z=up)
    return Vector((v.y, -v.x, v.z))

def _rot(yaw=0.0, pitch=0.0, roll=0.0):
    return (Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(pitch, 3, "Y") @ Matrix.Rotation(roll, 3, "X"))

def skeleton(P):
    P = dict(NEUTRAL, **P)
    spread = P["spread"]
    pel = Vector((P["pel_fwd"], P["pel_lat"], PEL_H - P["drop"]))
    Rp = _rot(P["pyaw"], 0.0, P["proll"])
    Ry = _rot(P["pyaw"])
    U3 = _rot(P["pyaw"] + P["twist"], P["lean"], P["side"] + P["proll"] * 0.5)
    def U(v): return pel + U3 @ Vector(v)
    J = {"pel": pel, "waist": U((0, 0, 0.17)), "chest": U((0, 0, 0.42)), "neck": U((0, 0, 0.6))}
    # head stays steadier than the chest
    hrot = _rot(P["pyaw"] + P["twist"] * 0.45 + P["hyaw"], P["lean"] * 0.55 + P["head"], P["side"] * 0.4)
    J["head"] = J["neck"] + hrot @ Vector((0.02, 0, 0.145))
    J["crown"] = J["head"] + hrot @ Vector((0, 0, 0.2))
    fwd_lo = Ry @ Vector((1, 0, 0))
    for i, s in enumerate((1, -1)):
        hip = pel + Rp @ Vector((0, s * spread, HIPDZ))
        if P["ik"]:
            f, l, z = P["ik"][i]
            ank = Vector((f, l, z))
            d = ank - hip; L = d.length
            Lmax = (THIGH + SHIN) * 0.999
            if L > Lmax: ank = hip + d.normalized() * Lmax; d = ank - hip; L = Lmax
            u = d.normalized()
            v = fwd_lo - u * fwd_lo.dot(u); v.normalize()
            ca = max(-1.0, min(1.0, (THIGH ** 2 + L ** 2 - SHIN ** 2) / (2 * THIGH * L)))
            sa_ = math.sqrt(max(0.0, 1 - ca * ca))
            knee = hip + THIGH * (u * ca + v * sa_)
            pitch = P["toe"][i]
            fy = _rot(P["fyaw"][i])
            toe = ank + 0.19 * (fy @ Vector((math.cos(pitch), 0, -math.sin(pitch) - 0.25)).normalized())
        else:
            a, k = P["hip"][i], P["knee"][i]
            knee = hip + THIGH * (Ry @ Vector((math.sin(a), 0, -math.cos(a))))
            sa = a - k
            ank = knee + SHIN * (Ry @ Vector((math.sin(sa), 0, -math.cos(sa))))
            fa = sa + math.pi / 2 - P["toe"][i]
            toe = ank + 0.19 * (Ry @ Vector((math.sin(fa), 0, -math.cos(fa))))
        J["hip%d" % i], J["knee%d" % i], J["ank%d" % i], J["toe%d" % i] = hip, knee, ank, toe
    for i, s in enumerate((1, -1)):
        sh_, b, e = P["sh"][i], P["ab"][i], P["el"][i]
        sh = U((0, s * 0.19, 0.53 + P["shz"][i]))
        d1 = U3 @ Vector((math.sin(sh_) * math.cos(b), s * math.sin(b), -math.cos(sh_) * math.cos(b)))
        se = sh_ + e
        d2 = U3 @ Vector((math.sin(se) * math.cos(b * 0.6), s * math.sin(b * 0.6), -math.cos(se) * math.cos(b * 0.6)))
        el = sh + 0.28 * d1; wr = el + 0.25 * d2; hand = wr + 0.09 * (d2 + U3 @ Vector((0, 0, -0.08))).normalized()
        J["sh%d" % i], J["el%d" % i], J["wr%d" % i], J["hand%d" % i] = sh, el, wr, hand
    J["_fwd_up"] = U3 @ Vector((1, 0, 0)); J["_lat_up"] = U3 @ Vector((0, 1, 0)); J["_lat_lo"] = Rp @ Vector((0, 1, 0))
    J["_air"] = Vector((0, 0, P["air"]))
    return {k: to_world(v) if k != "_air" else v for k, v in J.items()}

def frame(h, t, ref):
    y = (t - h).normalized()
    z = ref - y * ref.dot(y)
    if z.length < 1e-4: z = Vector((0, 0, 1)) - y * y.z
    z.normalize(); x = y.cross(z)
    M = Matrix((x, y, z)).transposed().to_4x4(); M.translation = h
    return M

# ---------------------------------------------------------------- curves
def P_(**kw):
    p = dict(NEUTRAL); p.update(kw); return p

def _get(P, k):
    return P.get(k, NEUTRAL[k])

def hermite_keys(keys, t):
    """Catmull-Rom (non-uniform) through keyed poses: smooth velocity through every key."""
    ts = [k[0] for k in keys]
    if t <= ts[0]: return keys[0][1]
    if t >= ts[-1]: return keys[-1][1]
    i = max(j for j in range(len(ts) - 1) if ts[j] <= t)
    t0, t1 = ts[i], ts[i + 1]; h = t1 - t0; u = (t - t0) / h
    h00 = 2 * u ** 3 - 3 * u ** 2 + 1; h10 = u ** 3 - 2 * u ** 2 + u; h01 = -2 * u ** 3 + 3 * u ** 2; h11 = u ** 3 - u ** 2
    out = {}
    names = set(NEUTRAL) - {"ik"}
    for k in names:
        def val(j):
            return _get(keys[j][1], k)
        p0, p1 = val(i), val(i + 1)
        def tang(j):
            if j == 0 or j == len(keys) - 1:
                return None
            a, b = val(j - 1), val(j + 1); dt = ts[j + 1] - ts[j - 1]
            if isinstance(a, tuple): return tuple((y - x) / dt for x, y in zip(a, b))
            return (b - a) / dt
        m0, m1 = tang(i), tang(i + 1)
        if isinstance(p0, tuple):
            m0 = m0 or tuple(0.0 for _ in p0); m1 = m1 or tuple(0.0 for _ in p0)
            out[k] = tuple(h00 * a + h10 * h * ma + h01 * b + h11 * h * mb for a, b, ma, mb in zip(p0, p1, m0, m1))
        else:
            m0 = m0 or 0.0; m1 = m1 or 0.0
            out[k] = h00 * p0 + h10 * h * m0 + h01 * p1 + h11 * h * m1
    return out

# ---------------------------------------------------------------- idle: ready stance, weight shift, breathing, light bounce
def pose_idle(t):
    ph = TAU * t
    shift = math.sin(ph)
    breath = math.sin(2 * ph)
    bounce = 0.5 + 0.5 * math.cos(4 * ph)
    return P_(ik=((0.09, 0.165, 0.086), (-0.03, -0.165, 0.086)), toe=(0.05, 0.05), fyaw=(0.2, -0.25),
              pel_lat=0.03 * shift, pel_fwd=0.015 * math.sin(ph + 1.0), drop=0.085 + 0.012 * bounce,
              proll=-0.045 * shift, pyaw=-0.06 + 0.04 * math.sin(ph + 0.6),
              lean=0.2 + 0.018 * breath, side=0.04 * shift, twist=0.07 * math.sin(ph + 0.4),
              head=-0.06 + 0.03 * math.sin(2 * ph + 0.8), hyaw=0.28 * math.sin(ph + 1.4),
              sh=(0.14 + 0.05 * math.sin(ph + 2.0), 0.08 + 0.04 * math.sin(ph + 0.4)), ab=(0.42 + 0.02 * breath, 0.4 + 0.02 * breath),
              el=(0.5 + 0.06 * math.sin(ph + 2.4), 0.58 + 0.05 * math.sin(ph + 0.7)), fist=0.38 + 0.04 * math.sin(ph),
              shz=(0.01 * breath, 0.01 * breath))

# ---------------------------------------------------------------- run / jog family
def _leg(ph, stride, base, swing_k, stance_k):
    a = base + stride * math.sin(ph) + 0.1 * stride * math.sin(2 * ph - 0.6)
    k = 0.22 + stance_k * max(0.0, math.sin(ph - math.pi / 2)) + swing_k * max(0.0, math.cos(ph + 0.65)) ** 2
    toe = 0.55 * max(0.0, math.sin(ph - 3.6)) ** 2 - 0.25 * max(0.0, math.cos(ph + 0.3))
    return a, k, toe

def _gait(t, stride, lean, swing_k, stance_k, arm, head, ab, el0, yaw, bob):
    ph = TAU * t
    aL, kL, tL = _leg(ph, stride, 0.14, swing_k, stance_k)
    aR, kR, tR = _leg(ph + math.pi, stride, 0.14, swing_k, stance_k)
    s = math.sin(ph)
    swL, swR = -arm * s, arm * s
    return P_(hip=(aL, aR), knee=(kL, kR), toe=(tL, tR),
              pyaw=-yaw * s, twist=2.0 * yaw * s, proll=0.05 * math.sin(2 * ph + 0.9), side=-0.03 * math.sin(2 * ph + 0.9),
              lean=lean + 0.025 * math.sin(2 * ph + 1.2), head=head - lean * 0.35, hyaw=-0.6 * yaw * s,
              sh=(swL, swR), ab=(ab, ab), el=(el0 + 0.45 * max(0.0, swL / arm), el0 + 0.45 * max(0.0, swR / arm)),
              shz=(0.02 * max(0.0, swL), 0.02 * max(0.0, swR)), fist=0.62, air=bob * max(0.0, math.sin(2 * ph - 2.2)))

def pose_run_v5(t):
    return _gait(t, 0.7, 0.3, 1.55, 0.32, 0.88, -0.05, 0.16, 1.2, 0.15, 0.035)

# ---------------------------------------------------------------- v6: langkah IK tanpa kaki meluncur
# Telapak kaki menapak diam di lantai selama fase tumpu dan bergerak mundur dengan kecepatan tetap
# relatif terhadap pinggul, jadi jarak per siklus = L / beta. Semua siklus 24 bingkai supaya bisa
# dicampur selaras di AnimationTree Godot.
GAIT_N = 24

def _ease(x):
    return 0.5 - 0.5 * math.cos(math.pi * x)

def _ik_gait(t, L, beta, lift, drop, bob, lean, arm, el0, ab, yaw, head, spread=0.105, walk=False, kickup=0.0, fist=0.62, reach=None):
    feet = []
    toes = []
    fwdness = []
    for i in (0, 1):
        u = (t + 0.5 * i) % 1.0
        if u < beta:
            s_ = u / beta
            x = L / 2 - L * s_
            z = 0.086 + 0.11 * max(0.0, s_ - 0.72) / 0.28 * (0.6 if walk else 1.0)   # tumit naik saat menolak
            pitch = -0.22 + 0.22 * min(1.0, s_ / 0.25) + (0.75 if not walk else 0.45) * max(0.0, s_ - 0.6) / 0.4
        else:
            w = (u - beta) / (1.0 - beta)
            x = -L / 2 + L * _ease(min(1.0, w * 1.08))
            prof = math.sin(math.pi * min(1.0, w) ** 0.75)
            z = 0.086 + 0.11 * (1 - min(1.0, w * 4)) + lift * prof + kickup * math.sin(math.pi * min(1.0, w * 1.7)) * (1 - w)
            x -= kickup * 0.45 * math.sin(math.pi * min(1.0, w * 1.7)) * (1 - w)
            pitch = 0.75 * (1 - w) ** 2 - 0.22 * _ease(w)
        if reach is not None:
            rx, rz, rw = reach(i, u)
            x += rx; z += rz
        side = 1 if i == 0 else -1
        feet.append((x, side * spread, z))
        toes.append(pitch)
        fwdness.append(x / (L / 2))
    # pinggul: run paling rendah di tengah tumpu, jalan paling tinggi di tengah tumpu
    ph2 = math.cos(4 * math.pi * (t - beta / 2))
    d = drop + (-bob if walk else bob) * ph2
    c = math.cos(TAU * t)
    swL, swR = -arm * fwdness[0], -arm * fwdness[1]
    return P_(ik=tuple(feet), toe=tuple(toes), fyaw=(0.06, -0.06), drop=d,
              pyaw=-yaw * c, twist=2.0 * yaw * c, proll=0.045 * math.sin(4 * math.pi * t + 0.9), side=-0.02 * math.sin(4 * math.pi * t + 0.9),
              lean=lean + 0.02 * ph2, head=head - lean * 0.35, hyaw=-0.6 * yaw * c,
              sh=(swL, swR), ab=(ab, ab), el=(el0 + 0.35 * max(0.0, swL / max(arm, 0.01)), el0 + 0.35 * max(0.0, swR / max(arm, 0.01))),
              shz=(0.02 * max(0.0, swL), 0.02 * max(0.0, swR)), fist=fist, _gait=True)

def pose_walk(t):
    return _ik_gait(t, 0.6, 0.58, 0.07, 0.065, 0.014, 0.06, 0.38, 0.45, 0.3, 0.08, -0.08, walk=True, fist=0.4)

def pose_jog(t):
    return _ik_gait(t, 0.72, 0.25, 0.12, 0.1, 0.03, 0.22, 0.85, 1.25, 0.18, 0.13, -0.02, spread=0.095, kickup=0.12)

def pose_sprint(t):
    return _ik_gait(t, 0.8, 0.2, 0.15, 0.12, 0.035, 0.34, 1.15, 1.35, 0.16, 0.16, 0.02, spread=0.09, kickup=0.2, fist=0.7)

TOUCH_T = 0.48   # kaki kanan (indeks 1) menyentuh bola tepat sebelum menapak
def _dribble_reach(i, u):
    if i != 1:
        return (0.0, 0.0, 0.0)
    w = math.exp(-((((u - 0.97 + 0.5) % 1.0) - 0.5) / 0.07) ** 2)
    return (0.16 * w, 0.03 * w, 0.0)

def pose_dribble(t):
    P = _ik_gait(t, 0.68, 0.26, 0.09, 0.11, 0.022, 0.24, 0.5, 0.95, 0.5, 0.1, 0.3, kickup=0.06, reach=_dribble_reach)
    return P

# ---------------------------------------------------------------- kick (keyed, Catmull-Rom)
READY = P_(lean=0.2, hip=(0.3, 0.25), knee=(0.45, 0.5), sh=(0.2, 0.1), ab=(0.3, 0.3), el=(0.8, 0.8), drop=0.06, spread=0.13)
KEYS_KICK = [
    (0.00, P_(lean=0.28, hip=(-0.35, 0.55), knee=(1.0, 0.35), toe=(0.3, -0.1), sh=(0.5, -0.5), ab=(0.25, 0.25), el=(1.3, 1.3), head=0.1, pyaw=0.08, twist=-0.15)),
    (0.16, P_(lean=0.22, hip=(0.5, -0.4), knee=(0.3, 0.9), toe=(-0.15, 0.35), sh=(-0.3, 0.45), ab=(0.6, 0.45), el=(1.0, 1.0), head=0.2, pyaw=-0.05, twist=0.1, drop=0.03)),
    (0.32, P_(lean=0.04, side=-0.14, hip=(0.18, -0.85), knee=(0.48, 1.95), toe=(0.0, 0.6), sh=(0.35, -0.45), ab=(1.2, 0.75), el=(0.55, 0.9), head=0.32, hyaw=-0.1, pyaw=0.28, twist=0.32, drop=0.09, proll=0.06)),
    (0.42, P_(lean=-0.04, side=-0.16, hip=(0.16, 0.6), knee=(0.5, 0.5), toe=(0.0, 0.25), sh=(0.25, -0.2), ab=(1.25, 0.9), el=(0.5, 0.7), head=0.34, pyaw=-0.08, twist=-0.08, drop=0.1, proll=0.04)),
    (0.55, P_(lean=-0.2, side=-0.1, hip=(0.12, 1.5), knee=(0.35, 0.2), toe=(0.2, 0.5), sh=(-0.35, 0.65), ab=(0.6, 0.95), el=(0.7, 0.5), head=0.1, pyaw=-0.36, twist=-0.32, drop=0.04, air=0.05)),
    (0.68, P_(lean=0.12, hip=(-0.25, 0.45), knee=(0.75, 0.55), toe=(0.2, 0.0), sh=(-0.1, 0.25), ab=(0.5, 0.6), el=(0.9, 0.8), head=0.0, pyaw=-0.15, twist=-0.05, drop=0.07)),
    (0.84, P_(lean=0.24, hip=(0.32, 0.2), knee=(0.55, 0.55), sh=(0.25, 0.1), ab=(0.32, 0.3), el=(0.85, 0.8), drop=0.08, spread=0.13)),
    (1.00, READY),
]
def pose_kick(t): return hermite_keys(KEYS_KICK, t)

# ---------------------------------------------------------------- celebration: run in, jump, fist pump, arms wide
KEYS_CELEB = [
    (0.00, READY),
    (0.10, P_(lean=0.25, hip=(0.6, -0.4), knee=(0.4, 1.2), sh=(-0.6, 0.6), ab=(0.2, 0.2), el=(1.3, 1.3), drop=0.04, pyaw=-0.1, twist=0.2)),
    (0.20, P_(lean=0.3, hip=(0.45, 0.45), knee=(1.0, 1.0), sh=(-0.6, -0.6), ab=(0.3, 0.3), el=(0.6, 0.6), drop=0.2, head=0.15)),
    (0.30, P_(fist=0.12, lean=-0.18, hip=(0.05, -0.25), knee=(0.15, 0.7), toe=(0.6, 0.6), sh=(2.9, 2.9), ab=(0.45, 0.45), el=(0.15, 0.15), head=-0.4, air=0.32)),
    (0.40, P_(fist=0.15, lean=-0.1, hip=(0.1, -0.1), knee=(0.3, 0.5), toe=(0.3, 0.3), sh=(2.7, 2.6), ab=(0.5, 0.5), el=(0.25, 0.25), head=-0.3, air=0.12)),
    (0.48, P_(fist=0.4, lean=0.25, hip=(0.5, 0.45), knee=(0.9, 0.9), sh=(1.6, 1.4), ab=(0.5, 0.5), el=(0.4, 0.4), drop=0.18, head=0.05)),
    (0.60, P_(fist=1.0, lean=0.18, twist=0.25, hip=(0.4, 0.2), knee=(0.7, 0.8), sh=(1.2, 0.2), ab=(0.25, 0.6), el=(2.3, 0.9), drop=0.13, head=0.1, hyaw=0.2)),
    (0.68, P_(fist=1.0, lean=0.28, twist=0.3, hip=(0.5, 0.25), knee=(0.85, 0.9), sh=(0.35, 0.2), ab=(0.3, 0.6), el=(2.4, 0.9), drop=0.17, head=0.18, hyaw=0.2)),
    (0.76, P_(fist=1.0, lean=0.15, twist=0.22, hip=(0.4, 0.2), knee=(0.7, 0.8), sh=(1.25, 0.2), ab=(0.25, 0.6), el=(2.3, 0.9), drop=0.13, head=0.08, hyaw=0.2)),
    (0.84, P_(fist=1.0, lean=0.28, twist=0.28, hip=(0.5, 0.25), knee=(0.85, 0.9), sh=(0.35, 0.2), ab=(0.3, 0.6), el=(2.4, 0.9), drop=0.17, head=0.18)),
    (0.93, P_(fist=0.25, lean=-0.12, hip=(0.12, 0.1), knee=(0.2, 0.25), sh=(0.6, 0.6), ab=(1.45, 1.45), el=(0.15, 0.15), head=-0.3, drop=0.02, spread=0.15)),
    (1.00, P_(fist=0.25, lean=-0.1, hip=(0.12, 0.1), knee=(0.2, 0.25), sh=(0.5, 0.5), ab=(1.4, 1.4), el=(0.2, 0.2), head=-0.25, drop=0.03, spread=0.15)),
]
def pose_celeb(t): return hermite_keys(KEYS_CELEB, t)

ANIMS = [("diam", pose_idle, 96, True), ("jalan", pose_walk, GAIT_N, True), ("lari", pose_jog, GAIT_N, True), ("sprint", pose_sprint, GAIT_N, True), ("giring", pose_dribble, GAIT_N, True),
         ("tendang", pose_kick, 50, False), ("selebrasi", pose_celeb, 80, False)]
