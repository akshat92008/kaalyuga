"""
Shared Blender 5.3+ Anime Mesh, Normal, Vertex-Outline Weight, Color Remaster & Scale Polish Helpers.
Applies the Demon Slayer / Guilty Gear Xrd pipeline cleanly:
  1. Anime Pigment Remaster + 3-Pass Bilateral Color-Block Smoothing (fixes muddy dark AI tones & chalky whites)
  2. Smooth Transferred Normals (DataTransfer CUSTOM_NORMAL from smoothed proxy cage)
  3. Vertex Color Outline Weight (COLOR_0 R-channel: thin on faces/crevices, bold on torso/blades/horns)
  4. Idle-Pose Height & Ground Normalization (prevents shrunk 1.19m Dundubhi / floating/sunk feet)
  5. Dual-Socket Weapon Markers (Socket_BladeRoot & Socket_BladeTip empties)
"""

import os
import math
import bpy
import bmesh
import mathutils
import numpy as np


def smooth_image_to_anime_flats_np(
    rgba: np.ndarray,
    is_character: bool = True,
    is_enemy: bool = False,
) -> np.ndarray:
    """
    Remasters dark/muddy or chalky-white Meshy PBR textures into vivid Demon Slayer anime color flats:
      1. Edge-preserving 3-pass bilateral smoothing (strides 1, 3, 6) so color regions read cleanly from camera.
      2. True-hue pigment gamma lift (`pow(c, 0.72) * 1.38`) for Heroes/NPCs/Weapons so dark brown/maroon
         armor & robes become rich scarlet/bronze/slate instead of mud, while preserving crisp ink crevices.
      3. Anti-chalk + demon S-curve for Enemies/Bosses: pulls chalk-white plaster down (`luma > 0.62`)
         while lifting dark mud (`luma < 0.40`) into sculpted bronze/bone/crimson tones.
    """
    h, w, _ = rgba.shape
    if h < 8 or w < 8:
        return rgba

    rgb = np.clip(rgba[..., :3], 0.0, 1.0).astype(np.float32, copy=False)
    alpha = rgba[..., 3:4].astype(np.float32, copy=False)
    luma0 = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]

    # 3-pass vectorized 3x3 bilateral filter at progressive spatial radii (1, 3, 6 px)
    cur = rgb.copy()
    for stride, range_thresh in ((1, 0.30), (3, 0.26), (6, 0.22)):
        padded = np.pad(cur, ((stride, stride), (stride, stride), (0, 0)), mode="edge")
        acc = np.zeros_like(cur)
        wsum = np.zeros((h, w, 1), dtype=np.float32)

        for dy in (-1, 0, 1):
            y0 = (dy + 1) * stride
            y1 = y0 + h
            for dx in (-1, 0, 1):
                x0 = (dx + 1) * stride
                x1 = x0 + w
                nb = padded[y0:y1, x0:x1]
                diff = (
                    np.abs(nb[..., 0] - cur[..., 0])
                    + np.abs(nb[..., 1] - cur[..., 1])
                    + np.abs(nb[..., 2] - cur[..., 2])
                )
                spatial_w = 2.0 if (dx == 0 and dy == 0) else (1.0 if (dx == 0 or dy == 0) else 0.7)
                range_w = np.clip(1.0 - diff / range_thresh, 0.0, 1.0)
                w_tot = (spatial_w * range_w)[..., None]
                acc += nb * w_tot
                wsum += w_tot

        cur = acc / np.maximum(wsum, 1e-5)

    # Preserve only very dark Sumi-e drawn ink seams (luma0 < 0.05) while lifting dark cloth/armor mud
    ink_mask = np.clip((luma0 - 0.025) / 0.045, 0.0, 1.0)[..., None]
    luma_cur = 0.299 * cur[..., 0] + 0.587 * cur[..., 1] + 0.114 * cur[..., 2]

    if is_enemy:
        # Lift muddy dark armor/skin cleanly while anchoring overly chalky bone/skin (e.g. Ghoul)
        lifted = np.power(np.maximum(cur, 1e-4), 0.74) * 1.30
        mx = np.maximum(np.maximum(lifted[..., 0], lifted[..., 1]), lifted[..., 2])
        mn = np.minimum(np.minimum(lifted[..., 0], lifted[..., 1]), lifted[..., 2])
        chroma = mx - mn
        chalk_mask = ((luma_cur > 0.60) & (chroma < 0.16)).astype(np.float32)[..., None]
        lifted = lifted * (1.0 - chalk_mask * 0.24)
        # Cool indigo shadow push on chalk highlights so pale enemies still have cel depth
        lifted[..., 2] = np.clip(lifted[..., 2] * (1.0 + chalk_mask[..., 0] * 0.06), 0.0, 1.0)
        sat = 1.30
    else:
        # Heroes / NPCs / Weapons: crisp Demon Slayer gamma lift + vivid hue retention
        lifted = np.power(np.maximum(cur, 1e-4), 0.72) * 1.38
        sat = 1.24 if is_character else 1.20

    luma_lift = (0.299 * lifted[..., 0] + 0.587 * lifted[..., 1] + 0.114 * lifted[..., 2])[..., None]
    red_dom = np.maximum(0.0, lifted[..., 0] - np.maximum(lifted[..., 1], lifted[..., 2]))[..., None]
    eff_sat = np.where(red_dom > 0.18, 1.0 + (sat - 1.0) * 0.78, sat)
    vivid = np.clip(luma_lift + (lifted - luma_lift) * eff_sat, 0.03, 0.96)

    # Dark ink crevices remain deep Sumi-e plum-black rather than grey
    crevice_rgb = np.clip(rgb * np.array([0.55, 0.50, 0.65], dtype=np.float32), 0.015, 0.08)
    out_rgb = crevice_rgb * (1.0 - ink_mask) + vivid * ink_mask

    # Gentle anime cel quantization blend (8 clean tonal steps)
    poster = np.floor(out_rgb * 8.0 + 0.45) / 8.0
    out_rgb = np.clip(out_rgb * 0.80 + poster * 0.20, 0.0, 1.0)

    return np.concatenate([out_rgb, alpha], axis=-1).astype(np.float32, copy=False)


def polish_material_textures_to_anime_flats(
    mesh_obj,
    is_character: bool = True,
    is_enemy: bool = False,
    out_png_dir: str = None,
) -> int:
    """Applies anime pigment remaster + bilateral flat-cel smoothing to base-color textures on mesh_obj."""
    processed = set()
    for mat in mesh_obj.data.materials:
        if not mat or not mat.use_nodes:
            continue
        for node in mat.node_tree.nodes:
            if node.type != "TEX_IMAGE" or node.image is None:
                continue
            img = node.image
            if img.name in processed or img.size[0] == 0 or img.size[1] == 0:
                continue
            processed.add(img.name)

            w, h = img.size[0], img.size[1]
            px = np.array(img.pixels[:], dtype=np.float32).reshape((h, w, 4))
            cleaned = smooth_image_to_anime_flats_np(px, is_character=is_character, is_enemy=is_enemy)
            img.pixels.foreach_set(cleaned.ravel())
            img.update()
            try:
                img.pack()
            except Exception:
                pass
            if out_png_dir and img.filepath_raw:
                abs_fp = bpy.path.abspath(img.filepath_raw)
                if abs_fp and os.path.abspath(abs_fp).startswith(os.path.abspath(out_png_dir)):
                    img.save()
    return len(processed)


def apply_anime_smooth_transferred_normals(mesh_obj, smooth_iterations: int = 12, smooth_factor: float = 0.65, mix_factor: float = 0.82) -> None:
    """
    Transfers smooth normals from a Laplacian-smoothed proxy copy onto mesh_obj via
    Blender DataTransfer (CUSTOM_NORMAL), eliminating jagged triangulated cel shadow edges.
    """
    if not mesh_obj or mesh_obj.type != "MESH" or len(mesh_obj.data.polygons) == 0:
        return

    mesh_obj.data.polygons.foreach_set("use_smooth", [True] * len(mesh_obj.data.polygons))

    proxy = mesh_obj.copy()
    proxy.data = mesh_obj.data.copy()
    proxy.modifiers.clear()
    bpy.context.scene.collection.objects.link(proxy)
    proxy.matrix_world = mesh_obj.matrix_world.copy()
    proxy.data.polygons.foreach_set("use_smooth", [True] * len(proxy.data.polygons))

    sm = proxy.modifiers.new(name="AnimeProxySmooth", type="SMOOTH")
    sm.factor = smooth_factor
    sm.iterations = smooth_iterations
    bpy.ops.object.select_all(action="DESELECT")
    proxy.select_set(True)
    bpy.context.view_layer.objects.active = proxy
    bpy.ops.object.modifier_apply(modifier=sm.name)

    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    dt = mesh_obj.modifiers.new(name="AnimeNormalTransfer", type="DATA_TRANSFER")
    dt.object = proxy
    dt.use_loop_data = True
    dt.data_types_loops = {"CUSTOM_NORMAL"}
    dt.loop_mapping = "NEAREST_POLYNOR"
    dt.mix_factor = mix_factor
    if len(mesh_obj.modifiers) > 1:
        try:
            bpy.ops.object.modifier_move_to_index(modifier=dt.name, index=0)
        except Exception:
            pass
    bpy.ops.object.modifier_apply(modifier=dt.name)

    bpy.data.objects.remove(proxy, do_unlink=True)


def bake_vertex_outline_weights(mesh_obj, is_weapon: bool = False) -> str:
    """
    Bakes per-corner vertex outline weights into COLOR_0 (`Col`) R channel:
      - Characters: thin weight (0.28..0.42) on upper head/face & inner concave creases,
        bold weight (0.78..1.00) on outer torso/limbs/horns/armor contours.
      - Weapons: bold weight (0.88..1.00) along blade body, lighter (0.48) at grip base.
    """
    mesh = mesh_obj.data
    if len(mesh.vertices) == 0 or len(mesh.loops) == 0:
        return ""

    for attr in list(mesh.color_attributes):
        mesh.color_attributes.remove(attr)
    ca = mesh.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="CORNER")
    mesh.color_attributes.active_color = ca

    verts = mesh.vertices
    ys = [v.co.y for v in verts]
    zs = [v.co.z for v in verts]
    use_y_up = (max(ys) - min(ys)) >= (max(zs) - min(zs))

    h_vals = ys if use_y_up else zs
    h_min = min(h_vals)
    h_span = max(0.001, max(h_vals) - h_min)

    xs = [v.co.x for v in verts]
    other = zs if use_y_up else ys
    cx = 0.5 * (min(xs) + max(xs))
    co_other = 0.5 * (min(other) + max(other))
    radii = [math.hypot(v.co.x - cx, (v.co.z if use_y_up else v.co.y) - co_other) for v in verts]
    max_r = max(0.001, max(radii))

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    vert_weights = [0.85] * len(bm.verts)

    for idx, v in enumerate(bm.verts):
        norm_h = (h_vals[idx] - h_min) / h_span
        norm_r = radii[idx] / max_r

        if is_weapon:
            w = 0.52 + 0.48 * min(1.0, norm_h * 1.25)
        else:
            cur_n = v.normal
            align_sum = 0.0
            n_cnt = 0
            for e in v.link_edges:
                ov = e.other_vert(v)
                align_sum += cur_n.dot(ov.normal)
                n_cnt += 1
            smoothness = (align_sum / n_cnt) if n_cnt > 0 else 1.0
            crevice_damp = max(0.35, min(1.0, (smoothness + 0.35) / 1.25))

            if norm_h > 0.78 and norm_r < 0.42:
                face_t = min(1.0, (norm_h - 0.78) / 0.16)
                base_w = 0.80 * (1.0 - 0.62 * face_t)
            else:
                base_w = 0.76 + 0.24 * min(1.0, norm_r * 1.15)
            w = base_w * crevice_damp

        vert_weights[idx] = max(0.20, min(1.0, w))

    bm.free()

    loop_count = len(mesh.loops)
    buf = np.empty(loop_count * 4, dtype=np.float32)
    v_indices = np.empty(loop_count, dtype=np.int32)
    mesh.loops.foreach_get("vertex_index", v_indices)
    w_arr = np.asarray(vert_weights, dtype=np.float32)[v_indices]
    buf[0::4] = w_arr
    buf[1::4] = w_arr
    buf[2::4] = w_arr
    buf[3::4] = 1.0
    ca.data.foreach_set("color", buf)
    return ca.name


def ensure_weapon_blade_sockets(mesh_obj, weapon_key: str) -> tuple:
    """
    Ensures exact Empty nodes (`Socket_BladeRoot`, `Socket_BladeTip`) sit along the weapon's
    physical blade axis so Godot's WeaponRibbon3D wraps tightly around the steel edge.
    """
    verts = mesh_obj.data.vertices
    xs = [v.co.x for v in verts]
    ys = [v.co.y for v in verts]
    zs = [v.co.z for v in verts]
    spans = (max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs))
    long_axis = int(spans.index(max(spans)))
    axis_vals = [v.co[long_axis] for v in verts]
    lo, hi = min(axis_vals), max(axis_vals)
    span = max(0.01, hi - lo)

    if "parashu" in weapon_key:
        root_f, tip_f = 0.50, 0.96
    elif "khadga" in weapon_key:
        root_f, tip_f = 0.26, 0.97
    elif "vajra" in weapon_key or "trident" in weapon_key:
        root_f, tip_f = 0.46, 0.98
    else:
        root_f, tip_f = 0.35, 0.96

    def _make_pt(frac: float) -> mathutils.Vector:
        p = [0.5 * (min(xs) + max(xs)), 0.5 * (min(ys) + max(ys)), 0.5 * (min(zs) + max(zs))]
        p[long_axis] = lo + span * frac
        return mathutils.Vector(p)

    root_co = _make_pt(root_f)
    tip_co = _make_pt(tip_f)

    for sname in ("Socket_BladeRoot", "Socket_BladeTip"):
        old = bpy.data.objects.get(sname)
        if old:
            bpy.data.objects.remove(old, do_unlink=True)

    for sname, co in (("Socket_BladeRoot", root_co), ("Socket_BladeTip", tip_co)):
        emp = bpy.data.objects.new(sname, None)
        emp.empty_display_type = "PLAIN_AXES"
        emp.empty_display_size = 0.12
        bpy.context.scene.collection.objects.link(emp)
        emp.parent = mesh_obj
        emp.location = co
    return tuple(root_co), tuple(tip_co)
