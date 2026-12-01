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

# --- Chorégraphie (poses par cibles : poings, pieds, bassin, buste, tête) : voir punch_choreo.py --------------
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "punch_choreo.py"), encoding="utf-8").read())
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "punch_choreo_r6.py"), encoding="utf-8").read())

# --- Courbes -------------------------------------------------------------------------------------------
def ease(name, u):
    if name == "back_out":
        c1 = 1.70158; c3 = c1 + 1
        return 1 + c3 * (u - 1) ** 3 + c1 * (u - 1) ** 2
    if name == "quint_inout":
        return 16 * u ** 5 if u < 0.5 else 1 - (-2 * u + 2) ** 5 / 2
    if name == "quint_in":
        return u ** 5
    if name == "quint_out":
        return 1 - (1 - u) ** 5
    if name == "quad_in":
        return u * u
    if name == "quad_out":
        return 1 - (1 - u) ** 2
    if name == "quad_inout":
        return 2 * u * u if u < 0.5 else 1 - (-2 * u + 2) ** 2 / 2
    return u

PARTS15 = [j[2] for j in R15]
def channel(pose, name):
    return pose.get(name, (0, 0, 0))
# ACTION DÉCALÉE (succession / overlap), appliquée en DÉCALANT LES CLÉS de chaque os dans Blender :
# le bassin et les jambes partent en avance, le buste suit, le poing arrive en dernier, la tête traîne.
# (s ; négatif = en avance sur la pose clé)
LAG = {"LowerTorso": -0.035, "LeftUpperLeg": -0.03, "RightUpperLeg": -0.03, "LeftLowerLeg": -0.03,
       "RightLowerLeg": -0.03, "LeftFoot": -0.03, "RightFoot": -0.03, "UpperTorso": -0.015,
       "RightUpperArm": 0.0, "LeftUpperArm": 0.0, "RightLowerArm": 0.012, "LeftLowerArm": 0.012,
       "RightHand": 0.025, "LeftHand": 0.025, "Head": 0.05}
# courbe de la clé -> interpolation Blender (réglée sur la clé de DÉPART du segment)
BL_EASE = {"back_out": ("BACK", "EASE_OUT"), "quint_inout": ("QUINT", "EASE_IN_OUT"), "quint_out": ("QUINT", "EASE_OUT"),
           "quint_in": ("QUINT", "EASE_IN"), "quad_inout": ("QUAD", "EASE_IN_OUT"), "quad_in": ("QUAD", "EASE_IN"),
           "quad_out": ("QUAD", "EASE_OUT"), "linear": ("LINEAR", "AUTO"), None: ("LINEAR", "AUTO")}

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

ONLY_PARTS = None  # ensemble de pièces animées (clip partiel, ex. bras seuls) ; None = tout le corps
def pose_xml(name, children_of, transforms, weight_root=False):
    m = transforms.get(name, Matrix.Identity(4))
    w = 0 if weight_root or (ONLY_PARTS and name not in ONLY_PARTS) else 1  # partiel : le reste du corps reste libre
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

if bpy.app.background:
    bpy.ops.wm.read_factory_settings(use_empty=True)
else:
    # dans la fenêtre Blender ouverte : on vide seulement la scène (objets, armatures, actions précédentes)
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for coll in (bpy.data.armatures, bpy.data.meshes, bpy.data.actions):
        for d in list(coll):
            coll.remove(d)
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

PREVQ = {}
def key_rot(arm, pb, frame):
    """q et -q = même rotation, mais Blender interpole les 4 composantes : garder le signe de la clé précédente."""
    k = (arm.animation_data.action.name, pb.name)
    if k in PREVQ and pb.rotation_quaternion.dot(PREVQ[k]) < 0:
        pb.rotation_quaternion = -pb.rotation_quaternion
    PREVQ[k] = pb.rotation_quaternion.copy()
    pb.keyframe_insert("rotation_quaternion", frame=frame)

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
            key_rot(arm, pb, fi)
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

from bpy_extras import anim_utils

def author_clip(arm, name, clip):
    """ANIMATION DANS BLENDER : une Action avec seulement les POSES CLÉS (pas de cuisson), chaque os décalé de
    son LAG, et l'interpolation Blender (Back, Quint, Quad) posée sur les F-curves. C'est cette Action que
    l'export lit ensuite : on peut la retoucher à la main dans Blender et relancer l'export."""
    act = bpy.data.actions.new(arm.name + "_" + name)
    act.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = act
    rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}
    order = [b for b in arm.pose.bones if b.name != "HumanoidRootPart"]
    last = clip["length"] * FPS
    for (t, pose, _) in clip["keys"]:
        w, _ = fk15(pose)
        for pb in order:  # parents avant enfants : chaque valeur locale est prise dans la même pose clé
            pb.matrix = to_bl(w[pb.name] @ REST_WORLD["R15"][pb.name].inverted()) @ rest[pb.name]
            bpy.context.view_layer.update()
            fr = min(max((t + LAG.get(pb.name, 0.0)) * FPS, 0), last)
            pb.keyframe_insert("location", frame=fr)
            key_rot(arm, pb, fr)
    cb = anim_utils.action_get_channelbag_for_slot(act, arm.animation_data.action_slot)
    eases = [k[2] for k in clip["keys"][1:]] + [None]
    for fc in cb.fcurves:
        for i, kp in enumerate(sorted(fc.keyframe_points, key=lambda k: k.co.x)):
            mode, easing = BL_EASE[eases[min(i, len(eases) - 1)]]
            kp.interpolation = mode
            kp.easing = easing
    return act

def read_blender(arm, act, frame):
    arm.animation_data.use_nla = False  # les clips déjà rangés en NLA déteindraient sur celui-ci
    """Pose ÉVALUÉE par Blender à cette image -> CFrame monde Roblox de chaque pièce R15."""
    arm.animation_data.action = act
    if frame == 0:
        scene.frame_set(1)  # sinon la 1re image après un changement d'action garde la pose du clip précédent
    scene.frame_set(int(frame), subframe=frame - int(frame))
    rest = {b.name: b.matrix_local for b in arm.data.bones}
    w = {"HumanoidRootPart": Matrix.Identity(4)}
    for pb in arm.pose.bones:
        if pb.name != "HumanoidRootPart":
            w[pb.name] = B.inverted() @ (pb.matrix @ rest[pb.name].inverted()) @ B @ REST_WORLD["R15"][pb.name]
    return w

LAG6 = {"Torso": -0.035, "Right Leg": -0.03, "Left Leg": -0.03, "Right Arm": 0.02, "Left Arm": 0.02, "Head": 0.05}

def author_clip6(arm, name, keys, length):
    """Jeu R6 NATIF : mêmes principes que author_clip (poses clés dans Blender, F-curves Back/Quint, décalage par os)."""
    act = bpy.data.actions.new(arm.name + "_" + name)
    act.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = act
    rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}
    order = [b for b in arm.pose.bones if b.name != "HumanoidRootPart"]
    for (t, T6, _) in keys:
        w = world6(T6)
        for pb in order:
            pb.matrix = to_bl(w[pb.name] @ REST_WORLD["R6"][pb.name].inverted()) @ rest[pb.name]
            bpy.context.view_layer.update()
            fr = min(max((t + LAG6.get(pb.name, 0.0)) * FPS, 0), length * FPS)
            pb.keyframe_insert("location", frame=fr)
            key_rot(arm, pb, fr)
    cb = anim_utils.action_get_channelbag_for_slot(act, arm.animation_data.action_slot)
    eases = [k[2] for k in keys[1:]] + [None]
    for fc in cb.fcurves:
        for i, kp in enumerate(sorted(fc.keyframe_points, key=lambda k: k.co.x)):
            kp.interpolation, kp.easing = BL_EASE[eases[min(i, len(eases) - 1)]]
    return act

def read_blender6(arm, act, frame):
    arm.animation_data.use_nla = False  # les clips déjà rangés en NLA déteindraient sur celui-ci
    arm.animation_data.action = act
    if frame == 0:
        scene.frame_set(1)  # sinon la 1re image après un changement d'action garde la pose du clip précédent
    scene.frame_set(int(frame))
    rest = {b.name: b.matrix_local for b in arm.data.bones}
    w = {"HumanoidRootPart": Matrix.Identity(4)}
    for pb in arm.pose.bones:
        if pb.name != "HumanoidRootPart":
            w[pb.name] = B.inverted() @ (pb.matrix @ rest[pb.name].inverted()) @ B @ REST_WORLD["R6"][pb.name]
    T = {}
    for (jn, p0, p1, c0, c1) in R6:
        T[p1] = c0.inverted() @ w[p0].inverted() @ w[p1] @ c1
    return w, T

def joints15(w):
    T = {}
    for (jn, p0, p1, c0, c1) in R15:
        T[p1] = tr(c0).inverted() @ w[p0].inverted() @ w[p1] @ tr(c1)
    return T

report = {}
for name, clip in CLIPS.items():
    n = int(round(clip["length"] * FPS))
    act15 = author_clip(arm15, name, clip)
    frames15, frames6, worlds15, worlds6 = [], [], [], []
    act6 = author_clip6(arm6, name, CLIPS6[name], clip["length"])  # R6 animé nativement dans Blender
    for f in range(n + 1):
        w15 = read_blender(arm15, act15, f)
        w6, T6 = read_blender6(arm6, act6, f)
        frames15.append((f / FPS, joints15(w15))); frames6.append((f / FPS, T6))
        worlds15.append((f / FPS, w15)); worlds6.append((f / FPS, w6))
    for a, act in ((arm15, act15), (arm6, act6)):
        a.animation_data.action = None
        track = a.animation_data.nla_tracks.new(); track.name = name; track.strips.new(name, 0, act)
    write_rbxmx(os.path.join(RBX, "R15_%s.rbxmx" % name), name + "_R15", clip, frames15, CH15)
    write_rbxmx(os.path.join(RBX, "R6_%s.rbxmx" % name), name + "_R6", clip, frames6, CH6)
    # contrôle : position des poings à l'impact (devant = Z négatif)
    hf = round(clip.get("hit", 0) * FPS)
    w = worlds15[min(hf, n)][1]
    report[name] = {"frames": n + 1,
                    "R_hand": [round(c, 2) for c in w["RightHand"].translation],
                    "L_hand": [round(c, 2) for c in w["LeftHand"].translation],
                    "R6_R_arm_end": [round(c, 2) for c in (worlds6[min(hf, n)][1]["Right Arm"] @ tr((0, -1, 0))).translation]}

# clips R6 hors combat (objet tenu, entraînement, course) : mêmes principes, éventuellement bras seuls
for name, ex in EXTRA6.items():
    n = int(round(ex["length"] * FPS))
    act6 = author_clip6(arm6, name, ex["keys"], ex["length"])
    frames6 = []
    for f in range(n + 1):
        w6, T6 = read_blender6(arm6, act6, f)
        frames6.append((f / FPS, T6))
    arm6.animation_data.action = None
    track = arm6.animation_data.nla_tracks.new(); track.name = name; track.strips.new(name, 0, act6)
    ONLY_PARTS = ex["parts"]
    write_rbxmx(os.path.join(RBX, "R6_%s.rbxmx" % name), name + "_R6", ex, frames6, CH6)
    ONLY_PARTS = None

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
