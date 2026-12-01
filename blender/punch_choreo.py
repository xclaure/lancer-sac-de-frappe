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
    lo, hi = lower_range
    def clampk(v): return min(max(v, lo), hi)
    seed = list(channel(pose, upper)) + [channel(pose, lower)[0]]
    leg = lo < 0  # genou : se plie vers l'arrière (angle négatif) ; coude : vers l'avant (positif)
    # plusieurs départs, membre déjà plié : un membre tendu est une impasse pour la descente de gradient
    starts = [seed, [25, 0, 0, -60] if leg else [45, 0, 0, 70], [-35, 0, 0, -90] if leg else [100, 0, 0, 30],
              [70, 0, 0, -110] if leg else [-30, 0, 0, 110]]
    best, best_loss = None, None
    for x in starts:
        x = list(x); x0 = list(seed)
        def loss(v):
            p = dict(pose); p[upper] = (v[0], v[1], v[2]); p[lower] = (clampk(v[3]), 0, 0)
            w, _ = fk15(p)
            return (w[end_part].translation - tgt).length_squared + reg * sum((a - b) ** 2 for a, b in zip(v, x0))
        cur, step = loss(x), 12.0
        for _ in range(400):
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
        if best_loss is None or cur < best_loss:
            best, best_loss = x, cur
    x = best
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
    # contrôle : cible inatteignable (> 0,15 stud d'écart) -> signalée dans IK_MISS
    w, _ = fk15(p)
    for part, tgt in (("RightHand", R), ("LeftHand", L), ("RightFoot", RF), ("LeftFoot", LF)):
        if tgt:
            d = (w[part].translation - Vector(tgt)).length
            if d > 0.15:
                IK_MISS.append((len(IK_MISS), part, round(d, 2), tuple(round(c, 2) for c in w[part].translation)))
    return p
IK_MISS = []


# =====================================================================================================
# POSES v5 (ample, façon anime / jeu de combat). Règles appliquées (référence : animationreference.org) :
#  - anticipation 0,15-0,3 s, FRAPPE EN ~2 IMAGES (0,07 s), contact bref, récupération longue avec dépassement ;
#  - le bassin et les pieds portent la force : vrai pas / fente vers la cible, transfert de poids visible ;
#  - ligne d'action du bassin et du buste d'abord, le poing arrive en dernier (décalage des clés : LAG).
# Le sac est centré à z -3,3 (face avant vers z -2), à hauteur y ~ 0,9.
# =====================================================================================================
LF0, RF0 = (-0.65, GROUND, -0.85), (0.85, GROUND, 0.8)

STANCE = make(root=(0, -0.45, 0), hips=(0, -34, 0), chest=(-12, -10, 0), head=(10, 42, 0),
              R=(0.42, 1.0, -0.75), L=(-0.3, 1.08, -1.4), RF=RF0, LF=LF0, Rtoe=12)
BOUNCE = make(root=(0.22, -0.05, 0.05), hips=(0, -28, 5), chest=(-8, -6, -6), head=(6, 36, 5),
              R=(0.5, 1.35, -0.65), L=(-0.25, 1.4, -1.3), RF=(0.85, GROUND + 0.2, 0.8), LF=(-0.65, GROUND + 0.12, -0.85),
              Rtoe=35, Ltoe=25, seed=STANCE)
SWAY = make(root=(-0.25, -0.5, 0.1), hips=(0, -42, -5), chest=(-14, -14, 7), head=(12, 46, -6),
            R=(0.34, 0.9, -0.85), L=(-0.4, 0.95, -1.45), RF=RF0, LF=LF0, Rtoe=12, seed=STANCE)

# --- PRÉPARATION : épaules qui roulent, deux sauts sur place, gants qui claquent, roulement du cou, mise en garde
LOOSE = make(root=(0, -0.05, 0), hips=(0, 0, 0), chest=(-4, 0, 0), head=(4, 0, 0),
             R=(1.35, -0.7, -0.15), L=(-1.35, -0.7, -0.15), RF=(0.55, GROUND, 0), LF=(-0.55, GROUND, 0))
SHAKE = make(root=(0.1, -0.45, 0), hips=(0, 14, 4), chest=(-12, 10, 14), head=(-10, -16, 22),
             R=(1.75, -0.1, 0.5), L=(-1.15, -1.1, -0.6), RF=(0.55, GROUND, 0), LF=(-0.55, GROUND, 0), seed=LOOSE)
HOP = make(root=(0, 0.75, 0), hips=(4, -8, 0), chest=(4, -6, -10), head=(10, 8, -16),
           R=(1.25, -1.0, -0.2), L=(-1.5, -0.35, 0.3), RF=(0.55, GROUND + 0.6, 0.1), LF=(-0.55, GROUND + 0.6, -0.1),
           Rtoe=45, Ltoe=45, seed=LOOSE)
LAND = make(root=(0, -0.8, 0), hips=(-6, 0, 0), chest=(-22, 0, 0), head=(16, 0, 0),
            R=(1.2, -0.6, -0.7), L=(-1.2, -0.6, -0.7), RF=(0.55, GROUND, 0), LF=(-0.55, GROUND, 0), seed=LOOSE)
HOP2 = make(root=(0, 0.55, 0), hips=(2, 10, 0), chest=(0, 8, 10), head=(6, -8, 14),
            R=(1.5, -0.4, 0.3), L=(-1.25, -0.95, -0.2), RF=(0.55, GROUND + 0.45, -0.1), LF=(-0.55, GROUND + 0.45, 0.1),
            Rtoe=40, Ltoe=40, seed=HOP)
TAP = make(root=(0, -0.55, -0.1), hips=(0, 0, 0), chest=(-26, 0, 0), head=(20, 0, 0),
           R=(0.1, 0.7, -1.7), L=(-0.1, 0.7, -1.7), RF=(0.55, GROUND, 0), LF=(-0.55, GROUND, 0), seed=LAND)
APART = make(root=(0, -0.2, 0), hips=(0, 0, 0), chest=(-4, 0, 0), head=(0, 0, 0),
             R=(0.95, 1.45, -0.85), L=(-0.95, 1.45, -0.85), RF=(0.55, GROUND, 0), LF=(-0.55, GROUND, 0), seed=TAP)
NECK_L = make(root=(-0.1, -0.3, 0), hips=(0, -8, 0), chest=(-8, -12, -6), head=(20, -40, -38),
              R=(0.55, 1.2, -0.95), L=(-0.55, 1.2, -0.95), RF=(0.55, GROUND, 0), LF=(-0.55, GROUND, 0), seed=APART)
NECK_R = make(root=(0.1, -0.3, 0), hips=(0, 8, 0), chest=(-8, 12, 6), head=(-18, 38, 38),
              R=(0.55, 1.2, -0.95), L=(-0.55, 1.2, -0.95), RF=(0.55, GROUND, 0), LF=(-0.55, GROUND, 0), seed=APART)
STEP_MID = make(root=(0, -0.25, -0.3), hips=(0, -20, 0), chest=(-10, -6, 0), head=(6, 24, 0),
                R=(0.45, 1.05, -0.8), L=(-0.3, 1.15, -1.25), RF=(0.75, GROUND, 0.5), LF=(-0.6, GROUND + 0.55, -0.55), Ltoe=25, seed=STANCE)

# --- JAB : pas d'appel d'un grand pas, épaule qui couvre le menton, le pied arrière glisse derrière
JAB_LOAD = make(root=(0.05, -0.7, 0.25), hips=(-4, -46, 0), chest=(-6, -22, 4), head=(12, 54, 0),
                R=(0.4, 1.05, -0.7), L=(-0.4, 0.8, -0.95), RF=RF0, LF=LF0, Rtoe=10, seed=STANCE)
JAB_HIT = make(root=(-0.15, -0.62, -1.3), hips=(-6, -64, 0), chest=(-16, -32, -10), head=(8, 68, -6),
               R=(0.3, 1.25, -1.65), L=(-0.05, 1.05, -2.75), RF=(0.78, GROUND, -0.05), LF=(-0.62, GROUND, -2.1), Rtoe=40, seed=JAB_LOAD)
JAB_OVER = make(root=(-0.18, -0.64, -1.4), hips=(-7, -68, 0), chest=(-18, -36, -11), head=(9, 70, -7),
                R=(0.3, 1.25, -1.7), L=(-0.07, 1.0, -2.9), RF=(0.78, GROUND, -0.05), LF=(-0.62, GROUND, -2.1), Rtoe=40, seed=JAB_HIT)
JAB_BACK = make(root=(0, -0.48, -0.6), hips=(0, -38, 0), chest=(-14, -12, 0), head=(10, 44, 0),
                R=(0.42, 1.05, -1.3), L=(-0.3, 1.12, -1.95), RF=(0.85, GROUND, 0.3), LF=(-0.65, GROUND, -1.5), Rtoe=15, seed=JAB_HIT)

# --- CROSS : poids chargé sur la jambe arrière, puis toute la torsion part d'un coup, talon arrière décollé
CROSS_LOAD = make(root=(0.18, -0.75, -0.25), hips=(4, -64, -4), chest=(-4, -32, -8), head=(12, 72, 0),
                  R=(0.75, 0.9, -0.75), L=(-0.3, 1.15, -1.8), RF=(0.85, GROUND, 0.3), LF=(-0.65, GROUND, -1.5), Rtoe=5, seed=JAB_BACK)
CROSS_HIT = make(root=(-0.15, -0.6, -1.55), hips=(-6, 46, 4), chest=(-18, 28, 10), head=(10, -10, 0),
                 R=(0.0, 1.05, -2.85), L=(-0.45, 1.3, -1.35), RF=(0.5, GROUND + 0.3, -0.1), LF=(-0.65, GROUND, -2.2),
                 Rtoe=70, seed=CROSS_LOAD)
CROSS_OVER = make(root=(-0.2, -0.62, -1.65), hips=(-7, 58, 6), chest=(-20, 34, 12), head=(11, -16, 0),
                  R=(-0.1, 1.0, -3.0), L=(-0.48, 1.3, -1.3), RF=(0.5, GROUND + 0.3, -0.1), LF=(-0.65, GROUND, -2.2),
                  Rtoe=72, seed=CROSS_HIT)
CROSS_BACK = make(root=(0, -0.5, -0.95), hips=(0, -28, 0), chest=(-14, -8, 0), head=(10, 36, 0),
                  R=(0.42, 1.05, -1.65), L=(-0.3, 1.1, -2.3), RF=(0.85, GROUND, 0.0), LF=(-0.65, GROUND, -1.85), Rtoe=15, seed=CROSS_HIT)

# --- UPPERCUT SAUTÉ : ressort comprimé au maximum, détente explosive, poing qui monte au ciel, vrille du buste
UP_SQUAT = make(root=(0.35, -1.4, -0.75), hips=(-8, -60, -14), chest=(-24, -22, -22), head=(16, 58, 14),
                R=(0.85, -0.85, -1.35), L=(-0.35, 0.7, -1.9), RF=(0.85, GROUND, 0.0), LF=(-0.65, GROUND, -1.85), Rtoe=25, seed=CROSS_BACK)
UP_HIT = make(root=(0, 0.45, -1.3), hips=(8, 26, 8), chest=(22, 26, 16), head=(-16, -10, 0),
              R=(0.15, 2.5, -2.45), L=(-0.5, 1.1, -1.4), RF=(0.7, GROUND + 0.55, -0.4), LF=(-0.6, GROUND + 0.45, -1.9),
              Rtoe=60, Ltoe=50, seed=UP_SQUAT)
UP_AIR = make(root=(0, 2.4, -1.5), hips=(18, 40, 10), chest=(24, 26, 14), head=(-30, -12, 0),
              R=(0.22, 5.0, -1.9), L=(-0.7, 2.2, -1.2), RF=(0.55, 0.2, -1.0), LF=(-0.5, -0.1, -2.0),
              Rtoe=30, Ltoe=30, seed=UP_HIT)
UP_PEAK = make(root=(0, 2.15, -1.6), hips=(14, 34, 6), chest=(18, 22, 10), head=(-26, -10, 0),
               R=(0.2, 4.7, -1.8), L=(-0.7, 2.0, -1.2), RF=(0.6, -0.1, -0.9), LF=(-0.5, -0.4, -2.0),
               Rtoe=20, Ltoe=20, seed=UP_AIR)
UP_LAND = make(root=(0, -1.05, -1.45), hips=(-8, -24, 0), chest=(-30, -8, 0), head=(18, 28, 0),
               R=(0.55, 0.7, -2.0), L=(-0.4, 0.8, -2.5), RF=(0.85, GROUND, -0.6), LF=(-0.65, GROUND, -2.4), Rtoe=10, seed=CROSS_BACK)
UP_END = make(root=(0, -0.48, -1.2), hips=(0, -34, 0), chest=(-12, -10, 0), head=(10, 42, 0),
              R=(0.42, 1.0, -1.95), L=(-0.3, 1.08, -2.6), RF=(0.85, GROUND, -0.4), LF=(-0.65, GROUND, -2.05), Rtoe=12, seed=UP_LAND)

# --- CHARGE : ressort tendu, dos tourné vers le sac, poing armé très loin, bras avant qui vise, tremblement
CHARGE = make(root=(0.3, -0.75, 0.7), hips=(-4, -88, -6), chest=(16, -38, -10), head=(0, 118, 0),
              R=(0.7, 0.9, 1.9), L=(-0.1, 1.2, -1.4), RF=(1.05, GROUND, 1.35), LF=(-0.65, GROUND, -1.55), Rtoe=8, seed=STANCE)
CHARGE_B = make(root=(0.34, -0.85, 0.76), hips=(-4, -93, -8), chest=(18, -40, -12), head=(0, 120, 0),
                R=(0.72, 0.85, 1.95), L=(-0.08, 1.15, -1.42), RF=(1.05, GROUND, 1.35), LF=(-0.65, GROUND, -1.55), Rtoe=8, seed=CHARGE)

# --- COUP FINAL : énorme fente, la torsion se libère d'un coup, jambe arrière projetée en l'air, pose de héros
FIN_LOAD = make(root=(0.35, -0.95, 1.0), hips=(-2, -100, -8), chest=(22, -42, -14), head=(-2, 125, 0),
                R=(0.6, 0.6, 2.05), L=(-0.1, 1.05, -1.2), RF=(1.05, GROUND, 1.35), LF=(-0.65, GROUND, -1.55), Rtoe=5, seed=CHARGE)
FIN_HIT = make(root=(0, -0.8, -2.25), hips=(-6, 62, 0), chest=(-22, 30, 6), head=(14, -38, 0),
               R=(0.0, 0.9, -3.55), L=(-0.85, 0.35, -1.6), RF=(0.55, GROUND + 1.25, -0.8), LF=(-0.65, GROUND, -3.1),
               Rtoe=75, seed=FIN_LOAD)
FIN_OVER = make(root=(-0.05, -0.85, -2.4), hips=(-8, 74, 0), chest=(-25, 34, 8), head=(16, -42, 0),
                R=(-0.12, 0.85, -3.75), L=(-0.9, 0.3, -1.6), RF=(0.5, GROUND + 1.5, -0.65), LF=(-0.65, GROUND, -3.1),
                Rtoe=80, seed=FIN_HIT)
FIN_HOLD = make(root=(0, -0.9, -2.25), hips=(-6, 66, 0), chest=(-20, 30, 6), head=(12, -38, 0),
                R=(0.0, 0.9, -3.55), L=(-0.85, 0.35, -1.6), RF=(0.55, GROUND + 0.6, -0.9), LF=(-0.65, GROUND, -3.1),
                Rtoe=60, seed=FIN_HIT)
REC_MID = make(root=(0, -0.35, -1.6), hips=(0, 14, 0), chest=(-10, 8, -8), head=(8, 10, 14),
               R=(1.0, 0.1, -1.4), L=(-1.0, 0.15, -1.5), RF=(0.6, GROUND, 0.2), LF=(-0.65, GROUND, -2.6), seed=FIN_HOLD)
REC_END = make(root=(0, -0.45, -1.1), hips=(0, -34, 0), chest=(-12, -10, 0), head=(10, 42, 0),
               R=(0.42, 1.0, -1.85), L=(-0.3, 1.08, -2.5), RF=(0.85, GROUND, -0.3), LF=(-0.65, GROUND, -1.95), Rtoe=12, seed=REC_MID)

# clé = (temps, pose, courbe du segment qui ARRIVE à cette clé). Frappes : ~0,07 s (2 images à 30 i/s)
CLIPS = {
    "Prep": dict(length=1.5, loop=False, prio=2, keys=[
        (0, LOOSE, None), (0.16, SHAKE, "quad_inout"), (0.3, HOP, "quint_out"), (0.42, LAND, "quad_in"),
        (0.54, HOP2, "quint_out"), (0.66, TAP, "back_out"), (0.8, APART, "quint_out"), (0.98, NECK_L, "quint_inout"),
        (1.16, NECK_R, "quint_inout"), (1.32, STEP_MID, "quint_inout"), (1.5, STANCE, "back_out")]),
    "Guard": dict(length=0.8, loop=True, prio=2, keys=[
        (0, STANCE, None), (0.2, BOUNCE, "quad_inout"), (0.4, SWAY, "quad_inout"), (0.6, BOUNCE, "quad_inout"), (0.8, STANCE, "quad_inout")]),
    "Jab": dict(length=0.65, loop=False, prio=3, hit=0.27, keys=[
        (0, STANCE, None), (0.2, JAB_LOAD, "quint_inout"), (0.27, JAB_HIT, "back_out"), (0.34, JAB_OVER, "quad_out"),
        (0.65, JAB_BACK, "quint_inout")]),
    "Cross": dict(length=0.75, loop=False, prio=3, hit=0.28, keys=[
        (0, JAB_BACK, None), (0.21, CROSS_LOAD, "quint_inout"), (0.28, CROSS_HIT, "back_out"), (0.36, CROSS_OVER, "quad_out"),
        (0.75, CROSS_BACK, "quint_inout")]),
    "Uppercut": dict(length=1.35, loop=False, prio=3, hit=0.36, keys=[
        (0, CROSS_BACK, None), (0.28, UP_SQUAT, "quint_inout"), (0.36, UP_HIT, "back_out"), (0.6, UP_AIR, "quad_out"),
        (0.82, UP_PEAK, "quad_inout"), (1.06, UP_LAND, "quad_in"), (1.35, UP_END, "back_out")]),
    "Charge": dict(length=1.2, loop=True, prio=3, keys=[
        (0, CHARGE, None), (0.3, CHARGE_B, "quad_inout"), (0.42, CHARGE, "linear"), (0.5, CHARGE_B, "linear"),
        (0.58, CHARGE, "linear"), (0.9, CHARGE_B, "quad_inout"), (1.2, CHARGE, "quad_inout")]),
    "Final": dict(length=1.4, loop=False, prio=4, hit=0.4, keys=[
        (0, CHARGE, None), (0.32, FIN_LOAD, "quint_inout"), (0.4, FIN_HIT, "back_out"), (0.56, FIN_OVER, "quad_out"),
        (1.4, FIN_HOLD, "quint_inout")]),
    "Recover": dict(length=0.9, loop=False, prio=4, keys=[
        (0, FIN_HOLD, None), (0.45, REC_MID, "quint_inout"), (0.9, REC_END, "back_out")]),
}
