"""
Blender (5.3) : sac de frappe riggé (os Base, Bottom, Mid, Top) exporté en FBX pour Roblox.
  blender --background --python build_bag.py -- <out_dir>
Le sac fait 2,6 studs de diamètre et 4,2 de haut (comme le sac par défaut du jeu). 1 unité Blender = 1 stud.
Base = racine au centre ; Bottom / Mid / Top se déplacent pour déformer le sac pendant les coups
(le jeu anime leurs CFrame côté client, voir ItemVisuals.DeformBag).
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else os.path.dirname(os.path.abspath(__file__))
os.makedirs(OUT, exist_ok=True)

RADIUS, HEIGHT, SEG, RINGS = 1.3, 4.2, 24, 12
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# maillage : cylindre en anneaux (Blender Z = haut), bords légèrement bombés, couvercles fermés
mesh = bpy.data.meshes.new("PunchBag")
bm = bmesh.new()
rings = []
for i in range(RINGS + 1):
    z = -HEIGHT / 2 + HEIGHT * i / RINGS
    k = 1 - (2 * i / RINGS - 1) ** 6 * 0.12  # bords arrondis aux extrémités
    ring = [bm.verts.new((RADIUS * k * math.cos(2 * math.pi * s / SEG), RADIUS * k * math.sin(2 * math.pi * s / SEG), z)) for s in range(SEG)]
    rings.append(ring)
for i in range(RINGS):
    for s in range(SEG):
        a, b = rings[i][s], rings[i][(s + 1) % SEG]
        c, d = rings[i + 1][(s + 1) % SEG], rings[i + 1][s]
        bm.faces.new((a, b, c, d))
bm.faces.new(list(reversed(rings[0])))
bm.faces.new(rings[-1])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(mesh)
bm.free()
bag = bpy.data.objects.new("PunchBag", mesh)
scene.collection.objects.link(bag)
for p in mesh.polygons:
    p.use_smooth = True

# armature : Base au centre, Bottom / Mid / Top le long de la hauteur
arm_data = bpy.data.armatures.new("BagRig")
arm = bpy.data.objects.new("BagRig", arm_data)
scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
BONES = {"Base": 0.0, "Bottom": -1.4, "Mid": 0.0, "Top": 1.4}
eb = {}
for name, z in BONES.items():
    b = arm_data.edit_bones.new(name)
    b.head = (0, 0, z)
    b.tail = (0, 0, z + 0.3)
    eb[name] = b
for name in ("Bottom", "Mid", "Top"):
    eb[name].parent = eb["Base"]
bpy.ops.object.mode_set(mode="OBJECT")

# poids : chaque sommet suit les os les plus proches en hauteur (doux, somme = 1)
groups = {n: bag.vertex_groups.new(name=n) for n in ("Bottom", "Mid", "Top")}
for v in mesh.vertices:
    z = v.co.z
    w = {n: math.exp(-((z - BONES[n]) / 1.0) ** 2) for n in ("Bottom", "Mid", "Top")}
    s = sum(w.values())
    for n, val in w.items():
        groups[n].add([v.index], val / s, "REPLACE")
bag.parent = arm
mod = bag.modifiers.new("Armature", "ARMATURE")
mod.object = arm

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "punch_bag.blend"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "punch_bag.fbx"), use_selection=True, add_leaf_bones=False,
                         axis_forward="-Z", axis_up="Y", apply_unit_scale=True, apply_scale_options="FBX_SCALE_ALL",
                         bake_anim=False, mesh_smooth_type="FACE")
print("BAG_DONE", len(mesh.vertices), "verts")
