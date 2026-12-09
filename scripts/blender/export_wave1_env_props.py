"""
Blender 5.3+ Stylized Act 1 Environment Prop Kit -> `godot_kaliyuga/assets/env3d/*.glb`
Creates handcrafted stylized Indian-mythic Hades props:
- savitri_ferry_boat.glb
- ghat_wooden_pier.glb
- banyan_sacred_tree.glb
- kurukshetra_chariot_wreck.glb
- funeral_pyre_cairn.glb
- dundubhi_wardrum_dais.glb
- forge_anvil_station.glb
- boon_lotus_pedestal.glb
- sanctum_portal_gate.glb
"""

import os
import math
import bpy
import bmesh

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
ENV_DIR = os.path.join(ROOT, "godot_kaliyuga", "assets", "env3d")
os.makedirs(ENV_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba, roughness=0.72, metallic=0.1, emission_rgba=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission_rgba and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission_rgba
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_tex_mat(name: str, img_path: str, roughness=0.75, alpha_blend=False):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if os.path.exists(img_path) and bsdf:
        img = bpy.data.images.load(img_path)
        tn = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tn.image = img
        mat.node_tree.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha_blend:
            mat.node_tree.links.new(tn.outputs["Alpha"], bsdf.inputs["Alpha"])
    if bsdf:
        bsdf.inputs["Roughness"].default_value = roughness
    return mat


def export_all_glb(filename: str):
    out_path = os.path.join(ENV_DIR, filename)
    bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_animations=False)
    print(f"[OK ENV3D] {filename}")


def build_savitri_ferry_boat():
    reset_scene()
    wood = make_mat("TeakDark", (0.14, 0.085, 0.055, 1.0), roughness=0.82)
    wood_trim = make_mat("TeakWarm", (0.24, 0.13, 0.075, 1.0), roughness=0.76)
    brass = make_mat("LotusBrass", (0.76, 0.54, 0.20, 1.0), roughness=0.35, metallic=0.85)
    lantern_glow = make_mat("LanternGlow", (1.0, 0.72, 0.25, 1.0), roughness=0.2, emission_rgba=(1.0, 0.68, 0.22, 1.0), emission_strength=2.8)

    # Curved boat hull using subdivided grid extruded up into ribbed shell
    bm = bmesh.new()
    segs_x = 12
    for i in range(segs_x + 1):
        t = (i / segs_x) * 2.0 - 1.0  # -1 stern .. +1 bow
        x = t * 2.65
        width = max(0.14, (1.0 - t * t) * 0.88)
        sheer_z = 0.28 + (t * t) * 0.48
        keel_z = 0.02 + (t * t * t * t) * 0.28
        v0 = bm.verts.new((x, -width, sheer_z))
        v1 = bm.verts.new((x, -width * 0.55, keel_z))
        v2 = bm.verts.new((x, width * 0.55, keel_z))
        v3 = bm.verts.new((x, width, sheer_z))
    bm.verts.ensure_lookup_table()
    for i in range(segs_x):
        r = i * 4
        n = (i + 1) * 4
        bm.faces.new((bm.verts[r], bm.verts[r + 1], bm.verts[n + 1], bm.verts[n]))
        bm.faces.new((bm.verts[r + 1], bm.verts[r + 2], bm.verts[n + 2], bm.verts[n + 1]))
        bm.faces.new((bm.verts[r + 2], bm.verts[r + 3], bm.verts[n + 3], bm.verts[n + 2]))
    mesh = bpy.data.meshes.new("BoatHull")
    bm.to_mesh(mesh)
    bm.free()
    hull = bpy.data.objects.new("BoatHull", mesh)
    bpy.context.collection.objects.link(hull)
    sol = hull.modifiers.new("Solid", "SOLIDIFY")
    sol.thickness = 0.08
    hull.data.materials.append(wood)

    # Thwart benches
    for bx in (-1.05, 0.0, 1.05):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bx, 0.0, 0.30))
        b = bpy.context.active_object
        b.scale = (0.32, 1.35 * (1.0 - (bx / 2.8) ** 2), 0.06)
        b.data.materials.append(wood_trim)

    # Prow upright curved post + brass lotus cap + glowing lantern
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.07, depth=1.1, location=(2.65, 0.0, 0.85))
    post = bpy.context.active_object
    post.rotation_euler = (0.0, -0.35, 0.0)
    post.data.materials.append(brass)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.14, location=(2.82, 0.0, 1.28))
    orb = bpy.context.active_object
    orb.data.materials.append(lantern_glow)

    # Resting ferry pole/oar across side
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.032, depth=3.8, location=(0.15, -0.68, 0.42))
    oar = bpy.context.active_object
    oar.rotation_euler = (0.08, 1.48, 0.14)
    oar.data.materials.append(wood_trim)

    export_all_glb("savitri_ferry_boat.glb")


def build_ghat_wooden_pier():
    reset_scene()
    stone = make_tex_mat("GhatStone", os.path.join(ENV_DIR, "temple_stone_albedo.png"), 0.86)
    timber = make_mat("PierTimber", (0.17, 0.10, 0.065, 1.0), roughness=0.84)
    brass = make_mat("PierBrass", (0.68, 0.48, 0.18, 1.0), roughness=0.4, metallic=0.8)

    # 3 descending stone ghat steps + timber dock deck
    for idx, (sz, lz) in enumerate([(4.6, 0.0), (4.2, 0.35), (3.8, 0.70)]):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -1.6 + idx * 0.65, lz * 0.5))
        s = bpy.context.active_object
        s.scale = (sz, 0.85, 0.36)
        s.data.materials.append(stone)

    # Timber planks jutting over Vaitarani water
    for pi in range(9):
        py = -2.2 - pi * 0.42
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, py, 0.14))
        p = bpy.context.active_object
        p.scale = (3.4, 0.36, 0.10)
        p.data.materials.append(timber)

    # Mooring bollards with brass caps
    for bx in (-1.45, 1.45):
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.14, depth=1.15, location=(bx, -5.2, 0.25))
        bol = bpy.context.active_object
        bol.data.materials.append(timber)
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.16, depth=0.10, location=(bx, -5.2, 0.84))
        cap = bpy.context.active_object
        cap.data.materials.append(brass)

    export_all_glb("ghat_wooden_pier.glb")


def build_banyan_sacred_tree():
    reset_scene()
    bark = make_mat("BanyanBark", (0.14, 0.10, 0.09, 1.0), roughness=0.92)
    foliage = make_tex_mat("BanyanCanopy", os.path.join(ENV_DIR, "wisteria_cluster.png"), 0.78, alpha_blend=True)

    # Central gnarled trunk + 5 arching prop roots + 4 wide boughs
    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.68, radius2=0.38, depth=3.6, location=(0, 0, 1.7))
    trunk = bpy.context.active_object
    trunk.data.materials.append(bark)

    for i in range(6):
        ang = (i / 6.0) * math.tau
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.14, depth=2.6, location=(math.cos(ang)*0.95, math.sin(ang)*0.95, 1.15))
        rt = bpy.context.active_object
        rt.rotation_euler = (-math.sin(ang)*0.45, math.cos(ang)*0.45, ang)
        rt.data.materials.append(bark)

        # Wide canopy limb + crossed foliage clusters
        bx, by, bz = math.cos(ang)*1.75, math.sin(ang)*1.75, 3.25 + (i % 2) * 0.45
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.16, depth=2.4, location=(bx*0.55, by*0.55, 2.85))
        bough = bpy.context.active_object
        bough.rotation_euler = (-math.sin(ang)*0.95, math.cos(ang)*0.95, ang)
        bough.data.materials.append(bark)

        for card_rot in (0.0, 1.05):
            bpy.ops.mesh.primitive_plane_add(size=2.5, location=(bx, by, bz))
            leaf = bpy.context.active_object
            leaf.rotation_euler = (1.35, 0.0, ang + card_rot)
            leaf.data.materials.append(foliage)

    export_all_glb("banyan_sacred_tree.glb")


def build_kurukshetra_chariot_wreck():
    reset_scene()
    wood = make_mat("CharredWood", (0.16, 0.09, 0.055, 1.0), roughness=0.85)
    bronze = make_mat("ChariotBronze", (0.58, 0.39, 0.16, 1.0), roughness=0.45, metallic=0.82)

    # Tilted 12-spoke ancient war chariot wheel
    bpy.ops.mesh.primitive_torus_add(major_radius=0.85, minor_radius=0.075, major_segments=24, minor_segments=8, location=(0, 0, 0.52), rotation=(0.45, 0.28, 0.0))
    rim = bpy.context.active_object
    rim.data.materials.append(bronze)

    for i in range(8):
        ang = (i / 8.0) * math.tau
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.032, depth=1.62, location=(0, 0, 0.52))
        sp = bpy.context.active_object
        sp.rotation_euler = (0.45, 0.28, 0.0)
        sp.rotation_euler.rotate_axis("Z", ang)
        sp.rotation_euler.rotate_axis("X", 1.5708)
        sp.data.materials.append(wood)

    # Broken axle beam & two jammed battle spears sticking upright
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.09, depth=2.1, location=(0.25, 0.15, 0.32), rotation=(1.1, 0.35, 0.4))
    axle = bpy.context.active_object
    axle.data.materials.append(wood)

    for sx, sy, ry in [(-0.4, 0.25, 0.22), (0.5, -0.3, -0.18)]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.028, depth=2.5, location=(sx, sy, 1.15), rotation=(0.15, ry, 0.0))
        s = bpy.context.active_object
        s.data.materials.append(wood)
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.08, radius2=0.005, depth=0.38, location=(sx + math.sin(ry)*1.25, sy, 2.38), rotation=(0.15, ry, 0.0))
        tip = bpy.context.active_object
        tip.data.materials.append(bronze)

    export_all_glb("kurukshetra_chariot_wreck.glb")


def build_funeral_pyre_cairn():
    reset_scene()
    char = make_mat("CharredLog", (0.10, 0.075, 0.065, 1.0), roughness=0.92)
    ember = make_mat("HotEmber", (1.0, 0.35, 0.06, 1.0), roughness=0.4, emission_rgba=(1.0, 0.32, 0.05, 1.0), emission_strength=3.4)
    stone = make_tex_mat("AshStone", os.path.join(ENV_DIR, "temple_stone_albedo.png"), 0.88)

    # Base ash stone ring
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=1.25, depth=0.28, location=(0, 0, 0.14))
    base = bpy.context.active_object
    base.data.materials.append(stone)

    # Glowing ember mound core
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.65, location=(0, 0, 0.36))
    core = bpy.context.active_object
    core.scale = (1.1, 1.1, 0.55)
    core.data.materials.append(ember)

    # Stacked criss-cross charred logs
    for layer in range(3):
        z = 0.28 + layer * 0.22
        rot_off = 0.0 if layer % 2 == 0 else 1.5708
        for side in (-0.38, 0.0, 0.38):
            bpy.ops.mesh.primitive_cylinder_add(vertices=7, radius=0.10, depth=1.65 - layer * 0.2, location=(side if layer % 2 else 0.0, 0.0 if layer % 2 else side, z), rotation=(1.5708, 0.0, rot_off + 0.12 * side))
            lg = bpy.context.active_object
            lg.data.materials.append(char)

    export_all_glb("funeral_pyre_cairn.glb")


def build_dundubhi_wardrum_dais():
    reset_scene()
    slate = make_tex_mat("DrumSlate", os.path.join(ENV_DIR, "floor_dundubhi_bronze_seal.png") if os.path.exists(os.path.join(ENV_DIR, "floor_dundubhi_bronze_seal.png")) else os.path.join(ENV_DIR, "temple_stone_albedo.png"), 0.78)
    brass = make_mat("DrumBrassRim", (0.72, 0.49, 0.18, 1.0), roughness=0.38, metallic=0.84)

    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=5.6, depth=0.22, location=(0, 0, 0.11))
    dais = bpy.context.active_object
    dais.data.materials.append(slate)

    bpy.ops.mesh.primitive_torus_add(major_radius=5.55, minor_radius=0.14, major_segments=32, minor_segments=8, location=(0, 0, 0.20))
    rim = bpy.context.active_object
    rim.data.materials.append(brass)

    for i in range(16):
        ang = (i / 16.0) * math.tau
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.18, depth=0.34, location=(math.cos(ang)*5.55, math.sin(ang)*5.55, 0.19))
        stud = bpy.context.active_object
        stud.data.materials.append(brass)

    export_all_glb("dundubhi_wardrum_dais.glb")


def build_forge_anvil_station():
    reset_scene()
    iron = make_mat("DarkForgedIron", (0.16, 0.17, 0.20, 1.0), roughness=0.45, metallic=0.88)
    timber = make_mat("AnvilStump", (0.14, 0.085, 0.055, 1.0), roughness=0.88)
    stone = make_tex_mat("ForgeStone", os.path.join(ENV_DIR, "temple_stone_albedo.png"), 0.85)
    molten = make_mat("MoltenCoal", (1.0, 0.42, 0.08, 1.0), roughness=0.3, emission_rgba=(1.0, 0.38, 0.06, 1.0), emission_strength=4.0)

    # Timber anvil base + sculpted anvil horn + block
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.46, depth=0.62, location=(-0.75, 0.0, 0.31))
    stump = bpy.context.active_object
    stump.data.materials.append(timber)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.75, 0.0, 0.78))
    body = bpy.context.active_object
    body.scale = (0.72, 0.34, 0.34)
    body.data.materials.append(iron)

    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.16, radius2=0.03, depth=0.52, location=(-0.22, 0.0, 0.84), rotation=(0.0, 1.5708, 0.0))
    horn = bpy.context.active_object
    horn.data.materials.append(iron)

    # Quench hearth basin with glowing magma coals
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.72, depth=0.72, location=(0.65, -0.35, 0.36))
    hearth = bpy.context.active_object
    hearth.data.materials.append(stone)

    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.52, depth=0.18, location=(0.65, -0.35, 0.68))
    coals = bpy.context.active_object
    coals.data.materials.append(molten)

    export_all_glb("forge_anvil_station.glb")


def build_boon_lotus_pedestal():
    reset_scene()
    obsidian = make_mat("ObsidianStone", (0.09, 0.085, 0.12, 1.0), roughness=0.58)
    gold = make_mat("LotusGold", (0.85, 0.62, 0.22, 1.0), roughness=0.32, metallic=0.88)

    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.82, depth=0.24, location=(0, 0, 0.12))
    b1 = bpy.context.active_object
    b1.data.materials.append(obsidian)

    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.55, depth=0.45, location=(0, 0, 0.46))
    b2 = bpy.context.active_object
    b2.data.materials.append(obsidian)

    # Crown of 8 lotus petals around top dish
    for i in range(8):
        ang = (i / 8.0) * math.tau
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.18, radius2=0.02, depth=0.42, location=(math.cos(ang)*0.48, math.sin(ang)*0.48, 0.72), rotation=(-math.sin(ang)*0.55, math.cos(ang)*0.55, ang))
        pet = bpy.context.active_object
        pet.data.materials.append(gold)

    export_all_glb("boon_lotus_pedestal.glb")


def build_sanctum_portal_gate():
    reset_scene()
    stone = make_tex_mat("PortalStone", os.path.join(ENV_DIR, "temple_stone_albedo.png"), 0.82)
    brass = make_mat("PortalBrass", (0.76, 0.54, 0.20, 1.0), roughness=0.35, metallic=0.85)
    sigil = make_mat("PortalGlow", (0.35, 0.85, 1.0, 1.0), roughness=0.25, emission_rgba=(0.35, 0.85, 1.0, 1.0), emission_strength=2.4)

    for sx in (-1.35, 1.35):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx, 0.0, 2.0))
        col = bpy.context.active_object
        col.scale = (0.58, 0.62, 4.0)
        col.data.materials.append(stone)

        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx, 0.0, 0.25))
        pl = bpy.context.active_object
        pl.scale = (0.82, 0.85, 0.5)
        pl.data.materials.append(brass)

    # Carved Torana triple-beam lintel
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 4.05))
    lint = bpy.context.active_object
    lint.scale = (3.85, 0.72, 0.52)
    lint.data.materials.append(stone)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 4.52))
    crest = bpy.context.active_object
    crest.scale = (2.8, 0.54, 0.35)
    crest.data.materials.append(brass)

    # Glowing arch seal plane inside doorway
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0.0, 0.0, 2.0), rotation=(1.5708, 0.0, 0.0))
    curt = bpy.context.active_object
    curt.scale = (2.1, 3.5, 1.0)
    curt.data.materials.append(sigil)

    export_all_glb("sanctum_portal_gate.glb")


def main():
    build_savitri_ferry_boat()
    build_ghat_wooden_pier()
    build_banyan_sacred_tree()
    build_kurukshetra_chariot_wreck()
    build_funeral_pyre_cairn()
    build_dundubhi_wardrum_dais()
    build_forge_anvil_station()
    build_boon_lotus_pedestal()
    build_sanctum_portal_gate()


if __name__ == "__main__":
    main()
