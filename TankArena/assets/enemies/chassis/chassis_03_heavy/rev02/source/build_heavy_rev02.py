"""Vanguard Heavy Chassis Revision 02 — Blender build script (Blender 5.3, headless).

Input : baseline Chassis_03_Heavy.glb (Vanguard_MK2_Chassis_Collection_V1, Phase 4 integration)
Output: Vanguard_Heavy_Chassis_Revision_02.glb + .blend (editable source)

What it does:
  1. Imports the baseline heavy chassis and keeps its hull / running gear geometry.
  2. Probes the real baseline surface (ray casts) and mounts new detail parts on it:
     layered front armour + ERA-style blocks + bolts, bolted nose lip, lamp guards,
     bolted side skirts with ribs / hinges / rubber trim, rear engine grilles, rear access
     doors, exhausts, tow hooks, fender stowage (spare track links, stowage bin, tools,
     rolled tarp), deck access panels, tie-downs.
  3. Replaces the 11 placeholder colours with PBR materials (albedo + ORM + normal maps).
     The 11 original C03_* material names are kept.
  4. Merges static surfaces by material:
       Hull_Static        (hull + armour + details + turret ring)
       Left_Running_Gear  (tracks + wheels + suspension)
       Right_Running_Gear (tracks + wheels + suspension)
     Node hierarchy: Chassis_03_Heavy > Chassis_Hull / Left_Track_System /
     Right_Track_System / TURRET_MOUNT_INTERFACE > TURRET_MOUNT_ANCHOR (0, 1.94, 0).
  5. Exports GLB (Y-up, +Z forward) and saves the .blend with a hidden "Source_Parts_Rev02"
     collection that keeps every detail part separately editable.
"""
import bpy
import bmesh
import json
import math
import os
import shutil
from mathutils import Vector, Matrix, Euler

ROOT = r"D:\TANK_ARENA_"
WORK = os.path.join(ROOT, "Heavy_Rev02_Work")
TEX = os.path.join(WORK, "textures")
BASELINE = os.path.join(ROOT, "TankArena", "assets", "enemies", "chassis", "chassis_03_heavy", "Chassis_03_Heavy.glb")
OUT_DIR = os.path.join(ROOT, "TankArena", "assets", "enemies", "chassis", "chassis_03_heavy", "rev02")
SRC_DIR = os.path.join(OUT_DIR, "source")
GLB_OUT = os.path.join(OUT_DIR, "Vanguard_Heavy_Chassis_Revision_02.glb")
BLEND_OUT = os.path.join(SRC_DIR, "Vanguard_Heavy_Chassis_Revision_02.blend")
REPORT_OUT = os.path.join(WORK, "build_report.json")
os.makedirs(SRC_DIR, exist_ok=True)

# material name -> (texture key, has normal map)
MAT_TEX = {
    "C03_Hull_Paint": "hull_paint",
    "C03_Armor_Paint": "armor_paint",
    "C03_Armor_Light_Paint": "armor_light_paint",
    "C03_Dark_Metal": "dark_metal",
    "C03_Machined_Steel": "machined_steel",
    "C03_Track_Steel": "track_steel",
    "C03_Roadwheel_Rubber": "rubber",
    "C03_Seal_Black": "seal_black",
    "C03_Edge_Wear": "edge_wear",
    "C03_Identification_Paint": "id_paint",
}

# ------------------------------------------------------------------ setup / import
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=BASELINE)
scene = bpy.context.scene

imported = list(bpy.data.objects)
imported_meshes = [o for o in imported if o.type == 'MESH']
print("imported objects=%d meshes=%d" % (len(imported), len(imported_meshes)))


# ------------------------------------------------------------------ probing helpers
def _depsgraph():
    bpy.context.view_layer.update()
    return bpy.context.evaluated_depsgraph_get()


def probe(origin, direction, label=""):
    dg = _depsgraph()
    hit, loc, nrm, idx, obj, mat = scene.ray_cast(dg, Vector(origin), Vector(direction))
    if not hit:
        raise RuntimeError("probe miss: %s origin=%s" % (label, str(origin)))
    return loc.copy(), nrm.normalized().copy(), obj.name


def surface_frame(origin, direction, label=""):
    loc, n, nm = probe(origin, direction, label)
    fr = Matrix.Translation(loc) @ n.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    print("probe %-22s hit=%-34s normal=(%.2f,%.2f,%.2f)" % (label, nm, n.x, n.y, n.z))
    return fr


def front_frame(x, z):
    return surface_frame((x, -8.0, z), (0, 1, 0), "front(%.2f,%.2f)" % (x, z))


def top_frame(x, y):
    return surface_frame((x, y, 8.0), (0, 0, -1), "top(%.2f,%.2f)" % (x, y))


def rear_frame(x, z):
    return surface_frame((x, 8.0, z), (0, -1, 0), "rear(%.2f,%.2f)" % (x, z))


# probe the untouched baseline surface before any geometry is changed
F_GLACIS = {+1: front_frame(0.45, 1.60), -1: front_frame(-0.45, 1.60)}
F_GLACIS_C = front_frame(0.0, 1.60)
F_DECK_PANEL = {+1: top_frame(0.82, -1.32), -1: top_frame(-0.82, -1.32)}
F_GRILLE = {+1: top_frame(0.43, 1.90), -1: top_frame(-0.43, 1.90)}
F_REAR_DOOR = {+1: rear_frame(0.42, 1.35), -1: rear_frame(-0.42, 1.35)}
F_EXHAUST = {+1: top_frame(0.68, 2.34), -1: top_frame(-0.68, 2.34)}
F_FENDER = top_frame(1.70, -0.72)
F_BRACKET = {(+1, -1): top_frame(1.84, -1.28), (-1, -1): top_frame(-1.84, -1.28),
             (+1, +1): top_frame(1.84, 1.52), (-1, +1): top_frame(-1.84, 1.52)}
F_REAR_MARK = rear_frame(-0.42, 1.35)
print("fender top z=%.3f" % F_FENDER.translation.z)


# ------------------------------------------------------------------ material helpers
def load_img(fname, non_color=False):
    path = os.path.join(TEX, fname)
    img = bpy.data.images.load(path, check_existing=True)
    if non_color:
        img.colorspace_settings.name = 'Non-Color'
    return img


def rebuild_material(name, tex_key=None, metallic=0.0):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (500, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (180, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    if tex_key is None:
        # emissive lamp lens (kept from baseline: warm glow)
        bsdf.inputs["Base Color"].default_value = (0.62, 0.52, 0.30, 1.0)
        bsdf.inputs["Metallic"].default_value = 0.0
        bsdf.inputs["Roughness"].default_value = 0.32
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (0.72, 0.62, 0.36, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 1.6
        return mat
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = load_img(tex_key + "_albedo.png")
    ta.location = (-420, 260)
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    to = nt.nodes.new("ShaderNodeTexImage")
    to.image = load_img("orm_" + tex_key + ".png", non_color=True)
    to.location = (-420, -60)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    sep.location = (-120, -60)
    nt.links.new(to.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs[1], bsdf.inputs["Roughness"])   # G = roughness
    nt.links.new(sep.outputs[2], bsdf.inputs["Metallic"])    # B = metallic
    npath = os.path.join(TEX, tex_key + "_normal.png")
    if os.path.exists(npath):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(tex_key + "_normal.png", non_color=True)
        tn.location = (-420, -380)
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.location = (-120, -360)
        nmap.inputs["Strength"].default_value = 0.65
        nt.links.new(tn.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def get_mat(name):
    mat = bpy.data.materials.get(name)
    if mat is None:
        raise RuntimeError("material missing: " + name)
    return mat


for mname, tkey in MAT_TEX.items():
    rebuild_material(mname, tkey)
rebuild_material("C03_Lamp_Lens", None)
print("materials rebuilt:", sorted(m.name for m in bpy.data.materials))


# ------------------------------------------------------------------ object helpers
def _activate(obj):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def apply_bevel(obj, width, segs=1, angle=35.0):
    if width <= 0.0:
        return
    mod = obj.modifiers.new("Bevel", 'BEVEL')
    mod.width = width
    mod.segments = segs
    mod.limit_method = 'ANGLE'
    mod.angle_limit = math.radians(angle)
    mod.harden_normals = False
    _activate(obj)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def box_frame(name, frame, lx, ly, lz, sx, sy, sz, mat="C03_Armor_Paint", bevel=0.015, segs=1):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((sx, sy, sz)), verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    obj.matrix_world = frame @ Matrix.Translation(Vector((lx, ly, lz)))
    obj.data.materials.append(get_mat(mat))
    apply_bevel(obj, bevel, segs)
    return obj


def box_world(name, center, size, mat="C03_Armor_Paint", bevel=0.015, rot=None):
    fr = Matrix.Translation(Vector(center)) @ (Euler(rot).to_matrix().to_4x4() if rot else Matrix.Identity(4))
    return box_frame(name, fr, 0.0, 0.0, 0.0, size[0], size[1], size[2], mat, bevel)


def cyl_matrix(name, radius, depth, matrix, mat="C03_Machined_Steel", verts=8):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, end_fill_type='NGON', location=(0, 0, 0))
    obj = bpy.context.active_object
    obj.matrix_world = matrix
    obj.name = name
    obj.data.materials.append(get_mat(mat))
    return obj


def bolt_frame(frame, lx, ly, lz, radius=0.021, height=0.020, mat="C03_Machined_Steel", axis='Z', name="Bolt"):
    if axis == 'Z':
        loc = (lx, ly, lz + height * 0.5 - 0.004)
        rot = (0.0, 0.0, 0.0)
    elif axis == 'X':
        loc = (lx + height * 0.5 - 0.004, ly, lz)
        rot = (0.0, math.radians(90), 0.0)
    else:
        loc = (lx, ly + height * 0.5 - 0.004, lz)
        rot = (math.radians(90), 0.0, 0.0)
    m = frame @ Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4()
    return cyl_matrix(name, radius, height, m, mat, verts=6)


def bolt_world(name, pos, normal, radius=0.022, height=0.020, mat="C03_Machined_Steel"):
    n = Vector(normal).normalized()
    m = Matrix.Translation(Vector(pos) + n * (height * 0.5 - 0.004)) @ n.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    return cyl_matrix(name, radius, height, m, mat, verts=6)


def cyl_frame(name, frame, center, radius, depth, axis='Z', mat="C03_Dark_Metal", verts=10):
    if axis == 'Z':
        rot = (0.0, 0.0, 0.0)
    elif axis == 'X':
        rot = (0.0, math.radians(90), 0.0)
    else:
        rot = (math.radians(90), 0.0, 0.0)
    m = frame @ Matrix.Translation(Vector(center)) @ Euler(rot).to_matrix().to_4x4()
    return cyl_matrix(name, radius, depth, m, mat, verts=verts)


def join_objects(base, others):
    bpy.ops.object.select_all(action='DESELECT')
    for o in others:
        o.select_set(True)
    base.select_set(True)
    bpy.context.view_layer.objects.active = base
    if others:
        bpy.ops.object.join()
    return base


def new_empty(name, parent=None, loc=(0.0, 0.0, 0.0)):
    e = bpy.data.objects.new(name, None)
    scene.collection.objects.link(e)
    if parent is not None:
        e.parent = parent
    e.location = Vector(loc)
    return e


# ------------------------------------------------------------------ 1) merge baseline by role
HULL_PREFIXES = ("Hull_Shell__", "Front_Armor__", "Rear_Hull__", "Side_Armor__", "Exterior_Details__", "Mount_Ring_Geometry__")
hull_base = []
left_base = []
right_base = []
unclassified = []
for o in imported_meshes:
    if o.name.startswith("Left_"):
        left_base.append(o)
    elif o.name.startswith("Right_"):
        right_base.append(o)
    elif o.name.startswith(HULL_PREFIXES):
        hull_base.append(o)
    else:
        unclassified.append(o)
print("baseline grouping: hull=%d left=%d right=%d unclassified=%d %s" % (len(hull_base), len(left_base), len(right_base), len(unclassified), [o.name for o in unclassified]))
assert not unclassified, "unclassified baseline meshes"


def join_with_dummy(name, objs):
    dummy_mesh = bpy.data.meshes.new(name)
    dummy = bpy.data.objects.new(name, dummy_mesh)
    scene.collection.objects.link(dummy)
    join_objects(dummy, objs)
    dummy.name = name
    dummy.data.name = name
    return dummy


hull_obj = join_with_dummy("Hull_Static", hull_base)
left_obj = join_with_dummy("Left_Running_Gear", left_base)
right_obj = join_with_dummy("Right_Running_Gear", right_base)
# remove all other imported objects (empties, original mesh node shells)
keep = {hull_obj, left_obj, right_obj}
for o in list(bpy.data.objects):
    if o not in keep:
        bpy.data.objects.remove(o, do_unlink=True)
print("baseline merged: hull polys=%d left polys=%d right polys=%d" % (len(hull_obj.data.polygons), len(left_obj.data.polygons), len(right_obj.data.polygons)))

# ------------------------------------------------------------------ 2) new detail geometry
hull_parts = []
left_parts = []
right_parts = []  # running gear unchanged in rev02 (no new part added there)
ID = Matrix.Identity(4)


def H(obj):
    hull_parts.append(obj)
    return obj


# ---- 2a) layered upper glacis armour -------------------------------------------------
for side in (+1, -1):
    tag = "R" if side > 0 else "L"
    fr = F_GLACIS[side]
    H(box_frame("Glacis_Applique_" + tag, fr, 0.0, 0.0, 0.0275 - 0.004, 0.74, 0.80, 0.055, "C03_Armor_Paint", 0.018))
    for bx in (-0.325, 0.325):
        for by in (-0.355, 0.355):
            H(bolt_frame(fr, bx, by, 0.051, 0.021, 0.020, name="Bolt_Glacis_Base_" + tag))
    k = 0
    for cx in (-0.235, 0.0, 0.235):
        for cy in (-0.185, 0.185):
            k += 1
            H(box_frame(f"Glacis_Block_{tag}{k}", fr, cx, cy, 0.0715, 0.20, 0.31, 0.045, "C03_Armor_Light_Paint", 0.014))
            for bx in (-0.065, 0.065):
                for by in (-0.105, 0.105):
                    H(bolt_frame(fr, cx + bx, cy + by, 0.095, 0.017, 0.016, name=f"Bolt_Glacis_Block_{tag}{k}"))
H(box_frame("Glacis_Center_Strip", F_GLACIS_C, 0.0, 0.0, 0.0175 - 0.004, 0.11, 0.78, 0.035, "C03_Armor_Paint", 0.010))
H(box_frame("Glacis_ID_Stripe", F_GLACIS_C, 0.0, 0.02, 0.035 + 0.003 - 0.002, 0.06, 0.50, 0.008, "C03_Identification_Paint", 0.003))

# ---- 2b) nose lip + headlight guards --------------------------------------------------
H(box_world("Nose_Lip_Plate", (0.0, -2.680, 0.725), (1.50, 0.095, 0.105), "C03_Armor_Paint", 0.022))
for bx in (-0.55, -0.19, 0.19, 0.55):
    H(bolt_world(f"Bolt_Nose_Lip_{bx:+.2f}", (bx, -2.7275, 0.725), (0, -1, 0), 0.022, 0.018))
for side in (+1, -1):
    tag = "R" if side > 0 else "L"
    H(box_world(f"Lamp_Guard_{tag}_Top", (side * 0.60, -2.722, 1.135), (0.32, 0.042, 0.030), "C03_Dark_Metal", 0.006))
    H(box_world(f"Lamp_Guard_{tag}_Bottom", (side * 0.60, -2.722, 0.945), (0.32, 0.042, 0.030), "C03_Dark_Metal", 0.006))
    H(box_world(f"Lamp_Guard_{tag}_Outer", (side * 0.755, -2.722, 1.040), (0.030, 0.042, 0.235), "C03_Dark_Metal", 0.006))
    H(box_world(f"Lamp_Guard_{tag}_Inner", (side * 0.445, -2.722, 1.040), (0.030, 0.042, 0.235), "C03_Dark_Metal", 0.006))

# ---- 2c) side skirts (5 bolted panels per side) ---------------------------------------
SKIRT_Y = [-1.065, -0.46, 0.145, 0.75, 1.355]
for side in (+1, -1):
    tag = "R" if side > 0 else "L"
    for i, yc in enumerate(SKIRT_Y):
        n = i + 1
        H(box_world(f"Skirt_{tag}_{n:02d}", (side * 2.095, yc, 0.885), (0.040, 0.570, 0.420), "C03_Armor_Paint", 0.018))
        H(box_world(f"Skirt_{tag}_{n:02d}_Rib", (side * 2.122, yc, 0.885), (0.018, 0.075, 0.300), "C03_Armor_Light_Paint", 0.006))
        H(box_world(f"Skirt_{tag}_{n:02d}_RubberTrim", (side * 2.118, yc, 0.688), (0.012, 0.545, 0.035), "C03_Roadwheel_Rubber", 0.004))
        for dy in (-0.20, 0.20):
            for z in (0.750, 1.030):
                H(bolt_world(f"Bolt_Skirt_{tag}_{n:02d}", (side * 2.115, yc + dy, z), (side, 0, 0), 0.021, 0.024))
        for dy in (-0.155, 0.155):
            H(cyl_frame(f"Hinge_Skirt_{tag}_{n:02d}", ID, (side * 2.122, yc + dy, 1.062), 0.022, 0.095, 'Y', "C03_Dark_Metal", 8))
    # ID stripe on the front skirt panel (outer face)
    H(box_world(f"Skirt_{tag}_ID_Mark", (side * 2.117, -1.150, 0.965), (0.008, 0.095, 0.130), "C03_Identification_Paint", 0.003))

# ---- 2d) fender stowage: spare track links, bin, tools, tarp, tie-downs ----------------
# spare track links on the left front fender (x = -1.70)
for j, yc in enumerate([-1.10, -0.78, -0.46, -0.14]):
    H(box_world(f"Spare_Link_{j+1}", (-1.70, yc, 1.9585), (0.50, 0.27, 0.045), "C03_Track_Steel", 0.010))
    for dy in (-0.090, 0.0, 0.090):
        H(box_world(f"Spare_Link_{j+1}_Grouser", (-1.70, yc + dy, 1.988), (0.46, 0.034, 0.018), "C03_Machined_Steel", 0.004))
    for bx in (-0.21, 0.21):
        H(bolt_world(f"Bolt_Spare_Link_{j+1}", (-1.70 + bx, yc, 1.981), (0, 0, 1), 0.016, 0.014, "C03_Dark_Metal"))

# stowage bin on the right rear fender (x = +1.70, y 0.85)
BX, BY = 1.70, 0.85
H(box_world("Stowage_Bin_Body", (BX, BY, 1.9785), (0.52, 0.82, 0.085), "C03_Armor_Paint", 0.020))
H(box_world("Stowage_Bin_Lid", (BX, BY, 2.032), (0.57, 0.87, 0.028), "C03_Armor_Light_Paint", 0.012))
for dy in (-0.29, 0.29):
    H(box_world(f"Stowage_Bin_Skid_{dy:+.2f}", (BX, BY + dy, 1.9425), (0.54, 0.060, 0.020), "C03_Dark_Metal", 0.006))
for dx in (-0.16, 0.16):
    H(box_world(f"Stowage_Bin_Latch_{dx:+.2f}", (BX + dx, BY - 0.432, 1.985), (0.060, 0.035, 0.055), "C03_Dark_Metal", 0.008))
    H(box_world(f"Stowage_Bin_LatchLever_{dx:+.2f}", (BX + dx, BY - 0.452, 1.975), (0.030, 0.018, 0.040), "C03_Machined_Steel", 0.004))
    H(cyl_frame(f"Hinge_Bin_Lid_{dx:+.2f}", ID, (BX + dx, BY + 0.442, 2.026), 0.020, 0.100, 'X', "C03_Dark_Metal", 8))
for dx in (-0.22, 0.22):
    for dy in (-0.36, 0.36):
        H(bolt_frame(ID, BX + dx, BY + dy, 2.046, 0.016, 0.014, name="Bolt_Bin_Lid"))

# pioneer tools on the left rear fender
H(cyl_matrix("Tool_Shovel_Handle", 0.020, 0.52, Matrix.Translation((-1.77, 0.95, 1.962)) @ Euler((math.radians(90), 0, 0)).to_matrix().to_4x4(), "C03_Dark_Metal", 8))
H(box_world("Tool_Shovel_Blade", (-1.77, 1.32, 1.958), (0.15, 0.20, 0.022), "C03_Machined_Steel", 0.007))
H(cyl_matrix("Tool_Pry_Bar", 0.015, 0.74, Matrix.Translation((-1.63, 0.95, 1.958)) @ Euler((math.radians(90), 0, 0)).to_matrix().to_4x4(), "C03_Machined_Steel", 8))
H(box_world("Tool_Pry_Bar_Hook", (-1.63, 1.335, 1.962), (0.055, 0.045, 0.026), "C03_Machined_Steel", 0.006))
for yc in (0.78, 1.12):
    H(box_world(f"Tool_Clamp_Shovel_{yc:.2f}", (-1.77, yc, 1.972), (0.075, 0.045, 0.075), "C03_Dark_Metal", 0.008))
for yc in (0.70, 1.18):
    H(box_world(f"Tool_Clamp_Pry_{yc:.2f}", (-1.63, yc, 1.970), (0.060, 0.040, 0.070), "C03_Dark_Metal", 0.008))

# rolled tarp on the right front fender
H(cyl_matrix("Tarp_Roll", 0.050, 0.70, Matrix.Translation((1.70, -0.72, 1.984)) @ Euler((math.radians(90), 0, 0)).to_matrix().to_4x4(), "C03_Roadwheel_Rubber", 12))
for yc in (-0.94, -0.50):
    H(box_world(f"Tarp_Strap_{yc:.2f}", (1.70, yc, 1.988), (0.135, 0.030, 0.115), "C03_Dark_Metal", 0.006))

# tie-down brackets on the fenders (probed surface)
for (sx, sy), fr in F_BRACKET.items():
    bx = sx * 1.84
    by = -1.28 if sy < 0 else 1.52
    H(box_frame(f"Tie_Down_{sx:+d}_{sy:+d}", fr, 0.0, 0.0, 0.018, 0.10, 0.055, 0.045, "C03_Dark_Metal", 0.008))
    H(bolt_frame(fr, 0.0, 0.0, 0.040, 0.018, 0.016, name=f"Bolt_Tie_Down_{sx:+d}_{sy:+d}"))

# ---- 2e) rear engine deck: two grilles ------------------------------------------------
for side in (+1, -1):
    tag = "R" if side > 0 else "L"
    fr = F_GRILLE[side]
    H(box_frame(f"Grille_{tag}_Base", fr, 0.0, 0.0, 0.005, 0.62, 0.66, 0.018, "C03_Seal_Black", 0.004))
    for k in range(7):
        sy = -0.210 + k * 0.070
        H(box_frame(f"Grille_{tag}_Slat_{k+1}", fr, 0.0, sy, 0.022, 0.56, 0.030, 0.030, "C03_Dark_Metal", 0.006))
    for sx in (-0.30, 0.30):
        H(box_frame(f"Grille_{tag}_Frame_Side_{sx:+.2f}", fr, sx, 0.0, 0.022, 0.045, 0.68, 0.050, "C03_Armor_Paint", 0.010))
    for sy in (-0.315, 0.315):
        H(box_frame(f"Grille_{tag}_Frame_End_{sy:+.2f}", fr, 0.0, sy, 0.022, 0.62, 0.045, 0.050, "C03_Armor_Paint", 0.010))
    for sx in (-0.30, 0.30):
        for sy in (-0.315, 0.315):
            H(bolt_frame(fr, sx, sy, 0.047, 0.018, 0.016, name=f"Bolt_Grille_{tag}"))

# ---- 2f) rear hull: access doors, exhausts, tow hooks ---------------------------------
for side in (+1, -1):
    tag = "R" if side > 0 else "L"
    fr = F_REAR_DOOR[side]
    H(box_frame(f"Rear_Access_Door_{tag}", fr, 0.0, 0.0, 0.025 - 0.004, 0.50, 0.44, 0.050, "C03_Armor_Paint", 0.016))
    for hx in (-0.17, 0.17):
        H(cyl_frame(f"Hinge_Rear_Door_{tag}", fr, (hx, 0.205, 0.050), 0.022, 0.110, 'X', "C03_Dark_Metal", 8))
    for lx in (-0.15, 0.15):
        H(box_frame(f"Latch_Rear_Door_{tag}", fr, lx, -0.175, 0.056, 0.060, 0.050, 0.030, "C03_Machined_Steel", 0.006))
    for bx in (-0.20, 0.20):
        for by in (-0.165, 0.14):
            H(bolt_frame(fr, bx, by, 0.046, 0.018, 0.016, name=f"Bolt_Rear_Door_{tag}"))
# unit ID plate on the left rear door
fr = F_REAR_DOOR[-1]
H(box_frame("Rear_ID_Plate", fr, 0.0, 0.02, 0.050 + 0.004 - 0.001, 0.14, 0.10, 0.008, "C03_Identification_Paint", 0.003))

for side in (+1, -1):
    tag = "R" if side > 0 else "L"
    fr = F_EXHAUST[side]
    H(cyl_frame(f"Exhaust_Pipe_{tag}", fr, (0.0, 0.0, 0.062), 0.064, 0.15, 'Z', "C03_Dark_Metal", 12))
    H(cyl_frame(f"Exhaust_Collar_{tag}", fr, (0.0, 0.0, 0.030), 0.090, 0.050, 'Z', "C03_Machined_Steel", 12))
    H(cyl_frame(f"Exhaust_Bore_{tag}", fr, (0.0, 0.0, 0.130), 0.048, 0.020, 'Z', "C03_Seal_Black", 12))

for side in (+1, -1):
    tag = "R" if side > 0 else "L"
    H(box_world(f"Tow_Hook_Rear_{tag}", (side * 0.50, 2.786, 0.865), (0.10, 0.050, 0.13), "C03_Dark_Metal", 0.012))
    H(cyl_frame(f"Tow_Pin_Rear_{tag}", ID, (side * 0.50, 2.792, 0.795), 0.022, 0.15, 'X', "C03_Machined_Steel", 8))

# ---- 2g) front deck access panels -----------------------------------------------------
for side in (+1, -1):
    tag = "R" if side > 0 else "L"
    fr = F_DECK_PANEL[side]
    H(box_frame(f"Deck_Access_Panel_{tag}", fr, 0.0, 0.0, 0.009 - 0.003, 0.40, 0.32, 0.018, "C03_Armor_Paint", 0.008))
    for bx in (-0.15, 0.15):
        for by in (-0.11, 0.11):
            H(bolt_frame(fr, bx, by, 0.015, 0.016, 0.016, name=f"Bolt_Deck_Panel_{tag}"))
    H(cyl_frame(f"Hinge_Deck_Panel_{tag}", fr, (0.0, 0.165, 0.016), 0.016, 0.14, 'X', "C03_Dark_Metal", 8))

print("detail parts: hull=%d" % len(hull_parts))

# ------------------------------------------------------------------ 3) keep editable source copies
src_coll = bpy.data.collections.new("Source_Parts_Rev02")
scene.collection.children.link(src_coll)
for o in hull_parts:
    cp = o.copy()
    cp.data = o.data.copy()
    cp.name = "SRC_" + o.name
    src_coll.objects.link(cp)
src_coll.hide_viewport = True
src_coll.hide_render = True

# ------------------------------------------------------------------ 4) merge details into final meshes
join_objects(hull_obj, hull_parts)
hull_obj.name = "Hull_Static"
hull_obj.data.name = "Hull_Static_Rev02"
left_obj.name = "Left_Running_Gear"
left_obj.data.name = "Left_Running_Gear_Rev02"
right_obj.name = "Right_Running_Gear"
right_obj.data.name = "Right_Running_Gear_Rev02"


# ------------------------------------------------------------------ 5) UVs (cube projection, 2 m tile)
def cube_uv(obj, cube_size=2.0):
    _activate(obj)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    try:
        bpy.ops.uv.cube_project(cube_size=cube_size, correct_aspect=False, scale_to_bounds=False)
    except TypeError:
        bpy.ops.uv.cube_project(cube_size=cube_size)
    bpy.ops.object.mode_set(mode='OBJECT')


for o in (hull_obj, left_obj, right_obj):
    if not o.data.uv_layers:
        o.data.uv_layers.new(name="UVMap")
    cube_uv(o, 2.0)
    # merge duplicate vertices created by join at identical positions is skipped on purpose
    # (custom normals / hard edges from the baseline are preserved).

# ------------------------------------------------------------------ 6) hierarchy
root = new_empty("Chassis_03_Heavy")
hull_e = new_empty("Chassis_Hull", root)
left_e = new_empty("Left_Track_System", root)
right_e = new_empty("Right_Track_System", root)
iface = new_empty("TURRET_MOUNT_INTERFACE", root)
anchor = new_empty("TURRET_MOUNT_ANCHOR", iface, (0.0, 0.0, 1.94))
hull_obj.parent = hull_e
left_obj.parent = left_e
right_obj.parent = right_e
final_objs = [root, hull_e, hull_obj, left_obj, left_e, right_obj, right_e, iface, anchor]

# ------------------------------------------------------------------ 7) report + export
def mesh_stats(objs):
    tris = 0
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        me = o.data
        me.calc_loop_triangles()
        tris += len(me.loop_triangles)
        for v in me.vertices:
            w = o.matrix_world @ v.co
            mn = Vector((min(mn.x, w.x), min(mn.y, w.y), min(mn.z, w.z)))
            mx = Vector((max(mx.x, w.x), max(mx.y, w.y), max(mx.z, w.z)))
    return tris, mn, mx


tris, mn, mx = mesh_stats([hull_obj, left_obj, right_obj])
# Blender (x, y, z) -> glTF (x, z, -y)
g_min = [round(mn.x, 4), round(mn.z, 4), round(-mx.y, 4)]
g_max = [round(mx.x, 4), round(mx.z, 4), round(-mn.y, 4)]
g_size = [round(mx.x - mn.x, 4), round(mx.z - mn.z, 4), round(mx.y - mn.y, 4)]

for o in (hull_obj, left_obj, right_obj):
    _activate(o)
    bpy.ops.object.material_slot_remove_unused()

bpy.ops.object.select_all(action='DESELECT')
for o in final_objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = root

export_kwargs = dict(
    filepath=GLB_OUT, export_format='GLB', use_selection=True, export_apply=True,
    export_yup=True, export_animations=False, export_cameras=False, export_lights=False,
    export_extras=False, export_materials='EXPORT', export_normals=True, export_texcoords=True,
    export_image_format='AUTO',
)
try:
    bpy.ops.export_scene.gltf(**export_kwargs)
except TypeError as e:
    print("export TypeError:", e)
    raise

report = {
    "glb": GLB_OUT,
    "glb_bytes": os.path.getsize(GLB_OUT),
    "triangles": tris,
    "gltf_bounds_min": g_min,
    "gltf_bounds_max": g_max,
    "gltf_bounds_size": g_size,
    "hull_static": {
        "verts": len(hull_obj.data.vertices),
        "polys": len(hull_obj.data.polygons),
        "materials": [m.name if m else None for m in hull_obj.data.materials],
    },
    "left_running_gear": {"verts": len(left_obj.data.vertices), "polys": len(left_obj.data.polygons), "materials": [m.name if m else None for m in left_obj.data.materials]},
    "right_running_gear": {"verts": len(right_obj.data.vertices), "polys": len(right_obj.data.polygons), "materials": [m.name if m else None for m in right_obj.data.materials]},
    "detail_parts_created": len(hull_parts),
    "material_count": len([m for m in bpy.data.materials if m.name.startswith("C03_")]),
}
with open(REPORT_OUT, "w", encoding="utf-8") as f:
    json.dump(report, f, indent=1)
print("BUILD REPORT", json.dumps(report, indent=1))

# ------------------------------------------------------------------ 8) save editable .blend
for img in bpy.data.images:
    if img.source == 'FILE' and not img.packed_file:
        try:
            img.pack()
        except Exception as e:
            print("pack failed", img.name, e)
bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
print("saved blend", BLEND_OUT)
