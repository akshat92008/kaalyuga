import bpy
import bmesh
import math
import os

OUT_DIR = "/Users/ashishsingh/Desktop/kaliyuga/public/kaalyuga/env3d"
os.makedirs(OUT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_material(name, base_color, roughness=0.78, metallic=0.04, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None and emission_strength > 0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_bevel(obj, width=0.03, segments=2):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(32)


def add_box(name, size, loc, mat, rot=(0, 0, 0), bevel=0.03):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0], size[1], size[2])
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0:
        add_bevel(obj, bevel, 2)
    obj.data.materials.append(mat)
    return obj


def add_cylinder(name, radius, depth, verts, loc, mat, rot=(0, 0, 0), bevel=0.025):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0:
        add_bevel(obj, bevel, 2)
    obj.data.materials.append(mat)
    return obj


def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    # Generate clean world-scale box UVs so Three.js painted stone & bronze maps tile seamlessly
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.uv.cube_project(cube_size=2.2)
            bpy.ops.object.mode_set(mode="OBJECT")
            obj.select_set(False)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"EXPORTED: {path}")


def build_temple_pillar():
    reset_scene()
    stone_dark = make_pbr_material("ObsidianStone", (0.085, 0.082, 0.105), roughness=0.72, metallic=0.06)
    stone_carved = make_pbr_material("BasaltRelief", (0.125, 0.115, 0.135), roughness=0.66, metallic=0.08)
    bronze = make_pbr_material("AgedBronze", (0.34, 0.24, 0.11), roughness=0.38, metallic=0.82)

    # Multi-stepped Chola plinth base (origin y=0 bottom -> Z-up in Blender -> Y-up on GLB export)
    add_box("PlinthBase", (2.3, 2.3, 0.42), (0, 0, 0.21), stone_dark, bevel=0.04)
    add_box("PlinthMid", (1.92, 1.92, 0.34), (0, 0, 0.59), stone_carved, bevel=0.03)
    add_box("PlinthCollar", (1.56, 1.56, 0.24), (0, 0, 0.88), bronze, bevel=0.02)

    # Fluted 12-sided lower & octagonal main carved shaft
    add_cylinder("ShaftLower", 0.68, 1.4, 12, (0, 0, 1.70), stone_dark, bevel=0.025)
    add_cylinder("LotusBand1", 0.78, 0.22, 16, (0, 0, 2.48), stone_carved, bevel=0.03)
    add_cylinder("ShaftMain", 0.62, 2.4, 8, (0, 0, 3.78), stone_dark, bevel=0.025)
    add_cylinder("BronzeBand", 0.67, 0.14, 16, (0, 0, 3.75), bronze, bevel=0.015)
    add_cylinder("LotusBand2", 0.76, 0.26, 12, (0, 0, 5.10), stone_carved, bevel=0.03)

    # Stepped overhanging Dravidian bracket capital (corbels)
    add_box("CapCore", (1.55, 1.55, 0.38), (0, 0, 5.42), stone_carved, bevel=0.035)
    add_box("CapBracketX", (2.35, 1.05, 0.34), (0, 0, 5.76), stone_dark, bevel=0.04)
    add_box("CapBracketY", (1.05, 2.35, 0.34), (0, 0, 5.76), stone_dark, bevel=0.04)
    # Broken weathered upper stone crown (tilted slab)
    add_box("BrokenTop", (1.6, 1.5, 0.36), (0.06, -0.04, 6.08), stone_dark, rot=(0.04, 0.05, 0.14), bevel=0.04)

    export_glb("temple_pillar.glb")


def build_sanctum_arch():
    reset_scene()
    stone_dark = make_pbr_material("SanctumBasalt", (0.075, 0.072, 0.095), roughness=0.76, metallic=0.05)
    stone_carved = make_pbr_material("SanctumCarved", (0.12, 0.11, 0.13), roughness=0.68, metallic=0.08)
    bronze = make_pbr_material("SanctumBronze", (0.36, 0.25, 0.12), roughness=0.36, metallic=0.84)

    for side in (-1, 1):
        px = side * 3.8
        add_box(f"GatePlinth_{side}", (2.1, 2.1, 0.55), (px, 0, 0.275), stone_dark, bevel=0.04)
        add_box(f"GatePillar_{side}", (1.35, 1.35, 5.8), (px, 0, 3.45), stone_dark, bevel=0.035)
        add_box(f"GateRib1_{side}", (1.55, 1.55, 0.28), (px, 0, 2.1), stone_carved, bevel=0.025)
        add_box(f"GateRib2_{side}", (1.55, 1.55, 0.28), (px, 0, 4.4), stone_carved, bevel=0.025)
        add_box(f"GateCap_{side}", (1.95, 1.75, 0.45), (px, 0, 6.45), stone_carved, bevel=0.03)

    # Grand Torana lintel beams (broken asymmetrical ruin near top)
    add_box("LintelMain", (10.2, 1.45, 0.92), (0, 0, 7.12), stone_dark, bevel=0.045)
    add_box("LintelRelief", (9.2, 1.68, 0.34), (0, 0, 7.72), bronze, bevel=0.025)
    add_box("CrownTierLeft", (3.6, 1.3, 0.85), (-2.3, 0, 8.28), stone_carved, rot=(0, -0.04, 0), bevel=0.04)
    add_box("CrownTierRight", (3.1, 1.3, 0.72), (2.4, 0, 8.20), stone_carved, rot=(0, 0.06, 0), bevel=0.04)
    # Central Chakra / Trident silhouette emblem silhouette on broken keystone
    add_cylinder("ChakraEmblem", 0.78, 0.28, 16, (0, 0, 8.32), bronze, rot=(math.pi * 0.5, 0, 0), bevel=0.02)

    export_glb("sanctum_arch.glb")


def build_brass_brazier():
    reset_scene()
    bronze = make_pbr_material("CholaBrass", (0.36, 0.24, 0.10), roughness=0.35, metallic=0.86)
    iron = make_pbr_material("DarkIron", (0.09, 0.085, 0.095), roughness=0.52, metallic=0.72)
    embers = make_pbr_material("GlowingCoals", (0.95, 0.32, 0.04), roughness=0.45, metallic=0.0, emission=(1.0, 0.38, 0.06), emission_strength=4.5)

    # Tripod iron claw legs
    for i in range(3):
        ang = i * (2.0 * math.pi / 3.0)
        lx = math.cos(ang) * 0.42
        ly = math.sin(ang) * 0.42
        add_box(f"Leg_{i}", (0.14, 0.14, 0.72), (lx, ly, 0.34), iron, rot=(math.sin(ang) * -0.22, math.cos(ang) * 0.22, ang), bevel=0.015)

    add_cylinder("BasinLower", 0.56, 0.26, 16, (0, 0, 0.70), iron, bevel=0.02)
    add_cylinder("BasinBowl", 0.72, 0.32, 16, (0, 0, 0.92), bronze, bevel=0.025)
    add_cylinder("BasinRim", 0.80, 0.10, 16, (0, 0, 1.09), bronze, bevel=0.015)
    add_cylinder("CoalBed", 0.58, 0.14, 14, (0, 0, 1.06), embers, bevel=0.02)

    export_glb("brass_brazier.glb")


def build_war_dais():
    reset_scene()
    basalt = make_pbr_material("DaisBasalt", (0.082, 0.080, 0.098), roughness=0.68, metallic=0.06)
    slate = make_pbr_material("DaisSlate", (0.108, 0.104, 0.125), roughness=0.58, metallic=0.10)
    bronze = make_pbr_material("DaisBronze", (0.34, 0.23, 0.10), roughness=0.38, metallic=0.84)

    # Three wide octagonal stepped sanctum tiers
    add_cylinder("DaisStep1", 7.2, 0.22, 16, (0, 0, 0.11), basalt, bevel=0.03)
    add_cylinder("DaisStep2", 6.3, 0.22, 16, (0, 0, 0.33), slate, bevel=0.03)
    add_cylinder("DaisTop", 5.4, 0.20, 16, (0, 0, 0.54), basalt, bevel=0.025)
    # Inlaid outer bronze Chakra trim ring
    bpy.ops.mesh.primitive_torus_add(major_radius=4.65, minor_radius=0.075, major_segments=32, minor_segments=10, location=(0, 0, 0.64))
    ring = bpy.context.active_object
    ring.name = "DaisBronzeRing"
    ring.data.materials.append(bronze)

    export_glb("war_dais.glb")


def build_kurukshetra_obelisk():
    reset_scene()
    stone = make_pbr_material("ObeliskStone", (0.09, 0.088, 0.108), roughness=0.75, metallic=0.05)
    iron = make_pbr_material("OldBladeIron", (0.20, 0.19, 0.21), roughness=0.42, metallic=0.82)
    bronze = make_pbr_material("HiltBronze", (0.34, 0.23, 0.10), roughness=0.38, metallic=0.82)

    add_box("MoundStone", (1.8, 1.5, 0.55), (0, 0, 0.275), stone, rot=(0, 0, 0.2), bevel=0.05)
    add_box("MonolithShaft", (0.72, 0.58, 3.2), (-0.15, 0.05, 1.75), stone, rot=(0.06, -0.05, 0.12), bevel=0.04)
    # Ancient planted giant battle-blade emerging from stone mound
    add_box("Blade", (0.14, 0.04, 1.95), (0.55, -0.18, 1.15), iron, rot=(0.24, -0.32, 0.35), bevel=0.008)
    add_box("Crossguard", (0.44, 0.10, 0.09), (0.30, -0.32, 1.88), bronze, rot=(0.24, -0.32, 0.35), bevel=0.015)

    export_glb("kurukshetra_obelisk.glb")


def build_shrine_lantern():
    reset_scene()
    stone = make_pbr_material("LanternStone", (0.14, 0.14, 0.19), roughness=0.78, metallic=0.05)
    bronze = make_pbr_material("LanternBronze", (0.38, 0.27, 0.12), roughness=0.52, metallic=0.45)
    paper = make_pbr_material(
        "LanternPaperGlow",
        (1.0, 0.72, 0.34),
        roughness=0.4,
        metallic=0.0,
        emission=(1.0, 0.68, 0.28),
        emission_strength=3.5,
    )

    add_box("LanternFoot", (0.82, 0.82, 0.24), (0, 0, 0.12), stone, bevel=0.03)
    add_cylinder("LanternPost", 0.20, 1.35, 8, (0, 0, 0.90), stone, bevel=0.02)
    add_box("LanternPlatform", (0.68, 0.68, 0.16), (0, 0, 1.65), bronze, bevel=0.02)
    add_box("LanternCore", (0.42, 0.42, 0.48), (0, 0, 1.97), paper, bevel=0.01)
    for cx, cy in [(-0.22, -0.22), (0.22, -0.22), (-0.22, 0.22), (0.22, 0.22)]:
        add_box(f"Cage_{cx}_{cy}", (0.06, 0.06, 0.50), (cx, cy, 1.97), stone, bevel=0.008)
    # Stepped pagoda shrine roof
    add_box("RoofLower", (0.96, 0.96, 0.18), (0, 0, 2.30), stone, bevel=0.03)
    add_box("RoofUpper", (0.62, 0.62, 0.16), (0, 0, 2.46), stone, bevel=0.025)
    add_cylinder("Finial", 0.12, 0.26, 8, (0, 0, 2.66), bronze, bevel=0.015)

    export_glb("shrine_lantern.glb")


if __name__ == "__main__":
    build_temple_pillar()
    build_sanctum_arch()
    build_brass_brazier()
    build_war_dais()
    build_kurukshetra_obelisk()
    build_shrine_lantern()
