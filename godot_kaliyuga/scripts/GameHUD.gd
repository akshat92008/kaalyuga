extends CanvasLayer
class_name GameHUD

## Minimal <8% Coverage Hades HUD + Story Overlays (Prologue, Boons, LOOK, Mani Altar, Codex, Ferry I)

signal prologue_finished
signal boon_chosen(boon_spec: Dictionary)
signal forge_chosen(forge_spec: Dictionary)
signal modal_state_changed(is_open: bool)
signal title_play_requested
signal title_screen_requested

var _hud_root: Control
var _world_ui_layer: Control
var _boon_tray: VBoxContainer
var _hp_bar: ProgressBar
var _posture_bar: ProgressBar
var _prana_bar: ProgressBar
var _weapon_icon: TextureRect
var _element_icon: TextureRect
var _susanoo_icon: TextureRect
var _stats_label: Label
var _room_label: Label
var _callout_label: Label
var _interact_pill: Label
var _controls_hint: Label
var _debug_label: Label
var _debug_visible: bool = false
var _screen_fx_rect: ColorRect
var _screen_fx_mat: ShaderMaterial
var _speed_line_timer: float = 0.0

var _boss_box: VBoxContainer
var _boss_name: Label
var _boss_hp: ProgressBar
var _boss_posture: ProgressBar

var _title_layer: Control
var _modal_backdrop: ColorRect
var _modal_panel: PanelContainer
var _modal_hbox: HBoxContainer
var _modal_portrait_frame: PanelContainer
var _modal_portrait: TextureRect
var _modal_content: VBoxContainer

var _ui_sfx: AudioStreamPlayer
var _ui_voice: AudioStreamPlayer
var _hades_theme: Theme
var _font_bold: Font
var _font_reg: Font

var _floating_nums: Array[Dictionary] = []
var _enemy_bar_nodes: Dictionary = {}

var _callout_timer: float = 0.0
var _scroll_idx: int = 0
var _is_modal_open: bool = false
var _modal_kind: String = ""


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_hades_theme()
	_ui_sfx = AudioStreamPlayer.new()
	_ui_sfx.bus = "SFX"
	_ui_sfx.volume_db = -5.0
	add_child(_ui_sfx)
	_ui_voice = AudioStreamPlayer.new()
	_ui_voice.bus = "Voice"
	_ui_voice.volume_db = -2.0
	add_child(_ui_voice)
	_build_world_ui_layer()
	_build_hud()
	_build_modal_shell()
	_build_title_screen()
	GameState.state_changed.connect(refresh_hud)
	GameState.damage_number_requested.connect(_on_damage_number_requested)
	refresh_hud()


func _apply_hades_theme() -> void:
	_hades_theme = Theme.new()
	if ResourceLoader.exists("res://assets/fonts/kaliyuga_serif.ttf"):
		_font_reg = load("res://assets/fonts/kaliyuga_serif.ttf") as Font
		_hades_theme.default_font = _font_reg
	if ResourceLoader.exists("res://assets/fonts/kaliyuga_serif_bold.ttf"):
		_font_bold = load("res://assets/fonts/kaliyuga_serif_bold.ttf") as Font
		if _font_reg == null:
			_hades_theme.default_font = _font_bold

	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = Color(0.085, 0.072, 0.115, 0.94)
	sb_norm.border_color = Color("#9b7738")
	sb_norm.set_border_width_all(2)
	sb_norm.set_corner_radius_all(3)
	sb_norm.set_content_margin_all(10)

	var sb_hov := StyleBoxFlat.new()
	sb_hov.bg_color = Color(0.16, 0.115, 0.19, 0.98)
	sb_hov.border_color = Color("#ffd86b")
	sb_hov.set_border_width_all(2)
	sb_hov.set_corner_radius_all(3)
	sb_hov.set_content_margin_all(10)

	var sb_prs := StyleBoxFlat.new()
	sb_prs.bg_color = Color(0.24, 0.10, 0.14, 0.98)
	sb_prs.border_color = Color("#ff7b54")
	sb_prs.set_border_width_all(2)
	sb_prs.set_corner_radius_all(3)
	sb_prs.set_content_margin_all(10)

	var sb_dis := StyleBoxFlat.new()
	sb_dis.bg_color = Color(0.05, 0.045, 0.065, 0.72)
	sb_dis.border_color = Color(0.35, 0.30, 0.25, 0.5)
	sb_dis.set_border_width_all(1)
	sb_dis.set_corner_radius_all(3)
	sb_dis.set_content_margin_all(10)

	_hades_theme.set_stylebox("normal", "Button", sb_norm)
	_hades_theme.set_stylebox("hover", "Button", sb_hov)
	_hades_theme.set_stylebox("focus", "Button", sb_hov)
	_hades_theme.set_stylebox("pressed", "Button", sb_prs)
	_hades_theme.set_stylebox("disabled", "Button", sb_dis)
	_hades_theme.set_color("font_color", "Button", Color("#f5ebd4"))
	_hades_theme.set_color("font_hover_color", "Button", Color("#ffe082"))


func _process(delta: float) -> void:
	if _speed_line_timer > 0.0:
		_speed_line_timer = maxf(0.0, _speed_line_timer - delta)
		if _screen_fx_mat:
			_screen_fx_mat.set_shader_parameter("speed_line_intensity", clampf(_speed_line_timer / 0.22, 0.0, 1.0))
	if _callout_timer > 0.0:
		_callout_timer -= delta
		if _callout_timer <= 0.0 and _callout_label:
			_callout_label.visible = false
	_update_floating_numbers(delta)
	_update_enemy_overhead_bars()
	if _debug_visible and _debug_label:
		var rudra := get_tree().get_first_node_in_group("player") as RudraPlayer
		var st: String = str(RudraPlayer.ActionState.keys()[rudra.state]) if rudra else "NONE"
		var buf: String = rudra.buffered_action if (rudra and rudra.buffered_action != "") else "-"
		var ecnt := get_tree().get_nodes_in_group("enemies").size()
		_debug_label.text = "FPS: %d | Scale: %.2f | Enemies: %d\nRudra: %s | Buffer: %s | Elem: %s" % [
			int(Engine.get_frames_per_second()),
			Engine.time_scale,
			ecnt,
			st,
			buf,
			GameState.active_element.to_upper()
		]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_debug_visible = not _debug_visible
		if _debug_label:
			_debug_label.visible = _debug_visible


func _build_world_ui_layer() -> void:
	_world_ui_layer = Control.new()
	_world_ui_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_world_ui_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _hades_theme:
		_world_ui_layer.theme = _hades_theme
	add_child(_world_ui_layer)


func _on_damage_number_requested(world_pos: Vector3, txt: String, col: Color, is_big: bool) -> void:
	if _world_ui_layer == null:
		return
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 22 if is_big else 16)
	if _font_bold:
		lbl.add_theme_font_override("font", _font_bold)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 0.95))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.modulate = col
	_world_ui_layer.add_child(lbl)
	_floating_nums.append({
		"label": lbl,
		"pos": world_pos + Vector3(randf_range(-0.45, 0.45), 0.0, randf_range(-0.35, 0.35)),
		"age": 0.0,
		"dur": 0.78 if is_big else 0.62,
	})


func _update_floating_numbers(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	for i in range(_floating_nums.size() - 1, -1, -1):
		var item: Dictionary = _floating_nums[i]
		var lbl: Label = item["label"]
		item["age"] = float(item["age"]) + delta
		var age: float = float(item["age"])
		var dur: float = float(item["dur"])
		if age >= dur or not is_instance_valid(lbl):
			if is_instance_valid(lbl):
				lbl.queue_free()
			_floating_nums.remove_at(i)
			continue
		var wp: Vector3 = item["pos"] + Vector3(0, age * 1.45, 0)
		if cam and not cam.is_position_behind(wp):
			var sp: Vector2 = cam.unproject_position(wp)
			lbl.visible = true
			lbl.position = sp - lbl.size * 0.5
			lbl.modulate.a = clampf(1.0 - pow(age / dur, 2.0), 0.0, 1.0)
		else:
			lbl.visible = false


func _update_enemy_overhead_bars() -> void:
	if _world_ui_layer == null:
		return
	var cam := get_viewport().get_camera_3d()
	var seen := {}
	if cam and GameState.current_room > 0 and not (_title_layer and _title_layer.visible):
		for e_raw in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e_raw) or e_raw.is_in_group("bosses") or e_raw is TrainingDummy:
				continue
			if e_raw.get("is_dead") == true:
				continue
			var eid := e_raw.get_instance_id()
			seen[eid] = true
			var holder: VBoxContainer = _enemy_bar_nodes.get(eid)
			if holder == null or not is_instance_valid(holder):
				holder = VBoxContainer.new()
				holder.custom_minimum_size = Vector2(72, 0)
				holder.add_theme_constant_override("separation", 2)
				holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var n_lbl := Label.new()
				n_lbl.name = "Tag"
				n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				n_lbl.add_theme_font_size_override("font_size", 10)
				n_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
				n_lbl.add_theme_constant_override("outline_size", 3)
				holder.add_child(n_lbl)
				var hp_b := _make_bar(Color("#e03448"), 6)
				hp_b.name = "HP"
				holder.add_child(hp_b)
				var pos_b := _make_bar(Color("#f2c45a"), 4)
				pos_b.name = "POS"
				holder.add_child(pos_b)
				holder.set_meta("hp_bar", hp_b)
				holder.set_meta("pos_bar", pos_b)
				holder.set_meta("tag_lbl", n_lbl)
				_world_ui_layer.add_child(holder)
				_enemy_bar_nodes[eid] = holder

			var wp: Vector3 = e_raw.global_position + Vector3(0, 2.38, 0)
			if cam.is_position_behind(wp):
				holder.visible = false
				continue
			holder.visible = true
			var sp := cam.unproject_position(wp)
			holder.position = sp - Vector2(36, 16)
			var hp_bar: ProgressBar = holder.get_meta("hp_bar")
			var pos_bar: ProgressBar = holder.get_meta("pos_bar")
			var tag_lbl: Label = holder.get_meta("tag_lbl")
			hp_bar.max_value = float(e_raw.get("max_hp"))
			hp_bar.value = float(e_raw.get("hp"))
			pos_bar.max_value = float(e_raw.get("max_posture"))
			pos_bar.value = float(e_raw.get("posture"))
			var stunned: bool = float(e_raw.get("stun_timer")) > 0.2
			tag_lbl.text = "[E] EXECUTE" if stunned else ""
			tag_lbl.modulate = Color("#ffd86b")

	for eid in _enemy_bar_nodes.keys():
		if not seen.has(eid):
			var node: Control = _enemy_bar_nodes[eid]
			if is_instance_valid(node):
				node.queue_free()
			_enemy_bar_nodes.erase(eid)


func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _hades_theme:
		_hud_root.theme = _hades_theme
	add_child(_hud_root)

	# Top-left Hades Ornamented Panel + Medallion Strip (<8% screen footprint)
	var hud_panel := PanelContainer.new()
	hud_panel.position = Vector2(16, 12)
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.05, 0.045, 0.075, 0.86)
	hsb.border_color = Color("#c89d46")
	hsb.set_border_width_all(2)
	hsb.set_corner_radius_all(4)
	hsb.set_content_margin_all(10)
	hud_panel.add_theme_stylebox_override("panel", hsb)
	_hud_root.add_child(hud_panel)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	hud_panel.add_child(hrow)

	var icons_col := VBoxContainer.new()
	icons_col.add_theme_constant_override("separation", 4)
	hrow.add_child(icons_col)

	var med_top := HBoxContainer.new()
	med_top.add_theme_constant_override("separation", 4)
	icons_col.add_child(med_top)
	_weapon_icon = _make_medallion("res://assets/ui/icon_parashu.png", 44)
	med_top.add_child(_weapon_icon)
	_element_icon = _make_medallion("res://assets/ui/icon_agni.png", 44)
	med_top.add_child(_element_icon)
	_susanoo_icon = _make_medallion("res://assets/ui/icon_susanoo.png", 44)
	_susanoo_icon.modulate = Color(0.45, 0.40, 0.45, 0.45)
	med_top.add_child(_susanoo_icon)

	var tl := VBoxContainer.new()
	tl.custom_minimum_size = Vector2(276, 0)
	tl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tl.add_theme_constant_override("separation", 4)
	hrow.add_child(tl)

	_room_label = Label.new()
	_room_label.add_theme_font_size_override("font_size", 13)
	_room_label.modulate = Color("#ffd86b")
	tl.add_child(_room_label)

	_hp_bar = _make_bar(Color("#d93848"), 14)
	_hp_bar.custom_minimum_size.x = 276
	_hp_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tl.add_child(_hp_bar)
	_posture_bar = _make_bar(Color("#e8b84b"), 7)
	_posture_bar.custom_minimum_size.x = 276
	_posture_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tl.add_child(_posture_bar)
	_prana_bar = _make_bar(Color("#38bdf8"), 7)
	_prana_bar.custom_minimum_size.x = 276
	_prana_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tl.add_child(_prana_bar)

	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 11)
	_stats_label.modulate = Color("#e8dcc4")
	_stats_label.custom_minimum_size.x = 276
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.add_child(_stats_label)

	# Left-Edge Active Boon & Forge Sidebar
	_boon_tray = VBoxContainer.new()
	_boon_tray.position = Vector2(18, 154)
	_boon_tray.add_theme_constant_override("separation", 5)
	_boon_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_boon_tray)

	# Top-right Boss Bar (zero overlap with top-left player bars!)
	_boss_box = VBoxContainer.new()
	_boss_box.anchor_left = 1.0
	_boss_box.anchor_right = 1.0
	_boss_box.offset_left = -450
	_boss_box.offset_right = -20
	_boss_box.offset_top = 18
	_boss_box.visible = false
	_hud_root.add_child(_boss_box)

	_boss_name = Label.new()
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.add_theme_font_size_override("font_size", 15)
	_boss_name.modulate = Color("#ffd494")
	_boss_box.add_child(_boss_name)
	_boss_hp = _make_bar(Color("#cc293c"), 16)
	_boss_box.add_child(_boss_hp)
	_boss_posture = _make_bar(Color("#f2c45a"), 8)
	_boss_box.add_child(_boss_posture)

	# Top-center Combat Callout (positioned safely below Boss Bar & clear of Top-Left HUD panel)
	_callout_label = Label.new()
	_callout_label.anchor_left = 0.5
	_callout_label.anchor_right = 0.5
	_callout_label.offset_left = -360
	_callout_label.offset_right = 360
	_callout_label.offset_top = 128
	_callout_label.offset_bottom = 166
	_callout_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_callout_label.add_theme_font_size_override("font_size", 17)
	if _font_bold:
		_callout_label.add_theme_font_override("font", _font_bold)
	_callout_label.add_theme_color_override("font_outline_color", Color(0.02, 0.015, 0.03, 0.96))
	_callout_label.add_theme_constant_override("outline_size", 5)
	_callout_label.visible = false
	_hud_root.add_child(_callout_label)

	# Bottom-center Interact / LOOK prompt pill
	_interact_pill = Label.new()
	_interact_pill.anchor_left = 0.5
	_interact_pill.anchor_right = 0.5
	_interact_pill.anchor_top = 1.0
	_interact_pill.anchor_bottom = 1.0
	_interact_pill.offset_left = -260
	_interact_pill.offset_right = 260
	_interact_pill.offset_top = -74
	_interact_pill.offset_bottom = -44
	_interact_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interact_pill.add_theme_font_size_override("font_size", 15)
	_interact_pill.modulate = Color("#ffe082")
	_interact_pill.visible = false
	_hud_root.add_child(_interact_pill)

	# Bottom-left tiny keybind reminder
	_controls_hint = Label.new()
	_controls_hint.anchor_top = 1.0
	_controls_hint.anchor_bottom = 1.0
	_controls_hint.offset_left = 18
	_controls_hint.offset_top = -30
	_controls_hint.offset_right = 1120
	_controls_hint.add_theme_font_size_override("font_size", 11)
	_controls_hint.modulate = Color(0.82, 0.78, 0.70, 0.78)
	_controls_hint.text = "WASD Move | LMB Slash | RMB Heavy | SPACE Dash (Cross Chasms) | SHIFT Parry / Hold Restraint | Z Susanoo | Q/R/4 Astras (2x Upasamhara) | TAB Form | F Flask | E Interact/Execute/LOOK | F3 Telemetry"
	_hud_root.add_child(_controls_hint)

	_debug_label = Label.new()
	_debug_label.anchor_left = 1.0
	_debug_label.anchor_right = 1.0
	_debug_label.offset_left = -360
	_debug_label.offset_right = -16
	_debug_label.offset_top = 14
	_debug_label.offset_bottom = 64
	_debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_debug_label.add_theme_font_size_override("font_size", 12)
	_debug_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_debug_label.add_theme_constant_override("outline_size", 3)
	_debug_label.modulate = Color("#7cf4ff")
	_debug_label.visible = false
	_hud_root.add_child(_debug_label)

	_screen_fx_rect = ColorRect.new()
	_screen_fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_fx_mat = ShaderMaterial.new()
	_screen_fx_mat.shader = preload("res://shaders/anime_screen_fx.gdshader")
	_screen_fx_rect.material = _screen_fx_mat
	_hud_root.add_child(_screen_fx_rect)


func trigger_speed_lines(col: Color = Color("#ffe89e"), duration: float = 0.20) -> void:
	_speed_line_timer = maxf(_speed_line_timer, duration)
	if _screen_fx_mat:
		_screen_fx_mat.set_shader_parameter("speed_line_color", col)
		_screen_fx_mat.set_shader_parameter("speed_line_intensity", 0.95)


func set_eclipse_screen_fx(active: bool) -> void:
	if _screen_fx_mat:
		_screen_fx_mat.set_shader_parameter("eclipse_intensity", 0.78 if active else 0.0)


func _make_medallion(res_path: String, sz: int) -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(sz, sz)
	if ResourceLoader.exists(res_path):
		tr.texture = load(res_path) as Texture2D
	return tr


func _make_bar(fill_col: Color, h: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, h)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.05, 0.09, 0.92)
	bg.border_color = Color("#7a5c28")
	bg.set_border_width_all(1)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar


func _build_modal_shell() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.03, 0.03, 0.05, 0.82)
	_modal_backdrop.visible = false
	if _hades_theme:
		_modal_backdrop.theme = _hades_theme
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(center)

	_modal_panel = PanelContainer.new()
	_modal_panel.custom_minimum_size = Vector2(900, 0)
	if ResourceLoader.exists("res://assets/ui/ui_hades_panel_frame.png"):
		var sbt := StyleBoxTexture.new()
		sbt.texture = load("res://assets/ui/ui_hades_panel_frame.png") as Texture2D
		sbt.texture_margin_left = 28
		sbt.texture_margin_top = 28
		sbt.texture_margin_right = 28
		sbt.texture_margin_bottom = 28
		sbt.content_margin_left = 28
		sbt.content_margin_top = 26
		sbt.content_margin_right = 28
		sbt.content_margin_bottom = 26
		_modal_panel.add_theme_stylebox_override("panel", sbt)
	else:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.055, 0.08, 0.97)
		sb.border_color = Color("#c89d46")
		sb.set_border_width_all(2)
		sb.set_content_margin_all(24)
		_modal_panel.add_theme_stylebox_override("panel", sb)
	center.add_child(_modal_panel)

	_modal_hbox = HBoxContainer.new()
	_modal_hbox.add_theme_constant_override("separation", 22)
	_modal_panel.add_child(_modal_hbox)

	_modal_portrait_frame = PanelContainer.new()
	_modal_portrait_frame.custom_minimum_size = Vector2(190, 250)
	_modal_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.03, 0.03, 0.045, 0.95)
	psb.border_color = Color("#c89d46")
	psb.set_border_width_all(2)
	psb.set_content_margin_all(4)
	_modal_portrait_frame.add_theme_stylebox_override("panel", psb)
	_modal_hbox.add_child(_modal_portrait_frame)

	_modal_portrait = TextureRect.new()
	_modal_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_modal_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_modal_portrait.custom_minimum_size = Vector2(182, 242)
	_modal_portrait_frame.add_child(_modal_portrait)
	_modal_portrait_frame.visible = false

	_modal_content = VBoxContainer.new()
	_modal_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_content.add_theme_constant_override("separation", 12)
	_modal_hbox.add_child(_modal_content)


func _set_modal_portrait(char_id: String) -> void:
	if _modal_portrait_frame == null or _modal_portrait == null:
		return
	var ppath := "res://assets/portraits/%s.png" % char_id
	if char_id != "" and ResourceLoader.exists(ppath):
		_modal_portrait.texture = load(ppath) as Texture2D
		_modal_portrait_frame.visible = true
	else:
		_modal_portrait.texture = null
		_modal_portrait_frame.visible = false


func _play_ui_audio(player: AudioStreamPlayer, res_path: String) -> void:
	if player and res_path != "" and ResourceLoader.exists(res_path):
		player.stream = load(res_path)
		player.play()


func refresh_hud() -> void:
	if _hp_bar == null:
		return
	_hp_bar.max_value = GameState.max_hp
	_hp_bar.value = GameState.hp
	_posture_bar.max_value = GameState.max_posture
	_posture_bar.value = GameState.posture
	_prana_bar.max_value = GameState.max_prana
	_prana_bar.value = GameState.prana

	var spec: Dictionary = GameState.CHAMBER_SPECS.get(GameState.current_room, {})
	_room_label.text = str(spec.get("title", "ACT I · KURUKSHETRA"))
	var karma_tag := "NEUTRAL"
	if GameState.karma_balance >= 20:
		karma_tag = "RAJAS (+%d)" % GameState.karma_balance
	elif GameState.karma_balance <= -20:
		karma_tag = "SAMYAMA (%d)" % GameState.karma_balance
	var w_info: Dictionary = GameState.WEAPON_CATALOG.get(GameState.active_weapon, GameState.WEAPON_CATALOG["parashu"])
	if _weapon_icon:
		var wpath := "res://assets/ui/icon_%s.png" % GameState.active_weapon
		var wtex := AssetCache.get_tex(wpath)
		if wtex:
			_weapon_icon.texture = wtex
	if _element_icon:
		var epath := "res://assets/ui/icon_%s.png" % GameState.active_element
		var etex := AssetCache.get_tex(epath)
		if etex:
			_element_icon.texture = etex
	if _susanoo_icon:
		_susanoo_icon.modulate = Color(1.0, 0.35, 0.45, 1.0) if GameState.susanoo_active_timer > 0.0 else Color(0.55, 0.48, 0.52, 0.55)
	_stats_label.text = "HP %d/%d · Flask [F]: %d · %s · %s/%s · %s · Smriti %d · LOOK %d/6 · Boons %d" % [
		int(GameState.hp), int(GameState.max_hp), GameState.prana_flasks,
		str(w_info.get("name", "Parashu")),
		GameState.active_vritti.to_upper(), GameState.active_element.to_upper(),
		karma_tag, GameState.smriti_ash, GameState.looks_found.size(), GameState.owned_boon_ids.size()
	]
	_refresh_boon_tray()


func _patron_icon_path(pid: String) -> String:
	var low := pid.to_lower()
	if "nezha" in low or "agni" in low or "scorch" in low or "blaze" in low:
		return "res://assets/ui/icon_agni.png"
	if "erlang" in low or "indra" in low or "lightning" in low or "vajra" in low:
		return "res://assets/ui/icon_vajra.png"
	if "aoguang" in low or "varuna" in low or "tidal" in low or "deflect" in low:
		return "res://assets/ui/icon_varuna.png"
	if "subhuti" in low or "vayu" in low or "dash" in low or "wind" in low:
		return "res://assets/ui/icon_vayu.png"
	return "res://assets/ui/icon_susanoo.png"


func _refresh_boon_tray() -> void:
	if _boon_tray == null:
		return
	for c in _boon_tray.get_children():
		c.queue_free()
	var all_boons: Array = CombatConstants.boons_data.get("boons", [])
	var shown := 0
	for bid in GameState.owned_boon_ids:
		if shown >= 6:
			break
		var bname := bid
		var pid := bid
		for b in all_boons:
			if typeof(b) == TYPE_DICTIONARY and str(b.get("id", "")) == bid:
				bname = str(b.get("name", bid))
				pid = str(b.get("patronId", bid))
				break
		_add_boon_pill(bname, _patron_icon_path(pid), Color("#ffd86b"))
		shown += 1
	for fid in GameState.owned_forge_ids:
		if shown >= 7:
			break
		_add_boon_pill(fid.replace("forge_", "").replace("_", " ").capitalize(), "res://assets/ui/icon_%s.png" % GameState.active_weapon, Color("#ff8a47"))
		shown += 1


func _add_boon_pill(title: String, icon_path: String, accent: Color) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.085, 0.82)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.65)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(4)
	p.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	p.add_child(hb)
	hb.add_child(_make_medallion(icon_path, 26))
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.modulate = accent
	hb.add_child(lbl)
	_boon_tray.add_child(p)


func set_boss_hud(visible_flag: bool, boss_name_str: String = "", hp_val: float = 0.0, hp_max: float = 1.0, pos_val: float = 0.0, pos_max: float = 1.0) -> void:
	_boss_box.visible = visible_flag
	if visible_flag:
		_boss_name.text = boss_name_str
		_boss_hp.max_value = hp_max
		_boss_hp.value = hp_val
		_boss_posture.max_value = pos_max
		_boss_posture.value = pos_val


func show_callout(text: String, color: Color = Color("#ffe082"), duration: float = 1.65) -> void:
	_callout_label.text = text
	_callout_label.modulate = color
	_callout_label.visible = true
	_callout_timer = duration


func set_interact_prompt(prompt: String) -> void:
	if prompt.is_empty():
		_interact_pill.visible = false
	else:
		_interact_pill.text = "[E] " + prompt
		_interact_pill.visible = true


func _clear_modal() -> void:
	for c in _modal_content.get_children():
		c.queue_free()


func _open_modal(kind: String = "dialog") -> void:
	_is_modal_open = true
	_modal_kind = kind
	_modal_backdrop.visible = true
	emit_signal("modal_state_changed", true)


func close_modal() -> void:
	_is_modal_open = false
	_modal_kind = ""
	_modal_backdrop.visible = false
	_clear_modal()
	emit_signal("modal_state_changed", false)


func is_modal_open() -> bool:
	return _is_modal_open


func is_pause_open() -> bool:
	return _is_modal_open and _modal_kind == "pause"


func is_title_open() -> bool:
	return _title_layer != null and _title_layer.visible


func show_title_screen(show_flag: bool) -> void:
	if _title_layer:
		_title_layer.visible = show_flag
	if _hud_root:
		_hud_root.visible = not show_flag
	if _world_ui_layer:
		_world_ui_layer.visible = not show_flag


func _build_title_screen() -> void:
	_title_layer = Control.new()
	_title_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_layer.visible = false
	if _hades_theme:
		_title_layer.theme = _hades_theme
	add_child(_title_layer)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://assets/ui/title_keyart.jpg"):
		bg.texture = load("res://assets/ui/title_keyart.jpg") as Texture2D
	else:
		var im := Image.load_from_file(ProjectSettings.globalize_path("res://assets/ui/title_keyart.jpg"))
		if im:
			bg.texture = ImageTexture.create_from_image(im)
	_title_layer.add_child(bg)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.025, 0.05, 0.56)
	_title_layer.add_child(shade)

	var card := PanelContainer.new()
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = 68
	card.offset_right = 560
	card.offset_top = -230
	card.offset_bottom = 230
	if ResourceLoader.exists("res://assets/ui/ui_hades_panel_frame.png"):
		var sbt := StyleBoxTexture.new()
		sbt.texture = load("res://assets/ui/ui_hades_panel_frame.png") as Texture2D
		sbt.texture_margin_left = 28
		sbt.texture_margin_top = 28
		sbt.texture_margin_right = 28
		sbt.texture_margin_bottom = 28
		sbt.content_margin_left = 32
		sbt.content_margin_top = 28
		sbt.content_margin_right = 32
		sbt.content_margin_bottom = 28
		card.add_theme_stylebox_override("panel", sbt)
	_title_layer.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var badge := Label.new()
	badge.text = "ACT I VERTICAL SLICE · VAITARANI TO KURUKSHETRA"
	badge.add_theme_font_size_override("font_size", 11)
	badge.modulate = Color("#ffd86b")
	vb.add_child(badge)

	var t_main := Label.new()
	t_main.text = "KALIYUGA"
	if _font_bold:
		t_main.add_theme_font_override("font", _font_bold)
	t_main.add_theme_font_size_override("font_size", 48)
	t_main.modulate = Color("#fff4dc")
	vb.add_child(t_main)

	var t_sub := Label.new()
	t_sub.text = "THE BLEEDING CROWN"
	t_sub.add_theme_font_size_override("font_size", 18)
	t_sub.modulate = Color("#ff5b69")
	vb.add_child(t_sub)

	var med_row := HBoxContainer.new()
	med_row.add_theme_constant_override("separation", 10)
	for mp in ["res://assets/ui/icon_parashu.png", "res://assets/ui/icon_susanoo.png", "res://assets/ui/icon_agni.png"]:
		med_row.add_child(_make_medallion(mp, 46))
	vb.add_child(med_row)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	vb.add_child(sp)

	var play_btn := Button.new()
	play_btn.custom_minimum_size = Vector2(0, 44)
	play_btn.text = "CONTINUE AT SAVITRI'S BOAT" if GameState.runs_attempted > 0 else "ENTER SAVITRI'S BOAT · PLAY ACT I"
	play_btn.pressed.connect(func():
		_play_ui_audio(_ui_sfx, "res://assets/sfx/boon_chime.wav")
		emit_signal("title_play_requested")
	)
	vb.add_child(play_btn)

	var set_btn := Button.new()
	set_btn.custom_minimum_size = Vector2(0, 38)
	set_btn.text = "AUDIO & DISPLAY SETTINGS"
	set_btn.pressed.connect(func():
		_play_ui_audio(_ui_sfx, "res://assets/sfx/boon_chime.wav")
		show_settings_modal("title")
	)
	vb.add_child(set_btn)

	var quit_btn := Button.new()
	quit_btn.custom_minimum_size = Vector2(0, 38)
	quit_btn.text = "QUIT TO DESKTOP"
	quit_btn.pressed.connect(func(): get_tree().quit())
	vb.add_child(quit_btn)


func show_pause_menu() -> void:
	_clear_modal()
	_set_modal_portrait("rudra")
	_open_modal("pause")
	var mins := int(GameState.run_elapsed_sec) / 60
	var secs := int(GameState.run_elapsed_sec) % 60
	_add_label("PAUSED · CHRONICLE OF KURUKSHETRA", 13, Color("#ffd86b"))
	_add_label("Samsara Awaits, Rudra", 24, Color("#fff5e0"))
	_add_label("Time: %02d:%02d · Slain: %d · Boons: %d · Smriti: %d" % [mins, secs, GameState.run_kills, GameState.owned_boon_ids.size(), GameState.smriti_ash], 13, Color("#cfc2aa"))

	var res_btn := Button.new()
	res_btn.text = "Resume Combat [ESC]"
	res_btn.pressed.connect(close_modal)
	_modal_content.add_child(res_btn)

	var cfg_btn := Button.new()
	cfg_btn.text = "Audio & Display Settings"
	cfg_btn.pressed.connect(func(): show_settings_modal("pause"))
	_modal_content.add_child(cfg_btn)

	if GameState.current_room > 0:
		var hub_btn := Button.new()
		hub_btn.text = "Return to Savitri's Boat (End Run)"
		hub_btn.pressed.connect(func():
			close_modal()
			GameState.handle_player_death("Returned to Vaitarani")
		)
		_modal_content.add_child(hub_btn)

	var tit_btn := Button.new()
	tit_btn.text = "Return to Title Screen"
	tit_btn.pressed.connect(func():
		close_modal()
		emit_signal("title_screen_requested")
	)
	_modal_content.add_child(tit_btn)


func show_settings_modal(back_target: String = "pause") -> void:
	_clear_modal()
	_set_modal_portrait("lohakara")
	_open_modal("settings")
	_add_label("SETTINGS · AUDIO & DISPLAY", 14, Color("#ffd86b"))
	_add_label("Tune AudioServer Buses & Window Mode:", 19, Color("#fff5e0"))

	_add_vol_slider("Master Volume", GameState.vol_master, func(v: float):
		GameState.vol_master = v; GameState.apply_audio_settings()
	)
	_add_vol_slider("Music (BGM)", GameState.vol_bgm, func(v: float):
		GameState.vol_bgm = v; GameState.apply_audio_settings()
	)
	_add_vol_slider("Combat SFX", GameState.vol_sfx, func(v: float):
		GameState.vol_sfx = v; GameState.apply_audio_settings()
	)
	_add_vol_slider("Voice Lines", GameState.vol_voice, func(v: float):
		GameState.vol_voice = v; GameState.apply_audio_settings()
	)

	var fs_btn := Button.new()
	fs_btn.text = "Display Mode: %s (Click to Toggle)" % ("FULLSCREEN" if GameState.is_fullscreen else "WINDOWED")
	fs_btn.pressed.connect(func():
		GameState.is_fullscreen = not GameState.is_fullscreen
		GameState.apply_display_settings()
		GameState.save_progress()
		show_settings_modal(back_target)
	)
	_modal_content.add_child(fs_btn)

	var back_btn := Button.new()
	back_btn.text = "Save & Back"
	back_btn.pressed.connect(func():
		GameState.save_progress()
		if back_target == "pause":
			show_pause_menu()
		else:
			close_modal()
	)
	_modal_content.add_child(back_btn)


func _add_vol_slider(title: String, init_val: float, on_changed: Callable) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	var lbl := Label.new()
	lbl.text = "%s: %d%%" % [title, int(round(init_val * 100.0))]
	lbl.custom_minimum_size = Vector2(180, 0)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.modulate = Color("#e8dcc4")
	hb.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = init_val
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(nv: float):
		lbl.text = "%s: %d%%" % [title, int(round(nv * 100.0))]
		on_changed.call(nv)
	)
	hb.add_child(sl)
	_modal_content.add_child(hb)


func show_run_summary(is_victory: bool, snap: Dictionary) -> void:
	_clear_modal()
	_set_modal_portrait("rudra" if is_victory else "savitri")
	_open_modal("summary")
	var secs_total := int(snap.get("elapsed_sec", 0.0))
	var mins := secs_total / 60
	var secs := secs_total % 60
	_add_label("ACT I CHRONICLE · VICTORY" if is_victory else "VAITARANI CLAIMS YOU · FALLEN IN BATTLE", 14, Color("#ffd86b") if is_victory else Color("#ff5b69"))
	_add_label("Sovereigns of Kurukshetra Broken!" if is_victory else "Defeated by: " + str(snap.get("killer", "Asura Horde")), 24, Color("#fff5e0"))
	var wname := str(GameState.WEAPON_CATALOG.get(str(snap.get("weapon", "parashu")), {}).get("name", "Parashu"))
	_add_label("Run Time: %02d:%02d  ·  Foes Slain: %d  ·  Damage Dealt: %d\nLoadout: %s (%s) · Smriti Ash Gained: +%d" % [
		mins, secs, int(snap.get("kills", 0)), int(snap.get("damage_dealt", 0)),
		wname, str(snap.get("vritti", "smash")).to_upper(), int(snap.get("smriti_earned", 20))
	], 13, Color("#ded2bc"), true)

	var boons: Array = snap.get("boons", [])
	if not boons.is_empty():
		var mrow := HBoxContainer.new()
		mrow.add_theme_constant_override("separation", 8)
		for bid in boons:
			mrow.add_child(_make_medallion(_patron_icon_path(str(bid)), 36))
		_modal_content.add_child(mrow)

	var dock_btn := Button.new()
	dock_btn.text = "Wake on Savitri's Boat ->"
	dock_btn.pressed.connect(func():
		close_modal()
		GameState.start_new_run(true)
		GameState.go_to_room(GameState.RoomType.HUB_SAVITRI_BOAT)
	)
	_modal_content.add_child(dock_btn)


func show_prologue_scroll(idx: int = 0) -> void:
	var scrolls: Array = CombatConstants.story_data.get("prologueScrolls", [])
	if scrolls.is_empty():
		emit_signal("prologue_finished")
		return
	_scroll_idx = clampi(idx, 0, scrolls.size() - 1)
	var sc: Dictionary = scrolls[_scroll_idx]
	_clear_modal()
	_set_modal_portrait("sanjaya")
	_open_modal()

	_add_label(str(sc.get("roman", "SCROLL")) + " · " + str(sc.get("sanskritSubtitle", "")), 12, Color("#d4a548"))
	_add_label(str(sc.get("title", "")), 24, Color("#fff5e0"))
	_add_label(str(sc.get("visualDirection", "")), 13, Color("#b9ae98"), true)
	_add_label("SANJAYA: " + str(sc.get("sanjayaNarration", "")), 14, Color("#f5dca0"), true)
	for dl in sc.get("dialogueLines", []):
		_add_label("%s: %s" % [str(dl.get("speaker", "")), str(dl.get("text", ""))], 14, Color("#ffe9c2"), true)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_modal_content.add_child(row)

	if _scroll_idx < scrolls.size() - 1:
		var next_btn := Button.new()
		next_btn.text = "Next Scroll ->"
		next_btn.pressed.connect(func(): show_prologue_scroll(_scroll_idx + 1))
		row.add_child(next_btn)

	var play_btn := Button.new()
	play_btn.text = "Begin Opening Hill (Eighteenth Night) ->" if not GameState.opening_completed else "Enter Savitri's Boat / Charnel Plains"
	play_btn.pressed.connect(func():
		GameState.prologue_completed = true
		GameState.save_progress()
		if not GameState.opening_completed:
			show_opening_hill(1)
		else:
			close_modal()
			emit_signal("prologue_finished")
	)
	row.add_child(play_btn)


func show_opening_hill(step: int = 1) -> void:
	_clear_modal()
	_set_modal_portrait("preserver" if step == 4 else "rudra")
	_open_modal()
	var scenes := {
		1: ["SCENE 1 OF 4 · HEAVEN'S GATE RAMPAGE", "The Boy Who Was Forged as an Astra", "With all six shards of the Mani whole in your brow, you tear through the outer bronze barricades on the Eighteenth Night. Father Kaala-Chakra taught only one rule: a weapon does not ask who stands behind the gate."],
		2: ["SCENE 2 OF 4 · RIDGE ABOVE SHISHIRA", "Two Hundred Paces Above the Valley", "Down in the dark valley glow oil lamps inside canvas tents. Kaala-Chakra orders you to loose the Brahmashira without walking the two hundred paces down to look."],
		3: ["SCENE 3 OF 4 · WHITE FIRE", "The Brahmashira Falls", "Forty thousand vanish in silent white fire—among them Savitri's daughter Ila and Vrikodara's wife and son in Tent III."],
		4: ["SCENE 4 OF 4 · THE PRESERVER", "“Rudra. Go and look.”", "Vishnu holds time for one breath, shatters the Mani in your brow into six shards, and casts you into the river Vaitarani. Three thousand years later, Savitri pulls you into her boat."],
	}
	var s: Array = scenes.get(step, scenes[1])
	_add_label(s[0], 12, Color("#ff7b54"))
	_add_label(s[1], 24, Color("#fff5e0"))
	_add_label(s[2], 14, Color("#ded2bc"), true)

	var btn := Button.new()
	if step < 4:
		btn.text = "Continue ->"
		btn.pressed.connect(func(): show_opening_hill(step + 1))
	else:
		btn.text = "Wake on Savitri's Boat"
		btn.pressed.connect(func():
			GameState.opening_completed = true
			GameState.save_progress()
			close_modal()
			emit_signal("prologue_finished")
		)
	_modal_content.add_child(btn)


func show_boon_picker(picks: Array[Dictionary]) -> void:
	_clear_modal()
	_set_modal_portrait("preserver")
	_play_ui_audio(_ui_sfx, "res://assets/sfx/boon_chime.wav")
	_open_modal()
	_add_label("DEVA ANUGRAHA · CHOOSE ONE BLESSING (AKSHA REROLLS: %d)" % GameState.aksha_rerolls, 13, Color("#ffd86b"))
	_add_label("Patrons of Kurukshetra answer your Parashu:", 20, Color("#fff5e0"))

	for b in picks:
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var b_icon := _patron_icon_path(str(b.get("patronId", "")))
		if ResourceLoader.exists(b_icon):
			btn.icon = load(b_icon) as Texture2D
			btn.add_theme_constant_override("icon_max_width", 38)
		btn.text = "[%s] %s (%s)\n%s\n-> %s" % [
			str(b.get("rarity", "Epic")),
			str(b.get("name", "")),
			str(b.get("sanskritName", "")),
			str(b.get("summary", "")),
			str(b.get("statCallout", ""))
		]
		var boon_copy := b
		btn.pressed.connect(func():
			GameState.add_boon(boon_copy)
			close_modal()
			emit_signal("boon_chosen", boon_copy)
		)
		_modal_content.add_child(btn)

	if GameState.aksha_rerolls > 0:
		var reroll_btn := Button.new()
		reroll_btn.text = "Cast Aksha Dice — Reroll Blessings (%d remaining)" % GameState.aksha_rerolls
		reroll_btn.pressed.connect(func():
			GameState.aksha_rerolls -= 1
			show_boon_picker(GameState.roll_three_boons())
		)
		_modal_content.add_child(reroll_btn)


func show_astra_forge_picker(picks: Array[Dictionary]) -> void:
	_clear_modal()
	_set_modal_portrait("lohakara")
	_play_ui_audio(_ui_sfx, "res://assets/sfx/sfx_forge_hammer.mp3")
	_open_modal()
	_add_label("LOHAKARA'S ASTRA FORGE · WEAPON MUTATION", 13, Color("#ff8a47"))
	_add_label("Choose one permanent combat mutation for this run:", 20, Color("#fff5e0"))
	for f in picks:
		var btn := Button.new()
		btn.text = "%s\n-> %s" % [str(f.get("name", "")), str(f.get("desc", ""))]
		var f_copy := f
		btn.pressed.connect(func():
			GameState.add_astra_forge(f_copy)
			close_modal()
			emit_signal("forge_chosen", f_copy)
		)
		_modal_content.add_child(btn)


func show_look_clue(clue: Dictionary) -> void:
	_clear_modal()
	var cid := str(clue.get("id", "")).to_lower()
	var pid := "sanjaya"
	if "dundubhi" in cid:
		pid = "dundubhi"
	elif "vrikodara" in cid or "tent" in cid:
		pid = "vrikodara"
	_set_modal_portrait(pid)
	_open_modal()
	GameState.record_look_clue(str(clue.get("id", "")))
	_add_label("[E] LOOK · ROOM TONE ONLY (%d/6 FOUND)" % GameState.looks_found.size(), 12, Color("#9fd4ff"))
	_add_label(str(clue.get("title", "")), 22, Color("#fff5e0"))
	_add_label(str(clue.get("observation", "")), 14, Color("#ded2bc"), true)
	if clue.has("savitriComment"):
		_add_label("SAVITRI: " + str(clue.get("savitriComment", "")), 14, Color("#f5b952"), true)
	var btn := Button.new()
	btn.text = "Close [Resume]"
	btn.pressed.connect(close_modal)
	_modal_content.add_child(btn)


func show_hub_station_modal(station_id: String, play_voice: bool = true) -> void:
	_clear_modal()
	_open_modal()
	if station_id == "savitri":
		_set_modal_portrait("savitri")
		if play_voice:
			_play_ui_audio(_ui_voice, "res://assets/voice/savitri_hub.mp3")
		var l := GameState.get_lantern_state()
		_add_label("SAVITRI · VAITARANI FERRY-KEEPER (" + str(l.get("label", "")) + ")", 14, l.get("color", Color("#f5b952")))
		_add_label(str(l.get("line", "")), 18, Color("#fff5e0"), true)
		_add_label("Look clues gathered: %d/6 (3+ bandages the brown sparrow's crooked wing)." % GameState.looks_found.size(), 13, Color("#cfc2aa"))
		var grace_btn := Button.new()
		grace_btn.text = "Toggle Savitri's Grace Assist (-30%% Damage Taken): %s" % ("ON" if GameState.savitri_grace_assist else "OFF")
		grace_btn.pressed.connect(func():
			GameState.savitri_grace_assist = not GameState.savitri_grace_assist
			GameState.emit_signal("state_changed")
			show_hub_station_modal("savitri", false)
		)
		_modal_content.add_child(grace_btn)
	elif station_id == "altar":
		_set_modal_portrait("rudra")
		_add_label("SHATTERED MANI ALTAR · SMRITI ASH: %d" % GameState.smriti_ash, 16, Color("#5ce6ff"))
		_add_upgrade_btn("vitality", "Mani Vitality (+20 Max HP)", 30, 4)
		_add_upgrade_btn("flask_charge", "Second Prana Flask (+1 Charge)", 45, 1)
		_add_upgrade_btn("posture_edge", "Asura-Breaker Posture (+15% Break)", 35, 3)
		_add_upgrade_btn("crit_mantra", "Divya-Drishti Crit (+6% Chance)", 35, 3)
	elif station_id == "forge":
		_set_modal_portrait("lohakara")
		if play_voice:
			_play_ui_audio(_ui_voice, "res://assets/voice/smith_welcome.mp3")
		_add_label("LOHAKARA'S FORGE · WEAPONS, ASPECTS & VRITTI FORMS", 16, Color("#ff8a47"))
		_add_label("1. Choose Weapon & Aspect (3 Weapons × 2 Variants):", 13, Color("#ffd86b"))
		for wid in ["parashu", "khadga", "vajra_shula"]:
			var wspec: Dictionary = GameState.WEAPON_CATALOG[wid]
			var aspects: Dictionary = wspec["aspects"]
			for aid in aspects.keys():
				var asp: Dictionary = aspects[aid]
				var eq: bool = (GameState.active_weapon == wid and GameState.active_aspect == aid)
				var wbtn := Button.new()
				wbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
				var ipath := "res://assets/ui/icon_%s.png" % wid
				if ResourceLoader.exists(ipath):
					wbtn.icon = load(ipath) as Texture2D
					wbtn.custom_minimum_size = Vector2(0, 42)
					wbtn.add_theme_constant_override("icon_max_width", 32)
				wbtn.text = "%s [%s] — %s%s" % [str(wspec["name"]), str(asp["name"]), str(asp["desc"]), "  [EQUIPPED]" if eq else ""]
				var w_copy: String = wid
				var a_copy: String = aid
				wbtn.pressed.connect(func():
					GameState.set_weapon_loadout(w_copy, a_copy)
					_play_ui_audio(_ui_sfx, "res://assets/sfx/sfx_forge_hammer.mp3")
					show_hub_station_modal("forge", false)
				)
				_modal_content.add_child(wbtn)
		_add_label("2. Choose Universal Vritti Form (Reshapes Heavy [RMB]):", 13, Color("#ffd86b"))
		for pair in [
			["smash", "SMASH (Prahara) · Agni Molten Cleave + Heavy Posture Break"],
			["pillar", "PILLAR (Stambha) · Vayu 0.4s 360° Auto-Parry + Cyclone Spire"],
			["thrust", "THRUST (Bheda) · Vajra 5.5m Piercing Lightning Lunge"],
		]:
			var btn := Button.new()
			btn.text = pair[1] + (" [EQUIPPED]" if GameState.active_vritti == pair[0] else "")
			var form_id: String = pair[0]
			btn.pressed.connect(func():
				GameState.set_vritti(form_id)
				GameState.save_progress()
				_play_ui_audio(_ui_sfx, "res://assets/sfx/sfx_forge_hammer.mp3")
				show_hub_station_modal("forge", false)
			)
			_modal_content.add_child(btn)
	elif station_id == "pier":
		_set_modal_portrait("rudra")
		_add_label("DESCENT PIER · DEITY INCENSE & CHATUR-YUGA KARMA PACT", 16, Color("#3ee0a8"))
		_add_label("Burn Incense (Dhoop) to steer which Patron blesses you first:", 13, Color("#ded2bc"))
		for inc in [
			["any", "Unbound Fate (Random First Patron)"],
			["nezha", "Raktabeeja Incense (Agni Blood-Burn First)"],
			["aoguang", "Vritra Incense (Varuna Undertow & Deflect First)"],
			["erlang", "Shumbha-Nishumbha Incense (Indra Lightning First)"],
			["subhuti", "Surpanakha Incense (Vayu Speed & Prana First)"],
		]:
			var ibtn := Button.new()
			ibtn.text = inc[1] + (" [ACTIVE]" if GameState.deity_incense == inc[0] else "")
			var inc_id: String = inc[0]
			ibtn.pressed.connect(func():
				GameState.deity_incense = inc_id
				GameState.save_progress()
				show_hub_station_modal("pier")
			)
			_modal_content.add_child(ibtn)
		if GameState.vrikodara_defeated:
			var pbtn := Button.new()
			pbtn.text = "Karma Pact Difficulty Level: %d (+%d%% Enemy HP — Click to Cycle 0..3)" % [GameState.karma_pact_level, GameState.karma_pact_level * 20]
			pbtn.pressed.connect(func():
				GameState.karma_pact_level = (GameState.karma_pact_level + 1) % 4
				GameState.save_progress()
				show_hub_station_modal("pier")
			)
			_modal_content.add_child(pbtn)
		var launch_btn := Button.new()
		launch_btn.text = "LAUNCH ACT I RUN -> CHARNEL COURTYARD"
		launch_btn.pressed.connect(func():
			close_modal()
			GameState.enter_combat_run()
		)
		_modal_content.add_child(launch_btn)
	elif station_id == "sanjaya":
		_set_modal_portrait("sanjaya")
		_add_label("SANJAYA'S CHRONICLE · THE SEVEN CORRECTIONS", 16, Color("#ffd86b"))
		var corrs: Array = CombatConstants.story_data.get("sanjayaCorrections", [])
		for i in range(corrs.size()):
			var c: Dictionary = corrs[i]
			var unlocked := GameState.sanjaya_corrections_unlocked.has(i) or GameState.shard1_recovered and i == 0
			if unlocked:
				_add_label("%s\n  %s [STRUCK: %s] -> %s" % [
					str(c.get("actLabel", "")), str(c.get("sanjayaContext", "")),
					str(c.get("lieText", "")), str(c.get("truthText", ""))
				], 12, Color("#f5dca0"), true)
			else:
				_add_label("%s — [Locked: recover Mani shards & use LOOK]" % str(c.get("actLabel", "")), 12, Color(0.6, 0.56, 0.52))

	var close_b := Button.new()
	close_b.text = "Step Back"
	close_b.pressed.connect(close_modal)
	_modal_content.add_child(close_b)


func show_shard1_and_ferry1() -> void:
	_clear_modal()
	_set_modal_portrait("savitri")
	_open_modal()
	GameState.shard1_recovered = true
	if not GameState.sanjaya_corrections_unlocked.has(0):
		GameState.sanjaya_corrections_unlocked.append(0)
	var mem: Dictionary = CombatConstants.story_data.get("shard1Memory", {})
	var ferry: Dictionary = CombatConstants.story_data.get("ferry1Script", {})

	_add_label(str(mem.get("title", "SHARD #1 MEMORY")), 14, Color("#ffd86b"))
	_add_label(str(mem.get("visualDescription", "")), 13, Color("#e8dcc4"), true)
	_add_label("SANJAYA CORRECTION I: ~~the fortress of killers~~ -> A CAMP", 13, Color("#ff9e7d"))
	_add_label("\n" + str(ferry.get("title", "FERRY I")) + "\nSAVITRI: " + str(ferry.get("savitriOpening", "")), 14, Color("#f5b952"), true)

	for ch in ferry.get("choices", []):
		var btn := Button.new()
		btn.text = str(ch.get("label", ""))
		var reply := str(ch.get("savitriReply", ""))
		var cid := str(ch.get("id", ""))
		btn.pressed.connect(func():
			GameState.ferry1_choice = cid
			_clear_modal()
			_add_label("SAVITRI:", 15, Color("#f5b952"))
			_add_label(reply, 16, Color("#fff5e0"), true)
			var cont := Button.new()
			cont.text = "View Chronicle & Dock at Savitri's Boat ->"
			cont.pressed.connect(func():
				GameState.smriti_ash += 120
				GameState.save_progress()
				close_modal()
				GameState.trigger_act1_victory_summary()
			)
			_modal_content.add_child(cont)
		)
		_modal_content.add_child(btn)


func _add_upgrade_btn(key: String, title: String, cost: int, max_rank: int) -> void:
	var rank: int = int(GameState.mani_upgrades.get(key, 0))
	var btn := Button.new()
	if rank >= max_rank:
		btn.text = "%s [MAX RANK %d/%d]" % [title, rank, max_rank]
		btn.disabled = true
	else:
		btn.text = "%s (Rank %d/%d) — Cost: %d Smriti" % [title, rank, max_rank, cost]
		btn.disabled = GameState.smriti_ash < cost
		btn.pressed.connect(func():
			if GameState.smriti_ash >= cost:
				GameState.smriti_ash -= cost
				GameState.mani_upgrades[key] = rank + 1
				GameState.start_new_run(true)
				show_hub_station_modal("altar")
		)
	_modal_content.add_child(btn)


func _add_label(txt: String, sz: int, col: Color, wrap: bool = false) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.modulate = col
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_content.add_child(l)
