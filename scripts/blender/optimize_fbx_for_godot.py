"""
Phase 1 Blender (5.3+) -> Godot 4.7 Clean Rig & Animation Exporter
- Uses native 1.0-scale Meshy Biped packs for Rudra, Asura Vanguard & Vrikodara
- Bakes 0.01-scale Mixamo rigs + animation packs (Dundubhi & Bellhorn) into true 1.0-scale upright GLBs!
"""

import os
import sys
import bpy

sys.path.insert(0, os.path.dirname(__file__))
from anime_mesh_polish import (
    polish_material_textures_to_anime_flats,
    apply_anime_smooth_transferred_normals,
    bake_vertex_outline_weights,
)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
OUT_DIR = os.path.join(ROOT, "godot_kaliyuga", "assets", "models")
os.makedirs(OUT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def decimate_to_budget(mesh_obj, target_tris: int):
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


def assign_clean_anime_material(mesh_obj, albedo_path: str):
    existing_tex = None
    for m in mesh_obj.data.materials:
        if m and m.use_nodes:
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image is not None:
                    existing_tex = n.image
                    break
        if existing_tex:
            break

    mat = bpy.data.materials.new(name=f"{mesh_obj.name}_AnimeBase")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.92
    img = bpy.data.images.load(albedo_path) if os.path.exists(albedo_path) else existing_tex
    if img is not None:
        tex_node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex_node.image = img
        mat.node_tree.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    mesh_obj.data.materials.clear()
    mesh_obj.data.materials.append(mat)


def scale_action_locations(action, loc_scale: float):
    # Scales bone location fcurves (Mixamo cm -> m conversion) in Blender 5.3 channelbags or legacy fcurves
    if abs(loc_scale - 1.0) < 1e-4:
        return
    if hasattr(action, "layers"):
        for lay in action.layers:
            for st in lay.strips:
                if hasattr(st, "channelbags"):
                    for cb in st.channelbags:
                        for fc in cb.fcurves:
                            if fc.data_path.endswith(".location"):
                                for kp in fc.keyframe_points:
                                    kp.co[1] *= loc_scale
                                    kp.handle_left[1] *= loc_scale
                                    kp.handle_right[1] *= loc_scale
    if hasattr(action, "fcurves"):
        for fc in action.fcurves:
            if fc.data_path.endswith(".location"):
                for kp in fc.keyframe_points:
                    kp.co[1] *= loc_scale
                    kp.handle_left[1] *= loc_scale
                    kp.handle_right[1] *= loc_scale


def push_action_nla(armature_obj, action, clip_name: str, loc_scale: float = 1.0):
    if not armature_obj.animation_data:
        armature_obj.animation_data_create()
    act_copy = action.copy()
    act_copy.name = clip_name
    act_copy.use_fake_user = True
    scale_action_locations(act_copy, loc_scale)
    track = armature_obj.animation_data.nla_tracks.new()
    track.name = clip_name
    strip = track.strips.new(clip_name, int(act_copy.frame_range[0]), act_copy)
    if hasattr(act_copy, "slots") and len(act_copy.slots) > 0:
        try:
            strip.action_slot = act_copy.slots[0]
        except Exception:
            pass


def export_rudra():
    reset_scene()
    fbx_path = os.path.join(ROOT, "public/models/Meshy_AI_Ashen_Warborn_biped/Meshy_AI_Ashen_Warborn_biped_Meshy_Merged_Animations.fbx")
    albedo = os.path.join(ROOT, "public/models/Meshy_AI_Ashen_Warborn_20261025_texture_fbx/Meshy_AI_Ashen_Warborn_20261025_texture.png")
    bpy.ops.import_scene.fbx(filepath=fbx_path, automatic_bone_orientation=True)

    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    mesh = [o for o in bpy.data.objects if o.type == "MESH"][0]
    b, a = decimate_to_budget(mesh, 22000)
    assign_clean_anime_material(mesh, albedo)

    action_map = {
        "idle": "target_character|Casual_Walk",
        "run": "target_character|Running",
        "attack1": "target_character|Attack",
        "attack2": "target_character|Skill_01",
        "attack3": "target_character|Triple_Combo_Attack",
        "heavy": "target_character|Skill_03",
        "dodge": "target_character|RunFast",
        "block": "target_character|Arise",
        "hurt": "target_character|Arise",
        "cast": "target_character|Skill_03",
    }
    if arm.animation_data:
        arm.animation_data.action = None
        for tr in list(arm.animation_data.nla_tracks):
            arm.animation_data.nla_tracks.remove(tr)

    packed = 0
    for clip_name, src_name in action_map.items():
        src_act = bpy.data.actions.get(src_name)
        if src_act:
            push_action_nla(arm, src_act, clip_name, 1.0)
            packed += 1

    polish_material_textures_to_anime_flats(mesh, is_character=True)
    apply_anime_smooth_transferred_normals(mesh, smooth_iterations=12, smooth_factor=0.65, mix_factor=0.82)
    bake_vertex_outline_weights(mesh, is_weapon=False)

    out = os.path.join(OUT_DIR, "rudra_hero.glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_normals=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=True, export_nla_strips=True, export_skins=True)
    print(f"[OK] rudra_hero: {b} -> {a} tris | {packed} NLA clips")


def export_biped_with_merged_clips(name: str, fbx_rel: str, albedo_rel: str, target_tris: int):
    reset_scene()
    fbx_path = os.path.join(ROOT, fbx_rel)
    albedo = os.path.join(ROOT, albedo_rel)
    bpy.ops.import_scene.fbx(filepath=fbx_path, automatic_bone_orientation=True)
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    mesh = [o for o in bpy.data.objects if o.type == "MESH"][0]
    b, a = decimate_to_budget(mesh, target_tris)
    assign_clean_anime_material(mesh, albedo)

    if arm.animation_data:
        arm.animation_data.action = None
        for tr in list(arm.animation_data.nla_tracks):
            arm.animation_data.nla_tracks.remove(tr)

    merged_fbx = os.path.join(ROOT, "public/models/Meshy_AI_Ashen_Warborn_biped/Meshy_AI_Ashen_Warborn_biped_Meshy_Merged_Animations.fbx")
    before_objs = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=merged_fbx, automatic_bone_orientation=True)
    for o in [obj for obj in bpy.data.objects if obj not in before_objs]:
        bpy.data.objects.remove(o, do_unlink=True)

    clip_sources = {
        "idle": "target_character|Casual_Walk",
        "run": "target_character|Running",
        "attack": "target_character|Attack",
        "swipe": "target_character|Attack",
        "heavy": "target_character|Skill_03",
        "slam": "target_character|Skill_03",
        "roar": "target_character|Arise",
        "hurt": "target_character|Skill_01",
        "stagger": "target_character|Skill_01",
        "death": "target_character|Arise",
    }
    packed = 0
    for clip_name, src_name in clip_sources.items():
        src_act = bpy.data.actions.get(src_name)
        if src_act:
            push_action_nla(arm, src_act, clip_name, 1.0)
            packed += 1

    polish_material_textures_to_anime_flats(mesh, is_character=True)
    apply_anime_smooth_transferred_normals(mesh, smooth_iterations=12, smooth_factor=0.65, mix_factor=0.82)
    bake_vertex_outline_weights(mesh, is_weapon=False)

    out = os.path.join(OUT_DIR, f"{name}.glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_normals=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=True, export_nla_strips=True, export_skins=True)
    print(f"[OK] {name}: {b} -> {a} tris | {packed} NLA clips")


def export_mixamo_001_rig_normalized(name: str, rigged_rel: str, albedo_rel: str, target_tris: int, clip_dict: dict):
    """Imports a 0.01-scale Mixamo rig, normalizes Armature + Mesh to 1.0 upright scale, and packs cm-scaled Mixamo clips."""
    reset_scene()
    fbx_path = os.path.join(ROOT, rigged_rel)
    albedo = os.path.join(ROOT, albedo_rel)
    bpy.ops.import_scene.fbx(filepath=fbx_path, automatic_bone_orientation=True)

    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    mesh = [o for o in bpy.data.objects if o.type == "MESH"][0]
    b, a = decimate_to_budget(mesh, target_tris)
    assign_clean_anime_material(mesh, albedo)

    # Clear embedded T-pose action before applying transform
    if arm.animation_data:
        arm.animation_data.action = None
        for tr in list(arm.animation_data.nla_tracks):
            arm.animation_data.nla_tracks.remove(tr)

    # Bake 0.01 scale & 90-deg X rotation cleanly onto Armature and Mesh (now 1.0 upright!)
    arm_scale = arm.scale.y
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    loc_factor = arm_scale if arm_scale < 0.05 else 1.0
    packed = 0
    for clip_name, rel_clip in clip_dict.items():
        cpath = os.path.join(ROOT, rel_clip)
        if not os.path.exists(cpath):
            print(f"  [CLIP SKIP] Missing {cpath}")
            continue
        before_objs = set(bpy.data.objects)
        before_acts = set(bpy.data.actions)
        bpy.ops.import_scene.fbx(filepath=cpath, automatic_bone_orientation=True)
        new_objs = [o for o in bpy.data.objects if o not in before_objs]
        new_acts = [act for act in bpy.data.actions if act not in before_acts]
        chosen = None
        for act in new_acts:
            if chosen is None or act.frame_range[1] > chosen.frame_range[1]:
                chosen = act
        for o in new_objs:
            bpy.data.objects.remove(o, do_unlink=True)
        if chosen:
            push_action_nla(arm, chosen, clip_name, loc_factor)
            packed += 1

    polish_material_textures_to_anime_flats(mesh, is_character=True)
    apply_anime_smooth_transferred_normals(mesh, smooth_iterations=12, smooth_factor=0.65, mix_factor=0.82)
    bake_vertex_outline_weights(mesh, is_weapon=False)

    out = os.path.join(OUT_DIR, f"{name}.glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_normals=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=True, export_nla_strips=True, export_skins=True)
    print(f"[OK] {name} (normalized Mixamo rig): {b} -> {a} tris | {packed} NLA clips")


if __name__ == "__main__":
    export_mixamo_001_rig_normalized(
        "enemy_bellhorn_warden",
        "public/kaalyuga/bellhorn/rigged.fbx",
        "public/kaalyuga/bellhorn/diffuse.png",
        18000,
        {
            "idle": "public/kaalyuga/anims/bellhorn/idle.fbx",
            "run": "public/kaalyuga/anims/bellhorn/run.fbx",
            "punch": "public/kaalyuga/anims/bellhorn/punch.fbx",
            "swipe": "public/kaalyuga/anims/bellhorn/swipe.fbx",
            "slam": "public/kaalyuga/anims/bellhorn/slam.fbx",
            "roar": "public/kaalyuga/anims/bellhorn/roar.fbx",
            "stagger": "public/kaalyuga/anims/bellhorn/stagger.fbx",
            "death": "public/kaalyuga/anims/bellhorn/death.fbx",
        },
    )
    export_mixamo_001_rig_normalized(
        "boss_dundubhi",
        "public/models/Meshy_AI_Runebound_Minotaur_Warlord_20261025_texture_fbx/Meshy_AI_Runebound_Minotaur_Warlord_Animations.fbx",
        "public/models/Meshy_AI_Runebound_Minotaur_Warlord_20261025_texture_fbx/Meshy_AI_Runebound_Minotaur_Warlord_20261025_texture.png",
        28000,
        {
            "idle": "public/kaalyuga/anims/dundubhi/idle.fbx",
            "run": "public/kaalyuga/anims/dundubhi/run.fbx",
            "swipe": "public/kaalyuga/anims/dundubhi/swipe.fbx",
            "slam": "public/kaalyuga/anims/dundubhi/slam.fbx",
            "roar": "public/kaalyuga/anims/dundubhi/roar.fbx",
            "stagger": "public/kaalyuga/anims/bellhorn/stagger.fbx",
            "death": "public/kaalyuga/anims/bellhorn/death.fbx",
        },
    )
