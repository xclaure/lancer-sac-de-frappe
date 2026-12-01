"""
Blender (5.3) : clips du coup de poing pour R15 ET R6, en une passe.
  blender --background --python build_punch_anims.py -- <out_dir> <rbxmx_dir>

Les poses sont écrites en axes ROBLOX (X droite, Y haut, -Z devant), en degrés, relatives à la pièce parente.
Le script :
  1. interpole les poses clé par clé avec de vraies courbes (Back pour les coups, Quint pour l'anticipation),
  2. calcule la cinématique directe R15 image par image (30 i/s),
  3. dérive le jeu R6 simplifié (bras/jambes visant le poignet/la cheville du R15, buste = bassin + buste R15),
  4. construit dans Blender les armatures R15/R6 + un corps en boîtes, et y cuit chaque clip (une Action par clip),
  5. écrit punch_anims.blend, punch_R15.fbx, punch_R6.fbx et un .rbxmx (KeyframeSequence) par clip et par rig,
     avec un marqueur "Hit" à l'instant de l'impact.
Roblox n'a pas d'interpolation Back/Quint dans ses poses : les courbes sont donc cuites (une image clé par image).
"""
import bpy, math, json, os, sys
from mathutils import Matrix, Vector, Euler, Quaternion

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if len(argv) > 0 else os.path.dirname(os.path.abspath(__file__))
RBX = argv[1] if len(argv) > 1 else OUT
os.makedirs(OUT, exist_ok=True); os.makedirs(RBX, exist_ok=True)
FPS = 30

# --- Rigs (relevés dans Studio : Motor6D, C0/C1) -------------------------------------------------------
# R15 : rotations de C0/C1 = identité -> seules les positions comptent
R15 = [  # (joint, part0, part1, C0pos, C1pos)
    ("Root", "HumanoidRootPart", "LowerTorso", (0, -1, 0), (0, -0.2002, 0)),
    ("Waist", "LowerTorso", "UpperTorso", (0, 0.2003, 0), (0, -0.849, 0)),
    ("Neck", "UpperTorso", "Head", (0, 0.849, 0), (0, -0.5758, 0)),
    ("RightShoulder", "UpperTorso", "RightUpperArm", (0.9716, 0.5975, 0), (-0.5005, 0.4189, 0)),
    ("RightElbow", "RightUpperArm", "RightLowerArm", (0, -0.355, 0), (0, 0.2747, 0)),
    ("RightWrist", "RightLowerArm", "RightHand", (0, -0.5322, 0), (0, 0.1316, 0)),
    ("LeftShoulder", "UpperTorso", "LeftUpperArm", (-0.9716, 0.5975, 0), (0.5005, 0.4189, 0)),
    ("LeftElbow", "LeftUpperArm", "LeftLowerArm", (0, -0.3549, 0), (0, 0.2748, 0)),
    ("LeftWrist", "LeftLowerArm", "LeftHand", (0, -0.5322, 0), (0, 0.1316, 0)),
    ("RightHip", "LowerTorso", "RightUpperLeg", (0.4979, -0.2002, 0), (0, 0.4714, 0)),
    ("RightKnee", "RightUpperLeg", "RightLowerLeg", (0, -0.4492, 0), (0, 0.4134, 0)),
    ("RightAnkle", "RightLowerLeg", "RightFoot", (0, -0.5965, 0), (0, 0.106, 0)),
    ("LeftHip", "LowerTorso", "LeftUpperLeg", (-0.4979, -0.2002, 0), (0, 0.4714, 0)),
    ("LeftKnee", "LeftUpperLeg", "LeftLowerLeg", (0, -0.4493, 0), (0, 0.4132, 0)),
    ("LeftAnkle", "LeftLowerLeg", "LeftFoot", (0, -0.5965, 0), (0, 0.106, 0)),
]
R15_SIZE = {"LowerTorso": (2, 0.4, 1), "UpperTorso": (1.94, 1.7, 1), "Head": (1.16, 1.18, 1.16),
            "RightUpperArm": (1, 1.24, 1), "RightLowerArm": (1, 1.12, 1), "RightHand": (0.98, 0.32, 1.03),
            "LeftUpperArm": (1, 1.24, 1), "LeftLowerArm": (1, 1.12, 1), "LeftHand": (0.98, 0.32, 1.03),
            "RightUpperLeg": (0.99, 1.36, 0.97), "RightLowerLeg": (0.99, 1.3, 0.97), "RightFoot": (1.01, 0.31, 1),
            "LeftUpperLeg": (0.99, 1.36, 0.97), "LeftLowerLeg": (0.99, 1.3, 0.97), "LeftFoot": (1.01, 0.31, 1)}

def M(rot_rows, pos):  # CFrame Roblox -> Matrix 4x4
    m = Matrix(((rot_rows[0][0], rot_rows[0][1], rot_rows[0][2], pos[0]),
                (rot_rows[1][0], rot_rows[1][1], rot_rows[1][2], pos[1]),
                (rot_rows[2][0], rot_rows[2][1], rot_rows[2][2], pos[2]), (0, 0, 0, 1)))
    return m
I3 = ((1, 0, 0), (0, 1, 0), (0, 0, 1))
# R6 : C0/C1 avec rotations (valeurs Roblox standard)
R6 = [
    ("RootJoint", "HumanoidRootPart", "Torso", M(((-1, 0, 0), (0, 0, 1), (0, 1, 0)), (0, 0, 0)), M(((-1, 0, 0), (0, 0, 1), (0, 1, 0)), (0, 0, 0))),
    ("Neck", "Torso", "Head", M(((-1, 0, 0), (0, 0, 1), (0, 1, 0)), (0, 1, 0)), M(((-1, 0, 0), (0, 0, 1), (0, 1, 0)), (0, -0.5, 0))),
    ("Right Shoulder", "Torso", "Right Arm", M(((0, 0, 1), (0, 1, 0), (-1, 0, 0)), (1, 0.5, 0)), M(((0, 0, 1), (0, 1, 0), (-1, 0, 0)), (-0.5, 0.5, 0))),
    ("Left Shoulder", "Torso", "Left Arm", M(((0, 0, -1), (0, 1, 0), (1, 0, 0)), (-1, 0.5, 0)), M(((0, 0, -1), (0, 1, 0), (1, 0, 0)), (0.5, 0.5, 0))),
    ("Right Hip", "Torso", "Right Leg", M(((0, 0, 1), (0, 1, 0), (-1, 0, 0)), (1, -1, 0)), M(((0, 0, 1), (0, 1, 0), (-1, 0, 0)), (0.5, 1, 0))),
    ("Left Hip", "Torso", "Left Leg", M(((0, 0, -1), (0, 1, 0), (1, 0, 0)), (-1, -1, 0)), M(((0, 0, -1), (0, 1, 0), (1, 0, 0)), (-0.5, 1, 0))),
]
R6_SIZE = {"Torso": (2, 2, 1), "Head": (2, 1, 1), "Right Arm": (1, 2, 1), "Left Arm": (1, 2, 1), "Right Leg": (1, 2, 1), "Left Leg": (1, 2, 1)}

# --- Cinématique directe R15 (utilisée par l'IK des poses et par la cuisson) -----------------------------------
PARTS15 = [j[2] for j in R15]
def channel(pose, name):
    return pose.get(name, (0, 0, 0))
def rot(deg):  # Matrix 4x4, rotation Roblox (CFrame.Angles(x, y, z) = Rx * Ry * Rz)
    return (Matrix.Rotation(math.radians(deg[0]), 4, 'X') @ Matrix.Rotation(math.radians(deg[1]), 4, 'Y')
            @ Matrix.Rotation(math.radians(deg[2]), 4, 'Z'))
def tr(v): return Matrix.Translation(Vector(v))
def fk15(pose):
    """CFrame monde (Roblox) de chaque pièce R15, et Transform de chaque articulation."""
    world = {"HumanoidRootPart": Matrix.Identity(4)}
    T = {}
    for (jn, p0, p1, c0, c1) in R15:
        Tj = rot(channel(pose, p1))
        if p1 == "LowerTorso":
            Tj = tr(pose.get("root", (0, 0, 0))) @ Tj
        T[p1] = Tj
        world[p1] = world[p0] @ tr(c0) @ Tj @ tr(c1).inverted()
    return world, T

# --- Poses (axes Roblox, degrés, relatives au parent ; "root" = décalage du bassin en studs) ----------------
def P(**kw): return kw
IDLE = P()
GUARD = P(root=(0, -0.25, 0), LowerTorso=(0, -20, 0), UpperTorso=(-8, -5, 0), Head=(8, 22, 0),
          RightUpperArm=(38, 0, -18), RightLowerArm=(118, 0, 0), RightHand=(-20, 0, 0),
          LeftUpperArm=(52, 0, 14), LeftLowerArm=(104, 0, 0), LeftHand=(-20, 0, 0),
          LeftUpperLeg=(18, 0, 0), LeftLowerLeg=(-26, 0, 0), LeftFoot=(8, 0, 0),
          RightUpperLeg=(-8, 0, 0), RightLowerLeg=(-22, 0, 0), RightFoot=(30, 0, 0))
def with_(base, **kw):
    d = dict(base); d.update(kw); return d
GUARD_UP = with_(GUARD, root=(0, -0.1, 0))
# préparation
GLOVES_UP = with_(GUARD, root=(0, -0.05, 0), LowerTorso=(0, -10, 0), Head=(4, 10, 0))
SHAKE_L = with_(GLOVES_UP, Head=(4, -14, -6))
SHAKE_R = with_(GLOVES_UP, Head=(4, 30, 6))
ROLL_A = with_(GLOVES_UP, Head=(-14, 10, 16))
ROLL_B = with_(GLOVES_UP, Head=(12, 10, -14))
# jab (gauche)
JAB_LOAD = with_(GUARD, root=(0, -0.32, 0.08), UpperTorso=(-6, 2, 0), LeftUpperArm=(44, 0, 16), LeftLowerArm=(112, 0, 0))
JAB_HIT = with_(GUARD, root=(0, -0.3, -0.25), LowerTorso=(0, -28, 0), UpperTorso=(-12, -14, 0), Head=(10, 38, 0),
                LeftUpperArm=(90, 0, 4), LeftLowerArm=(4, 0, 0), LeftHand=(0, 0, 0))
JAB_OVER = with_(JAB_HIT, LeftUpperArm=(94, 0, 2), LeftLowerArm=(0, 0, 0), UpperTorso=(-13, -18, 0))
# uppercut (droit) qui envoie le sac vers le haut
UP_LOAD = with_(GUARD, root=(0, -0.62, 0.05), LowerTorso=(0, -34, 0), UpperTorso=(-18, -12, -10), Head=(18, 40, 0),
                RightUpperArm=(8, 0, -10), RightLowerArm=(96, 0, 0), LeftUpperLeg=(32, 0, 0), LeftLowerLeg=(-52, 0, 0),
                RightUpperLeg=(6, 0, 0), RightLowerLeg=(-48, 0, 0))
UP_HIT = with_(GUARD, root=(0, 0.12, -0.15), LowerTorso=(0, 18, 0), UpperTorso=(10, 16, 6), Head=(-14, 6, 0),
               RightUpperArm=(150, 0, -12), RightLowerArm=(42, 0, 0), RightHand=(10, 0, 0), RightFoot=(40, 0, 0))
UP_OVER = with_(UP_HIT, RightUpperArm=(166, 0, -8), RightLowerArm=(30, 0, 0), UpperTorso=(14, 20, 6))
# charge (pendant que le sac est en l'air) : poing droit armé, bras gauche qui vise
CHARGE = P(root=(0, -0.3, 0.1), LowerTorso=(0, -48, 0), UpperTorso=(-6, -26, 0), Head=(4, 70, 0),
           RightUpperArm=(-18, 0, -38), RightLowerArm=(128, 0, 0), RightHand=(-20, 0, 0),
           LeftUpperArm=(84, 30, 8), LeftLowerArm=(26, 0, 0),
           LeftUpperLeg=(22, 0, 0), LeftLowerLeg=(-30, 0, 0), LeftFoot=(8, 0, 0),
           RightUpperLeg=(-12, 0, 0), RightLowerLeg=(-26, 0, 0), RightFoot=(36, 0, 0))
CHARGE_B = with_(CHARGE, root=(0, -0.36, 0.1), UpperTorso=(-8, -30, 0))
# coup final
FIN_LOAD = with_(CHARGE, root=(0, -0.45, 0.25), LowerTorso=(0, -66, 0), UpperTorso=(-4, -32, -6), Head=(6, 92, 0),
                 RightUpperArm=(-30, 0, -46), RightLowerArm=(134, 0, 0))
FIN_HIT = P(root=(0, -0.28, -0.7), LowerTorso=(0, 36, 0), UpperTorso=(-16, 22, 0), Head=(12, -40, 0),
            RightUpperArm=(92, 0, 6), RightLowerArm=(0, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(30, 0, 30), LeftLowerArm=(120, 0, 0), LeftHand=(-20, 0, 0),
            LeftUpperLeg=(40, 0, 0), LeftLowerLeg=(-40, 0, 0), LeftFoot=(0, 0, 0),
            RightUpperLeg=(-40, 0, 0), RightLowerLeg=(-10, 0, 0), RightFoot=(40, 0, 0))
FIN_OVER = with_(FIN_HIT, LowerTorso=(0, 46, 0), UpperTorso=(-18, 30, 0), RightUpperArm=(96, 0, 10))
FIN_HOLD = with_(FIN_HIT, root=(0, -0.24, -0.7), LowerTorso=(0, 40, 0))

# --- IK des bras : place le poing sur une cible (repère du HumanoidRootPart, axes Roblox) ---------------------
def solve(pose, R=None, L=None):
    """Ajuste épaule (rx, ry, rz) + coude (rx) pour amener le poing (RightHand / LeftHand) sur la cible.
    Descente de gradient sur la cinématique directe, avec une petite régularisation vers la pose de départ."""
    pose = dict(pose)
    for side, target in (("Right", R), ("Left", L)):
        if target is None:
            continue
        tgt = Vector(target)
        up, lo = side + "UpperArm", side + "LowerArm"
        x = list(channel(pose, up)) + [channel(pose, lo)[0]]
        x0 = list(x)
        def loss(v):
            p = dict(pose); p[up] = (v[0], v[1], v[2]); p[lo] = (min(max(v[3], 0), 150), 0, 0)
            w, _ = fk15(p)
            d = (w[side + "Hand"].translation - tgt).length_squared
            return d + 2e-5 * sum((a - b) ** 2 for a, b in zip(v, x0))
        step = 8.0
        cur = loss(x)
        for _ in range(400):
            g = []
            for i in range(4):
                e = list(x); e[i] += 0.5
                g.append((loss(e) - cur) / 0.5)
            n = math.sqrt(sum(c * c for c in g)) or 1
            cand = [x[i] - step * g[i] / n for i in range(4)]
            lc = loss(cand)
            if lc < cur:
                x, cur = cand, lc
                step *= 1.2
            else:
                step *= 0.5
                if step < 0.01:
                    break
        pose[up] = (x[0], x[1], x[2]); pose[lo] = (min(max(x[3], 0), 150), 0, 0)
    return pose

# poings (repère HRP ; le menton est vers y 1,3, le sac à z -3,3)
GUARD = solve(GUARD, R=(0.42, 0.95, -0.8), L=(-0.25, 1.0, -1.2))
GUARD_UP = solve(with_(GUARD, root=(0, -0.1, 0)), R=(0.42, 1.1, -0.8), L=(-0.25, 1.15, -1.2))
GLOVES_UP = solve(GLOVES_UP, R=(0.4, 1.2, -0.75), L=(-0.3, 1.25, -1.1))
SHAKE_L = with_(GLOVES_UP, Head=(4, -14, -6)); SHAKE_R = with_(GLOVES_UP, Head=(4, 30, 6))
ROLL_A = with_(GLOVES_UP, Head=(-14, 10, 16)); ROLL_B = with_(GLOVES_UP, Head=(12, 10, -14))
JAB_LOAD = solve(JAB_LOAD, R=(0.42, 0.9, -0.8), L=(-0.2, 0.95, -0.95))
JAB_HIT = solve(JAB_HIT, R=(0.45, 0.95, -0.7), L=(-0.05, 0.9, -2.6))
JAB_OVER = solve(JAB_OVER, R=(0.45, 0.95, -0.7), L=(-0.05, 0.88, -2.75))
UP_LOAD = solve(UP_LOAD, R=(0.6, -0.1, -0.7), L=(-0.3, 0.8, -1.0))
UP_HIT = solve(UP_HIT, R=(0.3, 2.2, -1.3), L=(-0.3, 1.0, -0.9))
UP_OVER = solve(UP_OVER, R=(0.3, 2.5, -1.1), L=(-0.3, 1.0, -0.9))
CHARGE = solve(CHARGE, R=(1.0, 0.75, 0.9), L=(-0.2, 1.1, -2.0))
CHARGE_B = solve(with_(CHARGE, root=(0, -0.36, 0.1), UpperTorso=(-8, -30, 0)), R=(1.0, 0.7, 0.95), L=(-0.2, 1.05, -2.0))
FIN_LOAD = solve(FIN_LOAD, R=(1.15, 0.6, 1.3), L=(-0.1, 1.1, -1.9))
FIN_HIT = solve(FIN_HIT, R=(0.1, 0.9, -3.1), L=(-0.4, 1.0, -0.5))
FIN_OVER = solve(FIN_OVER, R=(0.1, 0.85, -3.3), L=(-0.4, 1.0, -0.5))
FIN_HOLD = solve(FIN_HOLD, R=(0.1, 0.9, -3.1), L=(-0.4, 1.0, -0.5))

# clé = (temps, pose, courbe du segment qui ARRIVE à cette clé)
CLIPS = {
    "Prep": dict(length=1.5, loop=False, prio=2, keys=[(0, IDLE, None), (0.45, GLOVES_UP, "back_out"), (0.65, SHAKE_L, "quint_inout"),
             (0.82, SHAKE_R, "quint_inout"), (0.98, GLOVES_UP, "quint_inout"), (1.15, ROLL_A, "quad_inout"), (1.32, ROLL_B, "quad_inout"), (1.5, GUARD, "quint_inout")]),
    "Guard": dict(length=0.8, loop=True, prio=2, keys=[(0, GUARD, None), (0.4, GUARD_UP, "quad_inout"), (0.8, GUARD, "quad_inout")]),
    "Jab": dict(length=0.55, loop=False, prio=3, hit=0.25, keys=[(0, GUARD, None), (0.17, JAB_LOAD, "quint_inout"), (0.25, JAB_HIT, "back_out"),
             (0.32, JAB_OVER, "quad_inout"), (0.55, GUARD, "quint_inout")]),
    "Uppercut": dict(length=0.8, loop=False, prio=3, hit=0.33, keys=[(0, GUARD, None), (0.22, UP_LOAD, "quint_inout"), (0.33, UP_HIT, "back_out"),
             (0.45, UP_OVER, "quad_inout"), (0.8, GUARD, "quint_inout")]),
    "Charge": dict(length=1.2, loop=True, prio=3, keys=[(0, CHARGE, None), (0.6, CHARGE_B, "quad_inout"), (1.2, CHARGE, "quad_inout")]),
    "Final": dict(length=1.3, loop=False, prio=4, hit=0.45, keys=[(0, CHARGE, None), (0.25, FIN_LOAD, "quint_inout"), (0.45, FIN_HIT, "back_out"),
             (0.62, FIN_OVER, "quad_inout"), (1.3, FIN_HOLD, "quint_inout")]),
    "Recover": dict(length=0.8, loop=False, prio=4, keys=[(0, FIN_HOLD, None), (0.8, GUARD, "quint_inout")]),
}

# --- Courbes -------------------------------------------------------------------------------------------
def ease(name, u):
    if name == "back_out":
        c1 = 1.70158; c3 = c1 + 1
        return 1 + c3 * (u - 1) ** 3 + c1 * (u - 1) ** 2
    if name == "quint_inout":
        return 16 * u ** 5 if u < 0.5 else 1 - (-2 * u + 2) ** 5 / 2
    if name == "quint_in":
        return u ** 5
    if name == "quad_inout":
        return 2 * u * u if u < 0.5 else 1 - (-2 * u + 2) ** 2 / 2
    return u

PARTS15 = [j[2] for j in R15]
def channel(pose, name):
    return pose.get(name, (0, 0, 0))
def sample(clip, t):
    keys = clip["keys"]
    for i in range(1, len(keys)):
        t1, p1, e = keys[i]
        t0, p0, _ = keys[i - 1]
        if t <= t1 or i == len(keys) - 1:
            u = 0 if t1 == t0 else min(max((t - t0) / (t1 - t0), 0), 1)
            k = ease(e, u)
            out = {}
            for n in PARTS15 + ["root"]:
                a, b = channel(p0, n), channel(p1, n)
                out[n] = tuple(a[c] + (b[c] - a[c]) * k for c in range(3))
            return out
    return dict(keys[-1][1])

def rot(deg):  # Matrix 4x4, rotation Roblox (CFrame.Angles(x, y, z) = Rx * Ry * Rz)
    return (Matrix.Rotation(math.radians(deg[0]), 4, 'X') @ Matrix.Rotation(math.radians(deg[1]), 4, 'Y')
            @ Matrix.Rotation(math.radians(deg[2]), 4, 'Z'))
def tr(v): return Matrix.Translation(Vector(v))

def fk15(pose):
    """CFrame monde (Roblox) de chaque pièce R15, et Transform de chaque articulation."""
    world = {"HumanoidRootPart": Matrix.Identity(4)}
    T = {}
    for (jn, p0, p1, c0, c1) in R15:
        Tj = rot(channel(pose, p1))
        if p1 == "LowerTorso":
            Tj = tr(pose.get("root", (0, 0, 0))) @ Tj
        T[p1] = Tj
        world[p1] = world[p0] @ tr(c0) @ Tj @ tr(c1).inverted()
    return world, T

def rot_between(a, b):
    a, b = a.normalized(), b.normalized()
    q = a.rotation_difference(b)
    return q.to_matrix().to_4x4()

def r6_from(world15):
    """Jeu R6 simplifié : buste = bassin x buste R15, bras/jambes visent poignet/cheville, tête = cou R15."""
    lt, ut = world15["LowerTorso"], world15["UpperTorso"]
    # Torso R6 : orientation du buste R15, déplacé comme le bassin R15 (au repos : bassin y -0,8, Torso y 0)
    torso = Matrix.Translation(lt.translation - w15_rest["LowerTorso"].translation) @ ut.to_3x3().to_4x4()
    out = {}
    # RootJoint : Transform = C0r^-1 * (rotation + décalage relatifs) * C0r
    def T_from(c0, rel):
        c0r = c0.to_3x3().to_4x4()
        return c0r.inverted() @ rel @ c0r
    rel_torso = torso.copy()  # le HRP est l'origine
    out["Torso"] = T_from(R6[0][3], rel_torso)
    # tête : rotation de la tête R15 par rapport au buste R15
    head_rel = (ut.to_3x3().inverted() @ world15["Head"].to_3x3()).to_4x4()
    out["Head"] = T_from(R6[1][3], head_rel)
    # membres : direction épaule -> poignet (bras), hanche -> cheville (jambe), dans le repère du Torso R6
    inv_t = torso.to_3x3().inverted()
    # le bras R6 pivote à l'épaule du Torso R6 et mesure 2 studs jusqu'au bout : il vise le poing R15
    def limb(c0, c1, end_part, end_off):
        pivot = (torso @ c0).translation
        b = (world15[end_part] @ tr(end_off)).translation
        d = inv_t @ (b - pivot)
        # au repos, le bout du membre est à (C1 -> bas de la pièce) du pivot : direction de repos dans le Torso
        rest_end = (c0 @ c1.inverted() @ tr((0, -1, 0))).translation - c0.translation
        return T_from(c0, rot_between(rest_end, d))
    out["Right Arm"] = limb(R6[2][3], R6[2][4], "RightHand", (0, -0.1, 0))
    out["Left Arm"] = limb(R6[3][3], R6[3][4], "LeftHand", (0, -0.1, 0))
    out["Right Leg"] = limb(R6[4][3], R6[4][4], "RightFoot", (0, 0, 0))
    out["Left Leg"] = limb(R6[5][3], R6[5][4], "LeftFoot", (0, 0, 0))
    return out

# --- Écriture .rbxmx --------------------------------------------------------------------------------
def fmt(x): return ("%.6f" % x).rstrip("0").rstrip(".") if abs(x) > 1e-7 else "0"
def cframe_xml(m):
    r = m.to_3x3(); p = m.translation
    vals = [p.x, p.y, p.z, r[0][0], r[0][1], r[0][2], r[1][0], r[1][1], r[1][2], r[2][0], r[2][1], r[2][2]]
    tags = ["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]
    return "".join("<%s>%s</%s>" % (t, fmt(v), t) for t, v in zip(tags, vals))

class Ref:
    n = 0
    @classmethod
    def next(cls):
        cls.n += 1; return "RBX%d" % cls.n

def pose_xml(name, children_of, transforms, weight_root=False):
    m = transforms.get(name, Matrix.Identity(4))
    w = 0 if weight_root else 1
    s = '<Item class="Pose" referent="%s"><Properties><string name="Name">%s</string><CoordinateFrame name="CFrame">%s</CoordinateFrame>' % (Ref.next(), name, cframe_xml(m))
    s += '<token name="EasingDirection">0</token><token name="EasingStyle">0</token><float name="Weight">%d</float></Properties>' % w
    for c in children_of.get(name, []):
        s += pose_xml(c, children_of, transforms)
    return s + "</Item>"

def write_rbxmx(path, name, clip, frames, children_of):
    Ref.n = 0
    x = '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
    x += '<Item class="KeyframeSequence" referent="%s"><Properties><string name="Name">%s</string><bool name="Loop">%s</bool><token name="Priority">%d</token></Properties>' % (
        Ref.next(), name, "true" if clip["loop"] else "false", clip["prio"])
    hit = clip.get("hit")
    hit_frame = round(hit * FPS) if hit is not None else None
    for i, (t, tf) in enumerate(frames):
        x += '<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string><float name="Time">%s</float></Properties>' % (Ref.next(), fmt(t))
        x += pose_xml("HumanoidRootPart", children_of, tf, weight_root=True)
        if hit_frame is not None and i == hit_frame:
            x += '<Item class="KeyframeMarker" referent="%s"><Properties><string name="Name">Hit</string><string name="Value"></string></Properties></Item>' % Ref.next()
        x += "</Item>"
    x += "</Item></roblox>"
    with open(path, "w", encoding="utf-8") as f:
        f.write(x)

CH15 = {}
for (jn, p0, p1, c0, c1) in R15:
    CH15.setdefault(p0, []).append(p1)
CH6 = {"HumanoidRootPart": ["Torso"], "Torso": ["Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"]}

# --- Blender : armatures + corps en boîtes, une Action par clip -------------------------------------------
B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Roblox -> Blender : (x, y, z) -> (x, -z, y)
def to_bl(m): return B @ m @ B.inverted()

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = FPS

def build_rig(rig_name, parts_world, parents, sizes):
    arm_data = bpy.data.armatures.new(rig_name + "_Armature")
    arm = bpy.data.objects.new(rig_name, arm_data)
    scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for part, mw in parts_world.items():
        b = arm_data.edit_bones.new(part)
        head = (B @ mw).translation
        b.head = head
        b.tail = head + Vector((0, 0, 0.35))  # os vertical (le corps est piloté par la matrice complète)
        b.roll = 0
    for part, parent in parents.items():
        if parent:
            arm_data.edit_bones[part].parent = arm_data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    # corps : une boîte par pièce, entièrement liée à son os
    for part, size in sizes.items():
        bpy.ops.mesh.primitive_cube_add(size=1)
        box = bpy.context.active_object
        box.name = rig_name + "_" + part
        box.scale = (size[0], size[2], size[1])
        box.matrix_world = to_bl(parts_world[part]) @ Matrix.Diagonal((size[0], size[2], size[1], 1))
        box.parent = arm
        box.parent_type = "BONE"
        box.parent_bone = part
        box.matrix_world = to_bl(parts_world[part]) @ Matrix.Diagonal((size[0], size[2], size[1], 1))
    return arm

def key_rig(arm, clip_name, world_frames):
    """Cuit les matrices monde (Roblox) de chaque pièce dans une Action Blender."""
    act = bpy.data.actions.new(arm.name + "_" + clip_name)
    act.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = act
    rest = {pb.name: arm.data.bones[pb.name].matrix_local.copy() for pb in arm.pose.bones}
    for fi, (t, world) in enumerate(world_frames):
        for pb in arm.pose.bones:
            if pb.name not in world:
                continue
            # pb.matrix = matrice de l'os dans l'armature ; l'os repose à l'identité (vertical) : on lui donne
            # directement l'orientation + position de la pièce, décalée de son offset de repos
            restw = REST_WORLD[arm.name][pb.name]
            pb.matrix = to_bl(world[pb.name] @ restw.inverted()) @ rest[pb.name]
            bpy.context.view_layer.update()
            pb.keyframe_insert("location", frame=fi)
            pb.keyframe_insert("rotation_quaternion", frame=fi)
    track = arm.animation_data.nla_tracks.new()
    track.name = clip_name
    track.strips.new(clip_name, 0, act)
    arm.animation_data.action = None

# pose de repos
w15_rest, _ = fk15(IDLE)
def world6(T6):
    w = {"HumanoidRootPart": Matrix.Identity(4)}
    for (jn, p0, p1, c0, c1) in R6:
        w[p1] = w[p0] @ c0 @ T6.get(p1, Matrix.Identity(4)) @ c1.inverted()
    return w
w6_rest = world6({})
par15 = {"HumanoidRootPart": None}
for (jn, p0, p1, c0, c1) in R15: par15[p1] = p0
par6 = {"HumanoidRootPart": None}
for (jn, p0, p1, c0, c1) in R6: par6[p1] = p0
arm15 = build_rig("R15", w15_rest, par15, R15_SIZE)
arm6 = build_rig("R6", w6_rest, par6, R6_SIZE)
REST_WORLD = {"R15": w15_rest, "R6": w6_rest}
for a in (arm15, arm6):
    for pb in a.pose.bones:
        pb.rotation_mode = "QUATERNION"

report = {}
for name, clip in CLIPS.items():
    n = int(round(clip["length"] * FPS))
    frames15, frames6, worlds15, worlds6 = [], [], [], []
    for f in range(n + 1):
        t = f / FPS
        pose = sample(clip, t)
        w15, T15 = fk15(pose)
        T6 = r6_from(w15)
        frames15.append((t, T15)); frames6.append((t, T6))
        worlds15.append((t, w15)); worlds6.append((t, world6(T6)))
    write_rbxmx(os.path.join(RBX, "R15_%s.rbxmx" % name), name + "_R15", clip, frames15, CH15)
    write_rbxmx(os.path.join(RBX, "R6_%s.rbxmx" % name), name + "_R6", clip, frames6, CH6)
    key_rig(arm15, name, worlds15)
    key_rig(arm6, name, worlds6)
    # contrôle : position des poings à l'impact (devant = Z négatif)
    hf = round(clip.get("hit", 0) * FPS)
    w = worlds15[min(hf, n)][1]
    report[name] = {"frames": n + 1,
                    "R_hand": [round(c, 2) for c in w["RightHand"].translation],
                    "L_hand": [round(c, 2) for c in w["LeftHand"].translation],
                    "R6_R_arm_end": [round(c, 2) for c in (worlds6[min(hf, n)][1]["Right Arm"] @ tr((0, -1, 0))).translation]}

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "punch_anims.blend"))
for rig in (arm15, arm6):
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    for c in rig.children: c.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "punch_%s.fbx" % rig.name), use_selection=True,
                             bake_anim=True, bake_anim_use_all_actions=True, bake_anim_use_nla_strips=False, add_leaf_bones=False)
with open(os.path.join(OUT, "punch_report.json"), "w") as f:
    json.dump(report, f, indent=1)
result = report
print("PUNCH_REPORT", json.dumps(report))
