"""
Blender 5.3+ Master Anime GLB Builder & Polisher for `godot_kaliyuga/assets/models/`
- Rebuilds `rudra_hero.glb` cleanly from `public/kaalyuga/rudra/rigged.fbx` + `/kaalyuga/anims/rudra/*.fbx`
  so `idle` is a true standing combat idle (replacing Casual_Walk!).
- Fixes `npc_lohakara.glb` upright idle stance from `Pro Melee Axe Pack (6)/standing idle.fbx`.
- Normalizes true animated `idle` height & foot grounding (`Z_min = 0.0`) so Dundubhi (was 1.19m!) &
  Bloodmaw Brute (was 1.14m!) scale to commanding proportions.
- Applies Anime Pigment Lift + Anti-Chalk + 3-Pass Bilateral Flat-Cel Texture Remaster.
- Applies Smooth Transferred Normals (`CUSTOM_NORMAL`) + Vertex Outline Weights (`COLOR_0`).
- Embeds `Socket_BladeRoot` & `Socket_BladeTip` inside weapon GLBs.
"""

import os
import sys
import glob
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
MODELS_DIR = os.path.join(ROOT, "godot_kaliyuga", "assets", "models")

WEAPON_KEYS = ("weapon", "mace_", "shield_")

# Target upright animated idle height in Blender/glTF base units (meters before Godot actor multiplier)
TARGET_IDLE_HEIGHTS = {
    "rudra_hero": 1.72,
    "npc_savitri": 1.68,
    "npc_lohakara": 1.95,
    "boss_dundubhi": 2.25,
    "boss_vrikodara": 2.15,
    "susanoo_kala_bhairava": 2.15,
    "enemy_bloodmaw_brute": 2.05,
    "enemy_bellhorn_warden": 1.95,
    "enemy_bloodforge_warden": 1.95,
    "enemy_emberforged_titan": 2.00,
    "enemy_horned_warbringer": 1.92,
    "enemy_infernal_gold_warlord": 1.88,
    "enemy_ashen_warlord": 1.88,
    "enemy_bleeding_guardian": 1.88,
    "enemy_ironmaw_gladiator": 1.82,
    "enemy_asura_vanguard": 1.78,
    "enemy_ghoul": 1.74,
    "enemy_ashen_oracle": 1.74,
    "enemy_surpanakha_archer": 1.74,
}


def _reset_armature_rest_pose(arm):
    if arm.animation_data:
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()


def _scale_action_locs(action, loc_scale: float):
    if abs(loc_scale - 1.0) < 1e-4:
        return
    def _proc(fcs):
        for fc in fcs:
            if not fc.data_path.endswith(".location"):
                continue
            is_hips = "Hips" in fc.data_path
            for kp in fc.keyframe_points:
                if is_hips and fc.array_index in (0, 2):
                    kp.co[1] = 0.0
                    kp.handle_left[1] = 0.0
                    kp.handle_right[1] = 0.0
                else:
                    kp.co[1] *= loc_scale
                    kp.handle_left[1] *= loc_scale
                    kp.handle_right[1] *= loc_scale
    if hasattr(action, "layers"):
        for lay in action.layers:
            for st in lay.strips:
                if hasattr(st, "channelbags"):
                    for cb in st.channelbags:
                        _proc(cb.fcurves)
    if hasattr(action, "fcurves"):
        _proc(action.fcurves)


def _push_nla(arm, action, clip_name: str, loc_scale: float = 1.0):
    if not arm.animation_data:
        arm.animation_data_create()
    act_copy = action.copy()
    act_copy.name = clip_name
    act_copy.use_fake_user = True
    _scale_action_locs(act_copy, loc_scale)
    tr = arm.animation_data.nla_tracks.new()
    tr.name = clip_name
    st = tr.strips.new(clip_name, int(act_copy.frame_range[0]), act_copy)
    if hasattr(act_copy, "slots") and len(act_copy.slots) > 0:
        try:
            st.action_slot = act_copy.slots[0]
        except Exception:
            pass
    return act_copy


def _ensure_nla_strips_for_actions(arm, pre_actions):
    if arm is None or not pre_actions:
        return 0
    if not arm.animation_data:
        arm.animation_data_create()
    existing_names = set()
    for tr in arm.animation_data.nla_tracks:
        for st in tr.strips:
            if st.action:
                existing_names.add(st.action.name)
    for act in pre_actions:
        if act.name in existing_names:
            continue
        act.use_fake_user = True
        tr = arm.animation_data.nla_tracks.new()
        tr.name = act.name
        st = tr.strips.new(act.name, int(act.frame_range[0]), act)
        if hasattr(act, "slots") and len(act.slots) > 0:
            try:
                st.action_slot = act.slots[0]
            except Exception:
                pass
        existing_names.add(act.name)
    return len(existing_names)


def rebuild_rudra_from_clean_source() -> bool:
    """Builds `rudra_hero.glb` from `public/kaalyuga/rudra/rigged.fbx` + `/kaalyuga/anims/rudra/*.fbx`."""
    rig_fbx = os.path.join(ROOT, "public", "kaalyuga", "rudra", "rigged.fbx")
    tex_png = os.path.join(
        ROOT, "public", "models", "Meshy_AI_Ashen_Warborn_20261025_texture_fbx",
        "Meshy_AI_Ashen_Warborn_20261025_texture.png"
    )
    anim_dir = os.path.join(ROOT, "public", "kaalyuga", "anims", "rudra")
    if not (os.path.exists(rig_fbx) and os.path.exists(tex_png) and os.path.isdir(anim_dir)):
        return False

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=rig_fbx, automatic_bone_orientation=True)
    arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not arms or not meshes:
        return False
    arm = arms[0]
    mesh = meshes[0]

    # Clear embedded bind pose action & bake 0.01 Mixamo rig cleanly to upright 1.0 scale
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

    # Decimate safely to 22k tris
    tri_count = sum(max(1, len(p.vertices) - 2) for p in mesh.data.polygons)
    if tri_count > 22000:
        bpy.context.view_layer.objects.active = mesh
        mod = mesh.modifiers.new(name="GodotDecimate", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = max(0.05, 22000.0 / float(tri_count))
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)

    # Clean anime material + original texture
    mat = bpy.data.materials.new(name="Rudra_AnimeBase")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.90
    img = bpy.data.images.load(tex_png)
    tex_node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex_node.image = img
    mat.node_tree.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    mesh.data.materials.clear()
    mesh.data.materials.append(mat)

    arm_scale = arm.scale.y
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    loc_factor = arm_scale if arm_scale < 0.05 else 1.0
    kept = set()
    for clip in ("idle", "run", "dodge", "attack1", "attack2", "attack3", "heavy", "cast", "block", "hurt"):
        cpath = os.path.join(anim_dir, f"{clip}.fbx")
        if not os.path.exists(cpath):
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
            act_c = _push_nla(arm, chosen, clip, loc_factor)
            kept.add(act_c.name)

    if arm.animation_data:
        arm.animation_data.action = None
    for a in list(bpy.data.actions):
        if a.name not in kept:
            bpy.data.actions.remove(a)

    out = os.path.join(MODELS_DIR, "rudra_hero.glb")
    bpy.ops.export_scene.gltf(
        filepath=out,
        export_format="GLB",
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
    )
    print(f"[REBUILT RUDRA] {out} with {len(kept)} native combat clips")
    return True


def _replace_lohakara_idle(arm):
    idle_fbx = os.path.join(ROOT, "new 3D assets and animations", "Animations", "Pro Melee Axe Pack (6)", "standing idle.fbx")
    if not arm or not os.path.exists(idle_fbx):
        return
    before_objs = set(bpy.data.objects)
    before_acts = set(bpy.data.actions)
    bpy.ops.import_scene.fbx(filepath=idle_fbx, automatic_bone_orientation=True)
    new_objs = [o for o in bpy.data.objects if o not in before_objs]
    new_acts = [a for a in bpy.data.actions if a not in before_acts]
    chosen = max(new_acts, key=lambda a: a.frame_range[1], default=None)
    for o in new_objs:
        bpy.data.objects.remove(o, do_unlink=True)
    if chosen and arm.animation_data:
        for tr in list(arm.animation_data.nla_tracks):
            if tr.name == "idle":
                arm.animation_data.nla_tracks.remove(tr)
        old = bpy.data.actions.get("idle")
        if old:
            bpy.data.actions.remove(old)
        _push_nla(arm, chosen, "idle", 0.01)


def normalize_idle_proportions(arm, mesh_obj, target_h: float) -> tuple:
    """Measures true animated idle height & foot Z_min and scales Armature cleanly so height & floor match."""
    if arm is None or target_h <= 0.0:
        return (1.0, 0.0)
    idle_act = None
    if arm.animation_data and arm.animation_data.nla_tracks:
        for tr in arm.animation_data.nla_tracks:
            if tr.name == "idle" and tr.strips and tr.strips[0].action:
                idle_act = tr.strips[0].action
                break
        if idle_act is None:
            tr0 = arm.animation_data.nla_tracks[0]
            if tr0.strips and tr0.strips[0].action:
                idle_act = tr0.strips[0].action

    if idle_act:
        arm.animation_data.action = idle_act
        bpy.context.scene.frame_set(int(idle_act.frame_range[0]) + 1)
    bpy.context.view_layer.update()

    deps = bpy.context.evaluated_depsgraph_get()
    em = mesh_obj.evaluated_get(deps)
    pts = [em.matrix_world @ v.co for v in em.data.vertices]
    if not pts:
        return (1.0, 0.0)
    zs = [p.z for p in pts]
    cur_h = max(0.05, max(zs) - min(zs))
    s = target_h / cur_h
    arm.scale = (arm.scale.x * s, arm.scale.y * s, arm.scale.z * s)
    bpy.context.view_layer.update()

    # Re-evaluate floor Z after scaling and ground feet cleanly at Z = 0.0
    deps2 = bpy.context.evaluated_depsgraph_get()
    em2 = mesh_obj.evaluated_get(deps2)
    zs2 = [(em2.matrix_world @ v.co).z for v in em2.data.vertices]
    z_shift = -min(zs2)
    arm.location.z += z_shift
    bpy.context.view_layer.update()

    _reset_armature_rest_pose(arm)
    return (round(cur_h, 3), round(target_h, 3))


def polish_glb(glb_path: str) -> None:
    name = os.path.splitext(os.path.basename(glb_path))[0]
    is_weapon = any(k in name for k in WEAPON_KEYS)
    is_character = not is_weapon
    is_enemy = name.startswith("enemy_") or name.startswith("boss_")

    if name == "rudra_hero":
        rebuild_rudra_from_clean_source()

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)

    not_exp_col = bpy.data.collections.get("glTF_not_exported")
    if not_exp_col:
        for o in list(not_exp_col.objects):
            bpy.data.objects.remove(o, do_unlink=True)

    arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.name != "Icosphere"]
    if not meshes:
        print(f"[SKIP] {name}.glb: no meshes")
        return

    arm = arms[0] if arms else None
    if name == "npc_lohakara" and arm:
        _replace_lohakara_idle(arm)

    pre_actions = list(bpy.data.actions)
    if arm:
        _reset_armature_rest_pose(arm)
        nla_count = _ensure_nla_strips_for_actions(arm, pre_actions)
        _reset_armature_rest_pose(arm)
    else:
        nla_count = 0

    tex_count = 0
    sock_info = ""
    for mesh_obj in meshes:
        tex_count += polish_material_textures_to_anime_flats(
            mesh_obj, is_character=is_character, is_enemy=is_enemy
        )
        if is_weapon:
            apply_anime_smooth_transferred_normals(mesh_obj, smooth_iterations=5, smooth_factor=0.45, mix_factor=0.55)
        else:
            apply_anime_smooth_transferred_normals(mesh_obj, smooth_iterations=12, smooth_factor=0.65, mix_factor=0.82)
        bake_vertex_outline_weights(mesh_obj, is_weapon=is_weapon)

        for mat in mesh_obj.data.materials:
            if mat and mat.use_nodes:
                bsdf = mat.node_tree.nodes.get("Principled BSDF")
                if bsdf:
                    bsdf.inputs["Metallic"].default_value = 0.0
                    bsdf.inputs["Roughness"].default_value = 0.90

    scale_info = ""
    if arm and name in TARGET_IDLE_HEIGHTS and meshes:
        h_old, h_new = normalize_idle_proportions(arm, meshes[0], TARGET_IDLE_HEIGHTS[name])
        scale_info = f" | height {h_old}->{h_new}m"

    if is_weapon and meshes:
        root_co, tip_co = ensure_weapon_blade_sockets(meshes[0], name)
        sock_info = f" | sockets root={tuple(round(v, 3) for v in root_co)} tip={tuple(round(v, 3) for v in tip_co)}"

    export_kwargs = dict(
        filepath=glb_path,
        export_format="GLB",
        export_normals=True,
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=False,
        export_animations=bool(arm),
        export_nla_strips=bool(arm),
        export_skins=bool(arm),
    )
    try:
        bpy.ops.export_scene.gltf(**export_kwargs)
    except TypeError:
        export_kwargs.pop("export_vertex_color", None)
        bpy.ops.export_scene.gltf(**export_kwargs)

    print(f"[REMASTERED] {name}.glb: meshes={len(meshes)} tex={tex_count} clips={nla_count}{scale_info}{sock_info}")


def main():
    filters = []
    if "--" in sys.argv:
        filters = sys.argv[sys.argv.index("--") + 1:]

    glbs = sorted(glob.glob(os.path.join(MODELS_DIR, "*.glb")))
    for g in glbs:
        base = os.path.splitext(os.path.basename(g))[0]
        if filters and not any(f in base for f in filters):
            continue
        polish_glb(g)


if __name__ == "__main__":
    main()
