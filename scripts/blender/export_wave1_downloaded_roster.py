"""
Blender 5.3+ Exporter for ALL remaining downloaded 3D characters & weapons in `new 3D assets and animations/3D Models/`
- Maps each un-exported / un-rigged downloaded model onto its closest Mixamo A-pose/T-pose rig donor & animation packs
- Reuses normalized bind_and_export_character & export_static_weapon logic cleanly
"""

import os
import sys
import bpy
import mathutils

sys.path.insert(0, os.path.dirname(__file__))
from export_all_godot_roster import (
    ROOT,
    MODEL_BASE,
    ANIM_BASE,
    OUT_DIR,
    reset_scene,
    decimate_mesh,
    assign_anime_material,
    bind_and_export_character,
    export_static_weapon,
)


def main():
    p_axe = os.path.join(ANIM_BASE, "Pro Melee Axe Pack")
    p_axe6 = os.path.join(ANIM_BASE, "Pro Melee Axe Pack (6)")
    p_mag1 = os.path.join(ANIM_BASE, "Pro Magic Pack (1)")
    p_mag = os.path.join(ANIM_BASE, "Pro Magic Pack")
    p_gs = os.path.join(ANIM_BASE, "Great Sword Pack")
    p_sws = os.path.join(ANIM_BASE, "Pro Sword and Shield Pack")
    p_adv = os.path.join(ANIM_BASE, "Action Adventure Pack")

    rig_gold = os.path.join(p_axe6, "Meshy_AI_Infernal_Gold_Warlord_20261115_generate.fbx")
    rig_warborn = os.path.join(p_axe, "Meshy_AI_Ashen_Warborn_20261025_generate.fbx")
    rig_ghoul = os.path.join(p_gs, "Meshy_AI_Bleeding_Crown_Ghoul_20261111_generate.fbx")
    rig_bloodforge = os.path.join(p_sws, "Meshy_AI_Horned_Warlord_of_the_Bloodforge_20261031_generate.fbx")

    # 1. Savitri NPC (Lotus_Empress A-pose -> GoldWarlord A-pose + Magic/Adventure clips)
    m_lotus = os.path.join(MODEL_BASE, "Lotus_Empress", "Meshy_AI_Lotus_Empress_20261114_texture_fbx")
    bind_and_export_character(
        "npc_savitri",
        rig_gold,
        os.path.join(m_lotus, "Meshy_AI_Lotus_Empress_20261114_texture.fbx"),
        os.path.join(m_lotus, "Meshy_AI_Lotus_Empress_20261114_texture.png"),
        16000,
        {
            "idle": os.path.join(p_mag1, "standing idle.fbx"),
            "walk": os.path.join(p_mag1, "Standing Walk Forward.fbx"),
            "cast": os.path.join(p_mag1, "Standing 2H Cast Spell 01.fbx"),
            "roar": os.path.join(p_adv, "standing taunt battlecry.fbx") if os.path.exists(os.path.join(p_adv, "standing taunt battlecry.fbx")) else os.path.join(p_mag1, "Standing React Small From Front.fbx"),
        },
    )

    # 2. Infernal_Gold_Warlord (exact own rig -> Pro Melee Axe Pack (6))
    m_gold = os.path.join(MODEL_BASE, "Infernal_Gold_Warlord")
    bind_and_export_character(
        "enemy_infernal_gold_warlord",
        rig_gold,
        os.path.join(m_gold, "Meshy_AI_Infernal_Gold_Warlord_20261115_texture.fbx"),
        os.path.join(m_gold, "Meshy_AI_Infernal_Gold_Warlord_20261115_texture.png"),
        19000,
        {
            "idle": os.path.join(p_axe6, "standing idle.fbx"),
            "run": os.path.join(p_axe6, "standing run forward.fbx"),
            "attack": os.path.join(p_axe6, "standing melee combo attack ver. 1.fbx"),
            "heavy": os.path.join(p_axe6, "standing melee attack downward.fbx"),
            "roar": os.path.join(p_axe6, "standing taunt battlecry.fbx"),
            "hurt": os.path.join(p_axe6, "standing react large gut.fbx"),
            "death": os.path.join(p_mag1, "Standing React Death Forward.fbx"),
        },
    )

    # 3. Emberforged_Titan (AshenWarborn rig -> Pro Melee Axe Pack)
    m_titan = os.path.join(MODEL_BASE, "Emberforged_Titan", "Meshy_AI_Emberforged_Titan_20261114_texture_fbx")
    bind_and_export_character(
        "enemy_emberforged_titan",
        rig_warborn,
        os.path.join(m_titan, "Meshy_AI_Emberforged_Titan_20261114_texture.fbx"),
        os.path.join(m_titan, "Meshy_AI_Emberforged_Titan_20261114_texture.png"),
        19000,
        {
            "idle": os.path.join(p_axe, "standing idle.fbx"),
            "run": os.path.join(p_axe, "standing run forward.fbx"),
            "attack": os.path.join(p_axe, "standing melee attack horizontal.fbx"),
            "heavy": os.path.join(p_axe, "standing melee attack downward.fbx"),
            "roar": os.path.join(p_axe, "standing taunt battlecry.fbx"),
            "hurt": os.path.join(p_axe, "standing react large gut.fbx"),
            "death": os.path.join(ROOT, "public", "animations", "lite_magic", "Standing React Death Backward.fbx"),
        },
    )

    # 4. The_Ashen_Warlord (AshenWarborn rig -> Pro Melee Axe Pack)
    m_ashen = os.path.join(MODEL_BASE, "The_Ashen_Warlord", "Meshy_AI_The_Ashen_Warlord_20261114_texture_fbx")
    bind_and_export_character(
        "enemy_ashen_warlord",
        rig_warborn,
        os.path.join(m_ashen, "Meshy_AI_The_Ashen_Warlord_20261114_texture.fbx"),
        os.path.join(m_ashen, "Meshy_AI_The_Ashen_Warlord_20261114_texture.png"),
        19000,
        {
            "idle": os.path.join(p_axe, "standing idle.fbx"),
            "run": os.path.join(p_axe, "standing run forward.fbx"),
            "attack": os.path.join(p_axe, "standing melee combo attack ver. 1.fbx"),
            "heavy": os.path.join(p_axe, "standing melee attack 360 high.fbx"),
            "roar": os.path.join(p_axe, "standing taunt chest thump.fbx"),
            "hurt": os.path.join(p_axe, "standing react large gut.fbx"),
            "death": os.path.join(ROOT, "public", "animations", "lite_magic", "Standing React Death Backward.fbx"),
        },
    )

    # 5. Kaliyuga_the_Bleeding_Guardian (Bloodforge T-pose -> Pro Sword & Shield / Magic clips)
    m_guard = os.path.join(MODEL_BASE, "Kaliyuga_the_Bleeding_Guardian", "Meshy_AI_Kaliyuga_the_Bleeding_Guardian_20261111_texture_fbx")
    bind_and_export_character(
        "enemy_bleeding_guardian",
        rig_bloodforge,
        os.path.join(m_guard, "Meshy_AI_Kaliyuga_the_Bleeding_Guardian_20261111_texture.fbx"),
        os.path.join(m_guard, "Meshy_AI_Kaliyuga_the_Bleeding_Guardian_20261111_texture.png"),
        19000,
        {
            "idle": os.path.join(p_sws, "sword and shield idle.fbx"),
            "run": os.path.join(p_sws, "sword and shield run.fbx"),
            "attack": os.path.join(p_sws, "sword and shield slash.fbx"),
            "heavy": os.path.join(p_sws, "sword and shield attack.fbx"),
            "hurt": os.path.join(p_sws, "sword and shield impact.fbx"),
            "death": os.path.join(p_sws, "sword and shield death.fbx"),
        },
    )

    # 6. Ironmaw_Gladiator (Ghoul T-pose -> Great Sword Pack clips)
    m_gladiator = os.path.join(MODEL_BASE, "Ironmaw_Gladiator", "Meshy_AI_Ironmaw_Gladiator_20261111_texture_fbx")
    bind_and_export_character(
        "enemy_ironmaw_gladiator",
        rig_ghoul,
        os.path.join(m_gladiator, "Meshy_AI_Ironmaw_Gladiator_20261111_texture.fbx"),
        os.path.join(m_gladiator, "Meshy_AI_Ironmaw_Gladiator_20261111_texture.png"),
        18000,
        {
            "idle": os.path.join(p_gs, "great sword idle.fbx"),
            "run": os.path.join(p_gs, "great sword run.fbx"),
            "attack": os.path.join(p_gs, "great sword slash.fbx"),
            "heavy": os.path.join(p_gs, "great sword high spin attack.fbx"),
            "hurt": os.path.join(p_gs, "great sword impact.fbx"),
            "death": os.path.join(p_gs, "two handed sword death.fbx"),
        },
    )

    # 7. Horned_Warbringer (Ghoul T-pose -> Great Sword Pack clips)
    m_warbringer = os.path.join(MODEL_BASE, "Horned_Warbringer", "Meshy_AI_Horned_Warbringer_20261111_texture_fbx")
    bind_and_export_character(
        "enemy_horned_warbringer",
        rig_ghoul,
        os.path.join(m_warbringer, "Meshy_AI_Horned_Warbringer_20261111_texture.fbx"),
        os.path.join(m_warbringer, "Meshy_AI_Horned_Warbringer_20261111_texture.png"),
        19000,
        {
            "idle": os.path.join(p_gs, "great sword idle.fbx"),
            "run": os.path.join(p_gs, "great sword run.fbx"),
            "attack": os.path.join(p_gs, "great sword slash.fbx"),
            "heavy": os.path.join(p_gs, "great sword high spin attack.fbx"),
            "hurt": os.path.join(p_gs, "great sword impact.fbx"),
            "death": os.path.join(p_gs, "two handed sword death.fbx"),
        },
    )

    # 8. Standalone packed-texture Weapons (Minotaur War Axe for Dundubhi & Bloodforged Trident Axe)
    for w_name, w_fbx in [
        ("minotaur_axe_weapon", os.path.join(MODEL_BASE, "Weapons", "Minotaur_War_Axe_20261111", "Meshy_AI_Minotaur_War_Axe_20261111_texture.fbx")),
        ("trident_axe_weapon", os.path.join(MODEL_BASE, "Weapons", "Bloodforged_Trident_Axe_20261025", "Meshy_AI_Bloodforged_Trident_Axe_20261025_texture.fbx")),
    ]:
        reset_scene()
        bpy.ops.import_scene.fbx(filepath=w_fbx, automatic_bone_orientation=True)
        meshes = [o for o in bpy.data.objects if o.type == "MESH"]
        if not meshes:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for m in meshes:
            m.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        if len(meshes) > 1:
            bpy.ops.object.join()
        mesh = bpy.context.view_layer.objects.active
        b, a = decimate_mesh(mesh, 7000)
        # Preserve packed Image_0 albedo if present
        img = next((im for im in bpy.data.images if im.size[0] >= 512 and "normal" not in im.name.lower() and "rough" not in im.name.lower() and "metal" not in im.name.lower()), None)
        mat = bpy.data.materials.new(name=f"{w_name}_Mat")
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if img is not None and bsdf is not None:
            tn = mat.node_tree.nodes.new("ShaderNodeTexImage")
            tn.image = img
            mat.node_tree.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
        mesh.data.materials.clear()
        mesh.data.materials.append(mat)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        xs = [v.co.x for v in mesh.data.vertices]
        ys = [v.co.y for v in mesh.data.vertices]
        zs = [v.co.z for v in mesh.data.vertices]
        span = max(max(xs)-min(xs), max(ys)-min(ys), max(zs)-min(zs), 0.001)
        s = 1.45 / span
        mesh.scale = (s, s, s)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        out_glb = os.path.join(OUT_DIR, f"{w_name}.glb")
        bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB", export_animations=False)
        print(f"[OK WEAPON] {w_name}.glb: {b} -> {a} tris (img={img.name if img else None})")


if __name__ == "__main__":
    main()
