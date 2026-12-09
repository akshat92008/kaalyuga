"""
Blender 5.3+ Batch Rigged Character, Animation & Weapon Exporter -> Godot 4.7 GLBs
- Transfers VGROUP_WEIGHTS cleanly from Mixamo-rigged `*_generate.fbx` onto artist-UV-unwrapped `*_texture.fbx`
- Preserves 100% native UVs & PBR albedo textures without seam tearing
- Normalizes Mixamo 0.01 cm rigs to upright 1.0m Godot scale & strips X/Z horizontal root drift from Hips
- Packs full separate Mixamo combat animation packs into clean NLA strips
"""

import os
import sys
import zipfile
import tempfile
import shutil
import bpy
import mathutils

sys.path.insert(0, os.path.dirname(__file__))
from anime_mesh_polish import (
    polish_material_textures_to_anime_flats,
    apply_anime_smooth_transferred_normals,
    bake_vertex_outline_weights,
    ensure_weapon_blade_sockets,
)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
OUT_DIR = os.path.join(ROOT, "godot_kaliyuga", "assets", "models")
os.makedirs(OUT_DIR, exist_ok=True)

ANIM_BASE = os.path.join(ROOT, "new 3D assets and animations", "Animations")
MODEL_BASE = os.path.join(ROOT, "new 3D assets and animations", "3D Models")


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def decimate_mesh(mesh_obj, target_tris: int):
    bpy.context.view_layer.objects.active = mesh_obj
    tri_count = sum(max(1, len(p.vertices) - 2) for p in mesh_obj.data.polygons)
    if tri_count <= target_tris or tri_count == 0:
        return tri_count, tri_count
    ratio = max(0.03, min(1.0, float(target_tris) / float(tri_count)))
    mod = mesh_obj.modifiers.new(name="GodotDecimate", type="DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = ratio
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    new_tris = sum(max(1, len(p.vertices) - 2) for p in mesh_obj.data.polygons)
    return tri_count, new_tris


def assign_anime_material(mesh_obj, albedo_path: str):
    existing_tex = None
    for m in mesh_obj.data.materials:
        if m and m.use_nodes:
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image is not None:
                    existing_tex = n.image
                    break
        if existing_tex:
            break

    mat = bpy.data.materials.new(name=f"{mesh_obj.name}_AnimeMat")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.90
    img = bpy.data.images.load(albedo_path) if (albedo_path and os.path.exists(albedo_path)) else existing_tex
    if img is not None:
        tex_node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex_node.image = img
        mat.node_tree.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    mesh_obj.data.materials.clear()
    mesh_obj.data.materials.append(mat)


def normalize_hips_action_fcurves(action, loc_scale: float):
    """Scale bone location fcurves cm->m AND lock horizontal X/Z drift on Hips so CharacterBody3D owns movement."""
    def _process_fcurves(fcurves):
        for fc in fcurves:
            if not fc.data_path.endswith(".location"):
                continue
            is_hips = "Hips" in fc.data_path
            # In Mixamo bone space after transform_apply: index 0=X lateral, 1=Y vertical height, 2=Z forward
            if is_hips and fc.array_index in (0, 2):
                for kp in fc.keyframe_points:
                    kp.co[1] = 0.0
                    kp.handle_left[1] = 0.0
                    kp.handle_right[1] = 0.0
            elif abs(loc_scale - 1.0) >= 1e-4:
                for kp in fc.keyframe_points:
                    kp.co[1] *= loc_scale
                    kp.handle_left[1] *= loc_scale
                    kp.handle_right[1] *= loc_scale

    if hasattr(action, "layers"):
        for lay in action.layers:
            for st in lay.strips:
                if hasattr(st, "channelbags"):
                    for cb in st.channelbags:
                        _process_fcurves(cb.fcurves)
    if hasattr(action, "fcurves"):
        _process_fcurves(action.fcurves)


def push_action_nla(armature_obj, action, clip_name: str, loc_scale: float = 1.0):
    if not armature_obj.animation_data:
        armature_obj.animation_data_create()
    act_copy = action.copy()
    act_copy.name = clip_name
    act_copy.use_fake_user = True
    normalize_hips_action_fcurves(act_copy, loc_scale)
    track = armature_obj.animation_data.nla_tracks.new()
    track.name = clip_name
    strip = track.strips.new(clip_name, int(act_copy.frame_range[0]), act_copy)
    if hasattr(act_copy, "slots") and len(act_copy.slots) > 0:
        try:
            strip.action_slot = act_copy.slots[0]
        except Exception:
            pass


def bind_and_export_character(
    out_name: str,
    rig_fbx: str,
    tex_fbx: str,
    albedo_png: str,
    target_tris: int,
    clip_map: dict,
):
    reset_scene()
    if not os.path.exists(rig_fbx):
        print(f"[SKIP] {out_name}: missing rig {rig_fbx}")
        return
    if tex_fbx and not os.path.exists(tex_fbx):
        print(f"[SKIP] {out_name}: missing tex {tex_fbx}")
        return

    bpy.ops.import_scene.fbx(filepath=rig_fbx, automatic_bone_orientation=True)
    arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    rig_meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not arms or not rig_meshes:
        print(f"[SKIP] {out_name}: no armature/mesh in {rig_fbx}")
        return
    arm = arms[0]
    rig_mesh = rig_meshes[0]

    # Use native textured mesh via weight transfer if tex_fbx differs from rig_fbx
    if tex_fbx and os.path.abspath(tex_fbx) != os.path.abspath(rig_fbx):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=tex_fbx, automatic_bone_orientation=True)
        tex_meshes = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
        if not tex_meshes:
            print(f"[SKIP] {out_name}: no mesh inside {tex_fbx}")
            return
        tex_mesh = tex_meshes[0]

        # Keep Rudra in clean rest pose and align tex_mesh bounding box onto rig_mesh before weight transfer
        if arm.animation_data:
            arm.animation_data.action = None
            for tr in list(arm.animation_data.nla_tracks):
                arm.animation_data.nla_tracks.remove(tr)
        for pb in arm.pose.bones:
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
            pb.rotation_euler = (0.0, 0.0, 0.0)
            pb.scale = (1.0, 1.0, 1.0)
        bpy.context.view_layer.update()

        def _world_bbox(obj):
            pts = [obj.matrix_world @ mathutils.Vector(c) for c in obj.bound_box]
            mins = mathutils.Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
            maxs = mathutils.Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
            return mins, maxs

        g_min, g_max = _world_bbox(rig_mesh)
        t_min, t_max = _world_bbox(tex_mesh)
        g_span = g_max - g_min
        t_span = t_max - t_min
        if t_span.z > 0.05 and abs(g_span.z / t_span.z - 1.0) > 0.03:
            s_ratio = g_span.z / t_span.z
            tex_mesh.scale = (tex_mesh.scale.x * s_ratio, tex_mesh.scale.y * s_ratio, tex_mesh.scale.z * s_ratio)
            bpy.context.view_layer.update()
            t_min, t_max = _world_bbox(tex_mesh)
        g_ctr = (g_min + g_max) * 0.5
        t_ctr = (t_min + t_max) * 0.5
        # Align X/Y centers and exact Z foot base (g_min.z vs t_min.z)
        tex_mesh.location += mathutils.Vector((g_ctr.x - t_ctr.x, g_ctr.y - t_ctr.y, g_min.z - t_min.z))
        bpy.context.view_layer.update()

        for vg in rig_mesh.vertex_groups:
            if vg.name not in tex_mesh.vertex_groups:
                tex_mesh.vertex_groups.new(name=vg.name)

        dt = tex_mesh.modifiers.new(name="DT_Weights", type="DATA_TRANSFER")
        dt.object = rig_mesh
        dt.use_vert_data = True
        dt.data_types_verts = {"VGROUP_WEIGHTS"}
        dt.vert_mapping = "POLYINTERP_NEAREST"
        bpy.context.view_layer.objects.active = tex_mesh
        bpy.ops.object.modifier_apply(modifier="DT_Weights")

        bpy.data.objects.remove(rig_mesh, do_unlink=True)
        bpy.context.view_layer.update()
        target_mesh = tex_mesh
    else:
        target_mesh = rig_mesh

    # Clear dummy bind-pose action + pose offsets on Armature BEFORE applying transforms
    if arm.animation_data:
        arm.animation_data.action = None
        for tr in list(arm.animation_data.nla_tracks):
            arm.animation_data.nla_tracks.remove(tr)
    for pb in arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)

    # Decimate cleanly BEFORE applying transforms and binding Armature modifier
    before_t, after_t = decimate_mesh(target_mesh, target_tris)
    assign_anime_material(target_mesh, albedo_png)

    # Unparent target_mesh first so Armature + Mesh transforms apply independently without matrix_parent_inverse skew!
    arm_scale = arm.scale.y
    if target_mesh.parent is not None:
        mw = target_mesh.matrix_world.copy()
        target_mesh.parent = None
        target_mesh.matrix_world = mw

    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    bpy.ops.object.select_all(action="DESELECT")
    target_mesh.select_set(True)
    bpy.context.view_layer.objects.active = target_mesh
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    target_mesh.parent = arm
    target_mesh.matrix_parent_inverse = mathutils.Matrix.Identity(4)
    if not any(m.type == "ARMATURE" for m in target_mesh.modifiers):
        amod = target_mesh.modifiers.new(name="Armature", type="ARMATURE")
        amod.object = arm

    loc_factor = arm_scale if arm_scale < 0.05 else 1.0
    kept_actions = set()
    packed = 0
    for clip_name, cpath in clip_map.items():
        if not os.path.exists(cpath):
            print(f"  [CLIP SKIP] {clip_name}: {cpath}")
            continue
        before_objs = set(bpy.data.objects)
        before_acts = set(bpy.data.actions)
        bpy.ops.import_scene.fbx(filepath=cpath, automatic_bone_orientation=True)
        new_objs = [o for o in bpy.data.objects if o not in before_objs]
        new_acts = [a for a in bpy.data.actions if a not in before_acts]
        chosen = max(new_acts, key=lambda a: a.frame_range[1], default=None)
        for o in new_objs:
            bpy.data.objects.remove(o, do_unlink=True)
        if chosen:
            push_action_nla(arm, chosen, clip_name, loc_factor)
            kept_actions.add(clip_name)
            packed += 1

    # Purge raw Layer0 source actions so GLB never keeps unscaled 70m-tall Hips actions!
    if arm.animation_data:
        arm.animation_data.action = None
    for act in list(bpy.data.actions):
        if act.name not in kept_actions:
            bpy.data.actions.remove(act)

    polish_material_textures_to_anime_flats(target_mesh, is_character=True)
    apply_anime_smooth_transferred_normals(target_mesh, smooth_iterations=12, smooth_factor=0.65, mix_factor=0.82)
    bake_vertex_outline_weights(target_mesh, is_weapon=False)

    out_glb = os.path.join(OUT_DIR, f"{out_name}.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format="GLB",
        export_normals=True,
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=False,
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
    )
    print(f"[OK] {out_name}.glb: {before_t} -> {after_t} tris | {packed}/{len(clip_map)} clips")


def export_static_weapon(out_name: str, fbx_path: str, albedo_png: str, target_tris: int = 8000):
    reset_scene()
    if not os.path.exists(fbx_path):
        print(f"[SKIP WEAPON] {out_name}: missing {fbx_path}")
        return
    bpy.ops.import_scene.fbx(filepath=fbx_path, automatic_bone_orientation=True)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        print(f"[SKIP WEAPON] {out_name}: no mesh")
        return
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    mesh = bpy.context.view_layer.objects.active
    b, a = decimate_mesh(mesh, target_tris)
    assign_anime_material(mesh, albedo_png)

    # Normalize weapon height along Y and center X/Z so bone socket scaling is predictable (~1.25m length)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    zs = [v.co.z for v in mesh.data.vertices]
    ys = [v.co.y for v in mesh.data.vertices]
    xs = [v.co.x for v in mesh.data.vertices]
    span = max(max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs), 0.001)
    s = 1.25 / span
    mesh.scale = (s, s, s)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    polish_material_textures_to_anime_flats(mesh, is_character=False)
    apply_anime_smooth_transferred_normals(mesh, smooth_iterations=5, smooth_factor=0.45, mix_factor=0.55)
    bake_vertex_outline_weights(mesh, is_weapon=True)
    ensure_weapon_blade_sockets(mesh, out_name)

    out_glb = os.path.join(OUT_DIR, f"{out_name}.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format="GLB",
        export_normals=True,
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=False,
        export_animations=False,
    )
    print(f"[OK WEAPON] {out_name}.glb: {b} -> {a} tris")


def main():
    # Optional CLI filter to export subset quickly: blender -b -P script.py -- ghoul oracle
    filters = []
    if "--" in sys.argv:
        filters = sys.argv[sys.argv.index("--") + 1:]

    def want(key: str) -> bool:
        return not filters or any(f in key for f in filters)

    # Extract Pro Melee Axe Pack (7).zip to temp folder for Horned_Warlord_of_the_Abyss Susanoo
    tmp_axe7 = tempfile.mkdtemp(prefix="axe7_")
    axe7_zip = os.path.join(ROOT, "Pro Melee Axe Pack (7).zip")
    if os.path.exists(axe7_zip):
        with zipfile.ZipFile(axe7_zip) as z:
            z.extractall(tmp_axe7)

    try:
        if want("enemy_ghoul"):
            p = os.path.join(ANIM_BASE, "Great Sword Pack")
            m = os.path.join(MODEL_BASE, "Bleeding_Crown_Ghoul", "Meshy_AI_Bleeding_Crown_Ghoul_20261111_texture_fbx")
            bind_and_export_character(
                "enemy_ghoul",
                os.path.join(p, "Meshy_AI_Bleeding_Crown_Ghoul_20261111_generate.fbx"),
                os.path.join(m, "Meshy_AI_Bleeding_Crown_Ghoul_20261111_texture.fbx"),
                os.path.join(m, "Meshy_AI_Bleeding_Crown_Ghoul_20261111_texture.png"),
                18000,
                {
                    "idle": os.path.join(p, "great sword idle.fbx"),
                    "run": os.path.join(p, "great sword run.fbx"),
                    "attack": os.path.join(p, "great sword slash.fbx"),
                    "heavy": os.path.join(p, "great sword jump attack.fbx"),
                    "hurt": os.path.join(p, "great sword impact.fbx"),
                    "stagger": os.path.join(p, "great sword impact (2).fbx"),
                    "death": os.path.join(p, "two handed sword death.fbx"),
                },
            )

        if want("enemy_ashen_oracle"):
            p = os.path.join(ANIM_BASE, "Pro Magic Pack")
            m = os.path.join(MODEL_BASE, "Ashen_Oracle", "Meshy_AI_Ashen_Oracle_20261111_texture_fbx")
            bind_and_export_character(
                "enemy_ashen_oracle",
                os.path.join(p, "Meshy_AI_Ashen_Oracle_20261111_generate.fbx"),
                os.path.join(m, "Meshy_AI_Ashen_Oracle_20261111_texture.fbx"),
                os.path.join(m, "Meshy_AI_Ashen_Oracle_20261111_texture.png"),
                18000,
                {
                    "idle": os.path.join(p, "Standing Idle 03.fbx"),
                    "run": os.path.join(p, "Standing Run Forward.fbx"),
                    "attack": os.path.join(p, "Standing 1H Magic Attack 01.fbx"),
                    "heavy": os.path.join(p, "Standing 2H Magic Area Attack 02.fbx"),
                    "hurt": os.path.join(p, "Standing React Small From Front.fbx"),
                    "stagger": os.path.join(p, "Standing React Large From Front.fbx"),
                    "death": os.path.join(p, "Standing React Death Forward.fbx"),
                },
            )

        if want("enemy_bloodforge_warden"):
            p = os.path.join(ANIM_BASE, "Pro Sword and Shield Pack")
            m = os.path.join(MODEL_BASE, "Horned_Warlord_of_the_Bloodforge_v2", "Meshy_AI_Horned_Warlord_of_the_Bloodforge_20261031_texture_fbx")
            bind_and_export_character(
                "enemy_bloodforge_warden",
                os.path.join(p, "Meshy_AI_Horned_Warlord_of_the_Bloodforge_20261031_generate.fbx"),
                os.path.join(m, "Meshy_AI_Horned_Warlord_of_the_Bloodforge_20261031_texture.fbx"),
                os.path.join(m, "Meshy_AI_Horned_Warlord_of_the_Bloodforge_20261031_texture.png"),
                20000,
                {
                    "idle": os.path.join(p, "sword and shield idle.fbx"),
                    "run": os.path.join(p, "sword and shield run.fbx"),
                    "attack": os.path.join(p, "sword and shield slash.fbx"),
                    "swipe": os.path.join(p, "sword and shield slash (2).fbx"),
                    "slam": os.path.join(p, "sword and shield attack (3).fbx"),
                    "heavy": os.path.join(p, "sword and shield attack (4).fbx"),
                    "block": os.path.join(p, "sword and shield block idle.fbx"),
                    "roar": os.path.join(p, "sword and shield power up.fbx"),
                    "hurt": os.path.join(p, "sword and shield impact.fbx"),
                    "stagger": os.path.join(p, "sword and shield impact (2).fbx"),
                    "death": os.path.join(p, "sword and shield death.fbx"),
                },
            )

        if want("enemy_bloodmaw_brute"):
            p = os.path.join(ANIM_BASE, "Creature Pack")
            m = os.path.join(MODEL_BASE, "Bloodmaw_Brute", "Meshy_AI_Bloodmaw_Brute_20261111_texture_fbx")
            bind_and_export_character(
                "enemy_bloodmaw_brute",
                os.path.join(p, "Meshy_AI_Bloodmaw_Brute_20261111_generate (1).fbx"),
                os.path.join(m, "Meshy_AI_Bloodmaw_Brute_20261111_texture.fbx"),
                os.path.join(m, "Meshy_AI_Bloodmaw_Brute_20261111_texture.png"),
                19000,
                {
                    "idle": os.path.join(p, "mutant breathing idle.fbx"),
                    "run": os.path.join(p, "mutant run.fbx"),
                    "attack": os.path.join(p, "mutant swiping.fbx"),
                    "swipe": os.path.join(p, "mutant punch.fbx"),
                    "slam": os.path.join(p, "mutant jump attack.fbx"),
                    "roar": os.path.join(p, "mutant roaring.fbx"),
                    "hurt": os.path.join(p, "mutant flexing muscles.fbx"),
                    "stagger": os.path.join(p, "mutant roaring.fbx"),
                    "death": os.path.join(p, "mutant dying.fbx"),
                },
            )

        if want("enemy_surpanakha_archer"):
            p_bow = os.path.join(ANIM_BASE, "Pro Longbow Pack (1)")
            p_mag = os.path.join(ANIM_BASE, "Pro Magic Pack (1)")
            p_axe = os.path.join(ANIM_BASE, "Pro Melee Axe Pack (6)")
            m = os.path.join(MODEL_BASE, "Infernal_Gold_Warlord")
            bind_and_export_character(
                "enemy_surpanakha_archer",
                os.path.join(p_bow, "Meshy_AI_Infernal_Gold_Warlord_20261115_generate.fbx"),
                os.path.join(m, "Meshy_AI_Infernal_Gold_Warlord_20261115_texture.fbx"),
                os.path.join(m, "Meshy_AI_Infernal_Gold_Warlord_20261115_texture.png"),
                20000,
                {
                    "idle": os.path.join(p_bow, "standing idle 01.fbx"),
                    "run": os.path.join(p_bow, "standing run forward.fbx"),
                    "attack": os.path.join(p_bow, "standing aim recoil.fbx"),
                    "heavy": os.path.join(p_mag, "Standing 2H Magic Area Attack 02.fbx"),
                    "roar": os.path.join(p_axe, "standing taunt battlecry.fbx"),
                    "hurt": os.path.join(p_bow, "standing react small from front.fbx"),
                    "stagger": os.path.join(p_mag, "Standing React Large From Front.fbx"),
                    "death": os.path.join(p_bow, "standing death backward 01.fbx"),
                },
            )

        if want("boss_vrikodara"):
            p = os.path.join(ANIM_BASE, "Pro Melee Axe Pack (5)")
            p_mag = os.path.join(ANIM_BASE, "Lite Magic Pack")
            m = os.path.join(MODEL_BASE, "Crimson_Skull_Warlord_v2", "Meshy_AI_Crimson_Skull_Warlord_20261030_texture_fbx")
            bind_and_export_character(
                "boss_vrikodara",
                os.path.join(p, "Meshy_AI_Crimson_Skull_Warlord_20261030_generate.fbx"),
                os.path.join(m, "Meshy_AI_Crimson_Skull_Warlord_20261030_texture.fbx"),
                os.path.join(m, "Meshy_AI_Crimson_Skull_Warlord_20261030_texture.png"),
                28000,
                {
                    "idle": os.path.join(p, "standing idle.fbx"),
                    "run": os.path.join(p, "standing run forward.fbx"),
                    "attack": os.path.join(p, "standing melee combo attack ver. 1.fbx"),
                    "swipe": os.path.join(p, "standing melee attack 360 high.fbx"),
                    "heavy": os.path.join(p, "standing melee attack downward.fbx"),
                    "slam": os.path.join(p, "standing melee run jump attack.fbx"),
                    "roar": os.path.join(p, "standing taunt battlecry.fbx"),
                    "hurt": os.path.join(p, "standing react large gut.fbx"),
                    "stagger": os.path.join(p, "standing react large from left.fbx"),
                    "death": os.path.join(ROOT, "public", "animations", "lite_magic", "Standing React Death Backward.fbx"),
                },
            )

        if want("enemy_bellhorn_warden"):
            p = os.path.join(ANIM_BASE, "Creature Pack (4)")
            m = os.path.join(MODEL_BASE, "Bellhorn_Warlord", "Meshy_AI_Bellhorn_Warlord_20261114_texture_fbx")
            bind_and_export_character(
                "enemy_bellhorn_warden",
                os.path.join(p, "Meshy_AI_Bellhorn_Warlord_20261114_generate.fbx"),
                os.path.join(m, "Meshy_AI_Bellhorn_Warlord_20261114_texture.fbx"),
                os.path.join(m, "Meshy_AI_Bellhorn_Warlord_20261114_texture.png"),
                19000,
                {
                    "idle": os.path.join(p, "mutant breathing idle.fbx"),
                    "run": os.path.join(p, "mutant run.fbx"),
                    "punch": os.path.join(p, "mutant punch.fbx"),
                    "swipe": os.path.join(p, "mutant swiping.fbx"),
                    "slam": os.path.join(p, "mutant jump attack.fbx"),
                    "roar": os.path.join(p, "mutant roaring.fbx"),
                    "stagger": os.path.join(p, "mutant flexing muscles.fbx"),
                    "death": os.path.join(p, "mutant dying.fbx"),
                },
            )

        if want("boss_dundubhi"):
            p = os.path.join(ROOT, "public", "kaalyuga", "anims", "dundubhi")
            p_bell = os.path.join(ROOT, "public", "kaalyuga", "anims", "bellhorn")
            m = os.path.join(ROOT, "public", "models", "Meshy_AI_Runebound_Minotaur_Warlord_20261025_texture_fbx")
            bind_and_export_character(
                "boss_dundubhi",
                os.path.join(m, "Meshy_AI_Runebound_Minotaur_Warlord_Animations.fbx"),
                os.path.join(m, "Meshy_AI_Runebound_Minotaur_Warlord_20261025_texture.fbx"),
                os.path.join(m, "Meshy_AI_Runebound_Minotaur_Warlord_20261025_texture.png"),
                28000,
                {
                    "idle": os.path.join(p, "idle.fbx"),
                    "run": os.path.join(p, "run.fbx"),
                    "swipe": os.path.join(p, "swipe.fbx"),
                    "slam": os.path.join(p, "slam.fbx"),
                    "roar": os.path.join(p, "roar.fbx"),
                    "stagger": os.path.join(p_bell, "stagger.fbx"),
                    "death": os.path.join(p_bell, "death.fbx"),
                },
            )

        if want("susanoo_kala_bhairava"):
            m = os.path.join(MODEL_BASE, "Horned_Warlord_of_the_Abyss")
            p_axe6 = os.path.join(ANIM_BASE, "Pro Melee Axe Pack (6)")
            rig_abyss = os.path.join(ROOT, "public", "animations", "creature_pack", "Meshy_AI_Horned_Warlord_of_the_Abyss_20261120_generate.fbx")
            if not os.path.exists(rig_abyss):
                rig_abyss = os.path.join(p_axe6, "Meshy_AI_Infernal_Gold_Warlord_20261115_generate.fbx")
            bind_and_export_character(
                "susanoo_kala_bhairava",
                rig_abyss,
                os.path.join(m, "Meshy_AI_Horned_Warlord_of_the_Abyss_20261120_texture.fbx"),
                os.path.join(m, "Meshy_AI_Horned_Warlord_of_the_Abyss_20261120_texture.png"),
                20000,
                {
                    "idle": os.path.join(p_axe6, "standing idle.fbx"),
                    "attack": os.path.join(p_axe6, "standing melee attack downward.fbx"),
                    "heavy": os.path.join(p_axe6, "standing melee attack 360 high.fbx"),
                    "roar": os.path.join(p_axe6, "standing taunt battlecry.fbx"),
                },
            )

        if want("npc_lohakara"):
            p_axe = os.path.join(ANIM_BASE, "Pro Melee Axe Pack (6)")
            m = os.path.join(MODEL_BASE, "Molten_Forge_Titan")
            bind_and_export_character(
                "npc_lohakara",
                os.path.join(p_axe, "Meshy_AI_Infernal_Gold_Warlord_20261115_generate.fbx"),
                os.path.join(m, "Meshy_AI_Molten_Forge_Titan_20261120_texture.fbx"),
                os.path.join(m, "Meshy_AI_Molten_Forge_Titan_20261120_texture.png"),
                16000,
                {
                    "idle": os.path.join(p_axe, "standing idle looking ver. 1.fbx"),
                    "roar": os.path.join(p_axe, "standing taunt chest thump.fbx"),
                },
            )

        # Standalone Weapons
        if want("weapons"):
            export_static_weapon(
                "khadga_weapon",
                os.path.join(MODEL_BASE, "Emberfang", "Meshy_AI_Emberfang_20261114_texture.fbx"),
                os.path.join(MODEL_BASE, "Emberfang", "Meshy_AI_Emberfang_20261114_texture.png"),
                6000,
            )
            export_static_weapon(
                "vajra_shula_weapon",
                os.path.join(ROOT, "public", "models", "Meshy_AI_Bloodforged_Trident_A_1025041928_texture_fbx", "Meshy_AI_Bloodforged_Trident_A_1025041928_texture.fbx"),
                os.path.join(ROOT, "public", "models", "Meshy_AI_Bloodforged_Trident_A_1025041928_texture_fbx", "Meshy_AI_Bloodforged_Trident_A_1025041928_texture.png"),
                7000,
            )
            export_static_weapon(
                "reaver_weapon",
                os.path.join(MODEL_BASE, "Crescent_Reaver", "Meshy_AI_Crescent_Reaver_20261111_texture_fbx", "Meshy_AI_Crescent_Reaver_20261111_texture.fbx"),
                os.path.join(MODEL_BASE, "Crescent_Reaver", "Meshy_AI_Crescent_Reaver_20261111_texture_fbx", "Meshy_AI_Crescent_Reaver_20261111_texture.png"),
                6000,
            )
            export_static_weapon(
                "shield_aegis",
                os.path.join(MODEL_BASE, "Molten_Oni_Aegis", "Meshy_AI_Molten_Oni_Aegis_20261114_texture_fbx", "Meshy_AI_Molten_Oni_Aegis_20261114_texture.fbx"),
                os.path.join(MODEL_BASE, "Molten_Oni_Aegis", "Meshy_AI_Molten_Oni_Aegis_20261114_texture_fbx", "Meshy_AI_Molten_Oni_Aegis_20261114_texture.png"),
                6000,
            )
            export_static_weapon(
                "mace_embermaw",
                os.path.join(MODEL_BASE, "Embermaw_Mace", "Meshy_AI_Embermaw_Mace_20261114_texture_fbx", "Meshy_AI_Embermaw_Mace_20261114_texture.fbx"),
                os.path.join(MODEL_BASE, "Embermaw_Mace", "Meshy_AI_Embermaw_Mace_20261114_texture_fbx", "Meshy_AI_Embermaw_Mace_20261114_texture.png"),
                7000,
            )
    finally:
        shutil.rmtree(tmp_axe7, ignore_errors=True)


if __name__ == "__main__":
    main()
