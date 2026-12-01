# Chorégraphie du coup de poing (incluse par build_punch_anims.py).
# Chaque pose est décrite par des CIBLES, en studs, dans le repère du HumanoidRootPart (axes Roblox : X droite,
# Y haut, -Z devant ; le sac est à z -3,3, sa face avant vers z -2,2) :
#   root = déplacement du bassin, hips / chest / head = rotations (pitch, yaw, roll en degrés ; yaw négatif =
#   côté droit en arrière = garde orthodoxe), R / L = poings, RF / LF = pieds (centre du pied ; sol à y -2,85).
# Bras ET jambes sont résolus par IK (épaule + coude, hanche + genou) : les appuis restent plantés pendant que le
# corps se déplace, les poings vont exactement où on les veut.

GROUND = -2.85
IDLE = {}  # pose de repos (toutes articulations à zéro)

def _ik(pose, upper, lower, end_part, target, lower_range, reg=2e-5):
    tgt = Vector(target)
    x = list(channel(pose, upper)) + [channel(pose, lower)[0]]
    x0 = list(x)
    lo, hi = lower_range
    def clampk(v): return min(max(v, lo), hi)
    def loss(v):
        p = dict(pose); p[upper] = (v[0], v[1], v[2]); p[lower] = (clampk(v[3]), 0, 0)
        w, _ = fk15(p)
        return (w[end_part].translation - tgt).length_squared + reg * sum((a - b) ** 2 for a, b in zip(v, x0))
    cur, step = loss(x), 10.0
    for _ in range(500):
        g = []
        for i in range(4):
            e = list(x); e[i] += 0.5
            g.append((loss(e) - cur) / 0.5)
        n = math.sqrt(sum(c * c for c in g)) or 1
        cand = [x[i] - step * g[i] / n for i in range(4)]
        lc = loss(cand)
        if lc < cur:
            x, cur, step = cand, lc, step * 1.25
        else:
            step *= 0.5
            if step < 0.005:
                break
    pose[upper] = (x[0], x[1], x[2]); pose[lower] = (clampk(x[3]), 0, 0)

def _flat_foot(pose, side, toe):
    """Pied à plat (ou sur la pointe : toe > 0) et orienté comme le bassin."""
    w, _ = fk15(pose)
    hips_yaw = pose.get("LowerTorso", (0, 0, 0))[1]
    desired = rot((-toe, hips_yaw, 0)).to_3x3()
    local = w[side + "LowerLeg"].to_3x3().inverted() @ desired
    e = local.to_euler("ZYX")  # matrice = Rx @ Ry @ Rz, comme rot()
    pose[side + "Foot"] = (math.degrees(e.x), math.degrees(e.y), math.degrees(e.z))

def make(root=(0, 0, 0), hips=(0, 0, 0), chest=(0, 0, 0), head=(0, 0, 0), R=None, L=None, RF=None, LF=None,
         Rtoe=0, Ltoe=0, Rhand=(0, 0, 0), Lhand=(0, 0, 0), seed=None):
    p = dict(seed or {})
    p["root"] = root
    p["LowerTorso"] = hips
    p["UpperTorso"] = chest
    p["Head"] = head
    p["RightHand"] = Rhand
    p["LeftHand"] = Lhand
    if RF: _ik(p, "RightUpperLeg", "RightLowerLeg", "RightFoot", RF, (-150, 0))
    if LF: _ik(p, "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", LF, (-150, 0))
    if R: _ik(p, "RightUpperArm", "RightLowerArm", "RightHand", R, (0, 150))
    if L: _ik(p, "LeftUpperArm", "LeftLowerArm", "LeftHand", L, (0, 150))
    if RF: _flat_foot(p, "Right", Rtoe)
    if LF: _flat_foot(p, "Left", Ltoe)
    return p

# appuis de la garde orthodoxe : pied gauche devant, pied droit derrière, écartés
LF0, RF0 = (-0.6, GROUND, -0.8), (0.8, GROUND, 0.75)

STANCE = make(root=(0, -0.38, 0), hips=(0, -32, 0), chest=(-10, -8, 0), head=(8, 38, 0),
              R=(0.42, 1.0, -0.75), L=(-0.3, 1.05, -1.35), RF=RF0, LF=LF0, Rtoe=10)
BOUNCE = make(root=(0.1, -0.12, 0), hips=(0, -30, 2), chest=(-8, -8, -2), head=(6, 36, 2),
              R=(0.45, 1.25, -0.7), L=(-0.28, 1.3, -1.3), RF=(0.8, GROUND + 0.1, 0.75), LF=(-0.6, GROUND + 0.05, -0.8), Rtoe=25, Ltoe=12,
              seed=STANCE)
SWAY = make(root=(-0.12, -0.3, 0.05), hips=(0, -36, -2), chest=(-10, -10, 3), head=(10, 40, -3),
            R=(0.38, 0.95, -0.8), L=(-0.35, 1.0, -1.4), RF=RF0, LF=LF0, Rtoe=10, seed=STANCE)

# --- PRÉPARATION : épaules qui se relâchent, petits sauts, gants qui se touchent, roulement du cou, mise en garde
LOOSE = make(root=(0, -0.05, 0), hips=(0, 0, 0), chest=(-4, 0, 0), head=(4, 0, 0),
             R=(1.35, -0.7, -0.15), L=(-1.35, -0.7, -0.15), RF=(0.5, GROUND, 0), LF=(-0.5, GROUND, 0))
SHAKE = make(root=(0, -0.3, 0), hips=(0, 6, 0), chest=(-8, 4, 8), head=(-6, -10, 14),
             R=(1.45, -0.35, 0.25), L=(-1.25, -0.9, -0.35), RF=(0.5, GROUND, 0), LF=(-0.5, GROUND, 0), seed=LOOSE)
HOP = make(root=(0, 0.45, 0), hips=(0, -6, 0), chest=(-2, -4, -6), head=(8, 6, -10),
           R=(1.2, -0.95, -0.1), L=(-1.4, -0.5, 0.15), RF=(0.5, GROUND + 0.35, 0.05), LF=(-0.5, GROUND + 0.35, -0.05),
           Rtoe=35, Ltoe=35, seed=LOOSE)
LAND = make(root=(0, -0.55, 0), hips=(0, 0, 0), chest=(-14, 0, 0), head=(12, 0, 0),
            R=(1.15, -0.4, -0.5), L=(-1.15, -0.4, -0.5), RF=(0.5, GROUND, 0), LF=(-0.5, GROUND, 0), seed=LOOSE)
TAP = make(root=(0, -0.25, 0), hips=(0, 0, 0), chest=(-16, 0, 0), head=(14, 0, 0),
           R=(0.12, 0.85, -1.55), L=(-0.12, 0.85, -1.55), RF=(0.5, GROUND, 0), LF=(-0.5, GROUND, 0), seed=LAND)
APART = make(root=(0, -0.15, 0), hips=(0, 0, 0), chest=(-6, 0, 0), head=(4, 0, 0),
             R=(0.75, 1.25, -0.95), L=(-0.75, 1.25, -0.95), RF=(0.5, GROUND, 0), LF=(-0.5, GROUND, 0), seed=TAP)
NECK_L = make(root=(0, -0.2, 0), hips=(0, -4, 0), chest=(-6, -6, 0), head=(14, -28, -28),
              R=(0.55, 1.15, -0.95), L=(-0.55, 1.15, -0.95), RF=(0.5, GROUND, 0), LF=(-0.5, GROUND, 0), seed=APART)
NECK_R = make(root=(0, -0.2, 0), hips=(0, 4, 0), chest=(-6, 6, 0), head=(-12, 26, 28),
              R=(0.55, 1.15, -0.95), L=(-0.55, 1.15, -0.95), RF=(0.5, GROUND, 0), LF=(-0.5, GROUND, 0), seed=APART)
STEP_MID = make(root=(0, -0.2, -0.2), hips=(0, -18, 0), chest=(-8, -6, 0), head=(6, 22, 0),
                R=(0.45, 1.05, -0.8), L=(-0.3, 1.1, -1.25), RF=(0.7, GROUND, 0.45), LF=(-0.58, GROUND + 0.4, -0.5), Ltoe=20, seed=STANCE)

# --- JAB (gauche) : pas d'appel, bras qui claque, épaule qui protège le menton, tête hors de l'axe
JAB_LOAD = make(root=(0, -0.55, 0.18), hips=(0, -42, 0), chest=(-8, -18, 0), head=(10, 48, 0),
                R=(0.4, 1.05, -0.7), L=(-0.38, 0.85, -1.0), RF=RF0, LF=LF0, Rtoe=10, seed=STANCE)
JAB_HIT = make(root=(-0.1, -0.5, -0.75), hips=(0, -58, 0), chest=(-20, -26, -6), head=(14, 62, -4),
               R=(0.32, 1.25, -1.2), L=(-0.05, 1.08, -2.65), RF=(0.78, GROUND, 0.2), LF=(-0.6, GROUND, -1.6), Rtoe=30, seed=JAB_LOAD)
JAB_OVER = make(root=(-0.12, -0.52, -0.82), hips=(0, -62, 0), chest=(-23, -30, -7), head=(15, 64, -5),
                R=(0.32, 1.25, -1.25), L=(-0.06, 1.02, -2.82), RF=(0.78, GROUND, 0.2), LF=(-0.6, GROUND, -1.6), Rtoe=30, seed=JAB_HIT)
JAB_BACK = make(root=(0, -0.42, -0.2), hips=(0, -38, 0), chest=(-12, -10, 0), head=(9, 42, 0),
                R=(0.42, 1.05, -0.8), L=(-0.3, 1.1, -1.45), RF=(0.8, GROUND, 0.55), LF=(-0.6, GROUND, -1.1), Rtoe=15, seed=JAB_HIT)

# --- CROSS (droit) : poids en arrière, rotation complète des hanches, talon arrière qui pivote
CROSS_LOAD = make(root=(0.1, -0.6, 0.25), hips=(0, -58, 0), chest=(-6, -26, 0), head=(10, 66, 0),
                  R=(0.7, 0.95, -0.35), L=(-0.3, 1.1, -1.3), RF=RF0, LF=LF0, Rtoe=5, seed=STANCE)
CROSS_HIT = make(root=(-0.1, -0.48, -0.85), hips=(0, 38, 0), chest=(-22, 18, 4), head=(14, -6, 0),
                 R=(0.0, 1.08, -2.75), L=(-0.4, 1.25, -1.0), RF=(0.55, GROUND + 0.12, 0.35), LF=(-0.6, GROUND, -1.45),
                 Rtoe=55, seed=CROSS_LOAD)
CROSS_OVER = make(root=(-0.14, -0.5, -0.92), hips=(0, 48, 0), chest=(-25, 24, 5), head=(15, -12, 0),
                  R=(-0.08, 1.02, -2.9), L=(-0.42, 1.25, -0.95), RF=(0.55, GROUND + 0.12, 0.35), LF=(-0.6, GROUND, -1.45),
                  Rtoe=60, seed=CROSS_HIT)
CROSS_BACK = make(root=(0, -0.42, -0.3), hips=(0, -26, 0), chest=(-12, -8, 0), head=(9, 34, 0),
                  R=(0.42, 1.05, -0.8), L=(-0.3, 1.08, -1.4), RF=(0.8, GROUND, 0.5), LF=(-0.6, GROUND, -1.2), Rtoe=15, seed=CROSS_HIT)

# --- UPPERCUT SAUTÉ : accroupi profond, détente explosive, poing vers le ciel, jambes repliées, réception
UP_SQUAT = make(root=(0.25, -1.05, -0.15), hips=(-8, -52, -10), chest=(-28, -16, -14), head=(22, 52, 10),
                R=(0.7, -0.45, -0.85), L=(-0.3, 0.75, -1.25), RF=(0.8, GROUND, 0.55), LF=(-0.6, GROUND, -1.0), Rtoe=20, seed=STANCE)
UP_HIT = make(root=(0, 0.15, -0.65), hips=(6, 22, 6), chest=(12, 18, 10), head=(-12, -8, 0),
              R=(0.15, 2.2, -1.95), L=(-0.45, 1.05, -0.8), RF=(0.7, GROUND + 0.3, 0.2), LF=(-0.55, GROUND + 0.2, -1.05),
              Rtoe=50, Ltoe=40, seed=UP_SQUAT)
UP_AIR = make(root=(0, 1.35, -0.8), hips=(14, 30, 8), chest=(18, 20, 10), head=(-24, -10, 0),
              R=(0.22, 3.75, -1.35), L=(-0.6, 1.2, -0.55), RF=(0.55, -1.55, -0.2), LF=(-0.5, -1.75, -1.15),
              Rtoe=30, Ltoe=30, seed=UP_HIT)
UP_PEAK = make(root=(0, 1.15, -0.85), hips=(10, 26, 4), chest=(14, 16, 6), head=(-20, -8, 0),
               R=(0.2, 3.55, -1.25), L=(-0.6, 1.1, -0.55), RF=(0.6, -1.7, -0.1), LF=(-0.5, -1.9, -1.15),
               Rtoe=20, Ltoe=20, seed=UP_AIR)
UP_LAND = make(root=(0, -0.8, -0.7), hips=(0, -20, 0), chest=(-22, -6, 0), head=(14, 24, 0),
               R=(0.5, 0.9, -1.0), L=(-0.35, 0.95, -1.5), RF=(0.8, GROUND, -0.05), LF=(-0.6, GROUND, -1.55), Rtoe=10, seed=STANCE)
UP_END = make(root=(0, -0.4, -0.45), hips=(0, -32, 0), chest=(-10, -8, 0), head=(8, 38, 0),
              R=(0.42, 1.0, -1.2), L=(-0.3, 1.05, -1.8), RF=(0.8, GROUND, 0.3), LF=(-0.6, GROUND, -1.25), Rtoe=10, seed=UP_LAND)

# --- CHARGE : torsion complète, poing armé loin derrière, bras avant qui vise le sac, tremblement de puissance
CHARGE = make(root=(0.15, -0.6, 0.35), hips=(0, -88, 0), chest=(6, -38, 0), head=(6, 112, 0),
              R=(1.15, 0.95, 1.75), L=(-0.25, 1.35, -2.35), RF=(0.95, GROUND, 1.05), LF=(-0.6, GROUND, -1.25), Rtoe=8, seed=STANCE)
CHARGE_B = make(root=(0.18, -0.68, 0.4), hips=(0, -92, -2), chest=(8, -40, 2), head=(6, 114, 0),
                R=(1.2, 0.9, 1.85), L=(-0.22, 1.3, -2.4), RF=(0.95, GROUND, 1.05), LF=(-0.6, GROUND, -1.25), Rtoe=8, seed=CHARGE)

# --- COUP FINAL : fente profonde, détente complète de la torsion, jambe arrière qui s'envole, pose de héros
FIN_LOAD = make(root=(0.2, -0.78, 0.6), hips=(0, -108, 0), chest=(10, -46, 0), head=(4, 128, 0),
                R=(1.3, 0.75, 2.1), L=(-0.3, 1.25, -2.3), RF=(0.95, GROUND, 1.05), LF=(-0.6, GROUND, -1.25), Rtoe=5, seed=CHARGE)
FIN_HIT = make(root=(0, -0.62, -1.45), hips=(-6, 56, 0), chest=(-32, 26, 4), head=(20, -36, 0),
               R=(0.0, 0.95, -3.65), L=(-0.75, 0.25, -0.5), RF=(0.55, GROUND + 0.75, 1.65), LF=(-0.6, GROUND, -2.45),
               Rtoe=60, seed=FIN_LOAD)
FIN_OVER = make(root=(-0.05, -0.66, -1.55), hips=(-8, 68, 0), chest=(-36, 30, 5), head=(22, -40, 0),
                R=(-0.1, 0.9, -3.8), L=(-0.8, 0.2, -0.45), RF=(0.5, GROUND + 0.95, 1.8), LF=(-0.6, GROUND, -2.45),
                Rtoe=60, seed=FIN_HIT)
FIN_HOLD = make(root=(0, -0.7, -1.4), hips=(-6, 60, 0), chest=(-30, 26, 4), head=(18, -34, 0),
                R=(0.0, 0.95, -3.65), L=(-0.75, 0.25, -0.5), RF=(0.55, GROUND + 0.35, 1.6), LF=(-0.6, GROUND, -2.45),
                Rtoe=50, seed=FIN_HIT)
REC_MID = make(root=(0, -0.3, -0.8), hips=(0, 10, 0), chest=(-8, 6, -6), head=(6, 8, 10),
               R=(0.9, 0.15, -0.6), L=(-0.9, 0.2, -0.7), RF=(0.6, GROUND, 0.6), LF=(-0.6, GROUND, -1.7), seed=FIN_HOLD)
REC_END = make(root=(0, -0.38, -0.5), hips=(0, -32, 0), chest=(-10, -8, 0), head=(8, 38, 0),
               R=(0.42, 1.0, -1.25), L=(-0.3, 1.05, -1.85), RF=(0.8, GROUND, 0.25), LF=(-0.6, GROUND, -1.3), Rtoe=10, seed=REC_MID)

# clé = (temps, pose, courbe du segment qui ARRIVE à cette clé)
CLIPS = {
    "Prep": dict(length=1.5, loop=False, prio=2, keys=[
        (0, LOOSE, None), (0.18, SHAKE, "quad_inout"), (0.34, HOP, "quint_out"), (0.46, LAND, "quad_in"),
        (0.66, TAP, "back_out"), (0.8, APART, "quint_inout"), (0.98, NECK_L, "quint_inout"), (1.14, NECK_R, "quint_inout"),
        (1.32, STEP_MID, "quint_inout"), (1.5, STANCE, "back_out")]),
    "Guard": dict(length=0.8, loop=True, prio=2, keys=[
        (0, STANCE, None), (0.2, BOUNCE, "quad_inout"), (0.4, SWAY, "quad_inout"), (0.6, BOUNCE, "quad_inout"), (0.8, STANCE, "quad_inout")]),
    "Jab": dict(length=0.6, loop=False, prio=3, hit=0.28, keys=[
        (0, STANCE, None), (0.16, JAB_LOAD, "quint_inout"), (0.28, JAB_HIT, "back_out"), (0.36, JAB_OVER, "quad_out"),
        (0.6, JAB_BACK, "quint_inout")]),
    "Cross": dict(length=0.7, loop=False, prio=3, hit=0.3, keys=[
        (0, JAB_BACK, None), (0.17, CROSS_LOAD, "quint_inout"), (0.3, CROSS_HIT, "back_out"), (0.39, CROSS_OVER, "quad_out"),
        (0.7, CROSS_BACK, "quint_inout")]),
    "Uppercut": dict(length=1.3, loop=False, prio=3, hit=0.42, keys=[
        (0, CROSS_BACK, None), (0.25, UP_SQUAT, "quint_inout"), (0.42, UP_HIT, "back_out"), (0.62, UP_AIR, "quad_out"),
        (0.82, UP_PEAK, "quad_inout"), (1.04, UP_LAND, "quad_in"), (1.3, UP_END, "back_out")]),
    "Charge": dict(length=1.2, loop=True, prio=3, keys=[
        (0, CHARGE, None), (0.3, CHARGE_B, "quad_inout"), (0.45, CHARGE, "linear"), (0.55, CHARGE_B, "linear"),
        (0.9, CHARGE_B, "quad_inout"), (1.2, CHARGE, "quad_inout")]),
    "Final": dict(length=1.4, loop=False, prio=4, hit=0.45, keys=[
        (0, CHARGE, None), (0.24, FIN_LOAD, "quint_inout"), (0.45, FIN_HIT, "back_out"), (0.62, FIN_OVER, "quad_out"),
        (1.4, FIN_HOLD, "quint_inout")]),
    "Recover": dict(length=0.9, loop=False, prio=4, keys=[
        (0, FIN_HOLD, None), (0.45, REC_MID, "quint_inout"), (0.9, REC_END, "back_out")]),
}
