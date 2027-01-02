class_name OutroCutscene
extends Control
## Dark-Fantasy Anime Animated Victory Outro Cutscene (3 cel-shaded keyframes
## in res://assets/cutscene_outro/, driven by anime_cutscene.gdshader,
## Studio-Trigger golden speedlines, dissolving violet chains, rising vanguard
## spirit motes, and warm morning sunbeams).

signal finished

const SHOTS := [
	{
		"act": 0,
		"tag": "ACT I  •  SHATTERING THE ECLIPSE",
		"col": "ffd166",
		"img": "01_execution_cleave.jpg",
		"dur": 5.8,
		"zoom_from": 1.18, "zoom_to": 1.04,
		"pan_from": Vector2(0.018, -0.012), "pan_to": Vector2(-0.016, 0.010),
		"tilt": 0.014,
		"glow_col": "ffe484",
		"fx": "execution_cleave",
		"text": "Steel sang one final time. The Hollow Sovereign's horned helm split in blinding gold.",
	},
	{
		"act": 1,
		"tag": "ACT II  •  THE VANGUARD AT REST",
		"col": "c78cff",
		"img": "02_vanguard_freed.jpg",
		"dur": 6.4,
		"zoom_from": 1.03, "zoom_to": 1.14,
		"pan_from": Vector2(-0.020, 0.012), "pan_to": Vector2(0.018, -0.014),
		"tilt": 0.0,
		"glow_col": "d9b8ff",
		"fx": "vanguard_ascend",
		"text": "As the violet chains dissolved into sunlight, Bren, Mira, and Captain Veyra bowed in quiet farewell.",
	},
	{
		"act": 2,
		"tag": "EPILOGUE  •  RETURN TO THE DAWN",
		"col": "50d890",
		"img": "03_dawn_return.jpg",
		"dur": 7.0,
		"zoom_from": 1.08, "zoom_to": 1.00,
		"pan_from": Vector2(0.012, 0.012), "pan_to": Vector2(-0.012, -0.012),
		"tilt": 0.0,
		"glow_col": "ffcb6b",
		"fx": "dawn_sunlight",
		"text": "Carrying Warden Kael's lantern and Veyra's crimson ribbon, the lone knight stepped back into the morning sun.",
	},
]

const ART_DIR := "res://assets/cutscene_outro/"

var audio: AudioManager
var _root_margin: MarginContainer
var _root_vbox: VBoxContainer
var _stage_slot: Control
var _frame_panel: PanelContainer
var _stage_wrap: Control
var _art_rect: TextureRect
var _fx_overlay: Control
var _caption_box: PanelContainer
var _caption_style: StyleBoxFlat
var _tag_lbl: Label
var _body_lbl: Label
var _hint_lbl: Label
var _skip_btn: Button
var _dots_box: HBoxContainer
var _frames: Dictionary = {}
var _mat: ShaderMaterial

var _active := false
var _shot_idx := 0
var _t := 0.0
var _total_t := 0.0
var _shake := 0.0
var _flash_a := 0.0
var _chroma := 0.0
var _full_text := ""
var _shown_chars := 0.0
var _input_audio_checked := false

var _particles: Array = []
var _shards: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_load_frames()
	_build_ui()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_apply_responsive_layout()


func _get_viewport_size() -> Vector2:
	if get_viewport() != null:
		var v := get_viewport().get_visible_rect().size
		if v.x > 10.0 and v.y > 10.0:
			return v
	if size.x > 10.0 and size.y > 10.0:
		return size
	return Vector2(1280.0, 800.0)


func _load_frames() -> void:
	for s: Dictionary in SHOTS:
		var fname: String = String(s["img"])
		var path: String = ART_DIR + fname
		if ResourceLoader.exists(path):
			_frames[fname] = load(path)


func play(audio_mgr: AudioManager) -> void:
	audio = audio_mgr
	_active = true
	_input_audio_checked = false
	visible = true
	_apply_responsive_layout()
	if audio != null:
		audio.play_ending_music()
	_start_shot(0)


func stop_and_finish() -> void:
	if not _active:
		return
	_active = false
	visible = false
	finished.emit()


## Jump helper (also used by UI smoke tests)
func jump_to_shot(idx: int, time_offset: float = 0.0) -> void:
	_apply_responsive_layout()
	_start_shot(clampi(idx, 0, SHOTS.size() - 1))
	_t = time_offset
	_total_t += time_offset
	_shown_chars = 999.0
	_body_lbl.text = _full_text
	_layout_stage_frame()
	_update_camera_and_shader()
	_fx_overlay.queue_redraw()


func _start_shot(idx: int) -> void:
	_shot_idx = idx
	_t = 0.0
	_particles.clear()
	_shards.clear()

	var s: Dictionary = SHOTS[idx]
	var fname: String = String(s["img"])
	if _frames.has(fname):
		_art_rect.texture = _frames[fname]

	_tag_lbl.text = String(s["tag"])
	_tag_lbl.add_theme_color_override("font_color", Color.html(String(s["col"])))
	_full_text = String(s["text"])
	_shown_chars = 0.0
	_body_lbl.text = ""
	_rebuild_dots(int(s["act"]))

	if _mat != null:
		_mat.set_shader_parameter("glow_tint", Color.html(String(s["glow_col"])))

	for i in 44:
		_particles.append({
			"x": randf(), "y": randf(),
			"vx": randf_range(-0.03, 0.03),
			"vy": randf_range(-0.11, -0.025),
			"sz": randf_range(1.8, 4.6),
			"ph": randf() * TAU,
		})

	var fx: String = String(s["fx"])
	match fx:
		"execution_cleave":
			_shake = 20.0
			_flash_a = 0.90
			_chroma = 0.020
			if _mat != null:
				_mat.set_shader_parameter("flash_tint", Color("fff4c2"))
			for i in 26:
				var ang := randf() * TAU
				var spd := randf_range(0.14, 0.44)
				_shards.append({
					"x": 0.5, "y": 0.46,
					"vx": cos(ang) * spd, "vy": sin(ang) * spd,
					"rot": randf() * TAU, "vrot": randf_range(-6.0, 6.0),
					"sz": randf_range(6.0, 16.0),
					"gold": i % 2 == 0,
				})
		"vanguard_ascend":
			_shake = 4.0
			_flash_a = 0.35
			_chroma = 0.004
			if _mat != null:
				_mat.set_shader_parameter("flash_tint", Color("efe2ff"))
		"dawn_sunlight":
			_shake = 0.0
			_flash_a = 0.42
			_chroma = 0.0
			if _mat != null:
				_mat.set_shader_parameter("flash_tint", Color("fff2c6"))
	_update_camera_and_shader()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("06040b")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_root_margin = MarginContainer.new()
	_root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_margin.clip_contents = true
	_root_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_margin)

	_root_vbox = VBoxContainer.new()
	_root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_vbox.add_theme_constant_override("separation", 14)
	_root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_margin.add_child(_root_vbox)

	_stage_slot = Control.new()
	_stage_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_slot.clip_contents = true
	_stage_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_slot.resized.connect(_layout_stage_frame)
	_root_vbox.add_child(_stage_slot)

	_frame_panel = PanelContainer.new()
	_frame_panel.clip_contents = true
	_frame_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color("090612")
	st.border_color = Color("f5c542", 0.72)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	_frame_panel.add_theme_stylebox_override("panel", st)
	_stage_slot.add_child(_frame_panel)

	_stage_wrap = Control.new()
	_stage_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_wrap.clip_contents = true
	_stage_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_panel.add_child(_stage_wrap)

	_art_rect = TextureRect.new()
	_art_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://shaders/anime_cutscene.gdshader"):
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/anime_cutscene.gdshader")
		_art_rect.material = _mat
	_stage_wrap.add_child(_art_rect)

	_fx_overlay = Control.new()
	_fx_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_overlay.clip_contents = true
	_fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_overlay.draw.connect(_draw_fx)
	_stage_wrap.add_child(_fx_overlay)

	# Subtitle / Dialogue panel
	_caption_box = PanelContainer.new()
	_caption_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_caption_box.size_flags_vertical = Control.SIZE_SHRINK_END
	_caption_box.custom_minimum_size = Vector2.ZERO
	_caption_box.clip_contents = true
	_caption_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_style = StyleBoxFlat.new()
	_caption_style.bg_color = Color("150f22", 0.96)
	_caption_style.border_color = Color("d9a441", 0.75)
	_caption_style.set_border_width_all(2)
	_caption_style.set_corner_radius_all(10)
	_caption_style.content_margin_left = 20
	_caption_style.content_margin_right = 20
	_caption_style.content_margin_top = 12
	_caption_style.content_margin_bottom = 12
	_caption_box.add_theme_stylebox_override("panel", _caption_style)
	_root_vbox.add_child(_caption_box)

	var bv := VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_theme_constant_override("separation", 6)
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_box.add_child(bv)

	var top := HBoxContainer.new()
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_child(top)

	_tag_lbl = Label.new()
	_tag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tag_lbl.custom_minimum_size = Vector2(10, 0)
	_tag_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tag_lbl.add_theme_font_size_override("font_size", 14)
	_tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_tag_lbl)

	_dots_box = HBoxContainer.new()
	_dots_box.size_flags_horizontal = Control.SIZE_SHRINK_END
	_dots_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dots_box.add_theme_constant_override("separation", 6)
	_dots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_dots_box)

	_body_lbl = Label.new()
	_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_lbl.custom_minimum_size = Vector2(10, 54)
	_body_lbl.add_theme_font_size_override("font_size", 21)
	_body_lbl.add_theme_color_override("font_color", Color("f4f1ea"))
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_child(_body_lbl)

	var bot := HBoxContainer.new()
	bot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot.add_theme_constant_override("separation", 8)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_child(bot)

	_hint_lbl = Label.new()
	_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_lbl.custom_minimum_size = Vector2(10, 0)
	_hint_lbl.clip_text = true
	_hint_lbl.text = "Click or [Space] to continue  •  [Esc] Skip"
	_hint_lbl.add_theme_font_size_override("font_size", 13)
	_hint_lbl.add_theme_color_override("font_color", Color("9a91ab"))
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot.add_child(_hint_lbl)

	_skip_btn = Button.new()
	_skip_btn.text = "Skip Outro [Esc]"
	_skip_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_skip_btn.add_theme_font_size_override("font_size", 13)
	_skip_btn.pressed.connect(stop_and_finish)
	bot.add_child(_skip_btn)


func _apply_responsive_layout() -> void:
	if _root_margin == null or _root_vbox == null or _caption_box == null:
		return
	var vp := _get_viewport_size()
	var vw := vp.x
	var is_narrow := vw < 720.0
	var is_mobile_footer := vw < 600.0
	var is_compact := vw < 500.0

	var pad := 12 if is_narrow else 28
	for side: String in ["left", "right", "top", "bottom"]:
		_root_margin.add_theme_constant_override("margin_" + side, pad)
	_root_vbox.add_theme_constant_override("separation", 10 if is_narrow else 14)

	if _caption_style != null:
		var hpad := 12 if is_mobile_footer else 20
		var vpad := 10 if is_mobile_footer else 12
		_caption_style.content_margin_left = hpad
		_caption_style.content_margin_right = hpad
		_caption_style.content_margin_top = vpad
		_caption_style.content_margin_bottom = vpad

	if _tag_lbl != null:
		var tag_fs := 12 if is_compact else (13 if is_narrow else 14)
		_tag_lbl.add_theme_font_size_override("font_size", tag_fs)

	if _body_lbl != null:
		var body_fs := 15 if is_compact else (18 if is_narrow else 21)
		var body_min_h := 88.0 if is_compact else (68.0 if is_narrow else 54.0)
		_body_lbl.add_theme_font_size_override("font_size", body_fs)
		_body_lbl.custom_minimum_size = Vector2(10, body_min_h)

	if _hint_lbl != null:
		if is_mobile_footer:
			_hint_lbl.text = "Tap to continue"
			_hint_lbl.add_theme_font_size_override("font_size", 12)
		else:
			_hint_lbl.text = "Click or [Space] to continue  •  [Esc] Skip"
			_hint_lbl.add_theme_font_size_override("font_size", 13)

	if _skip_btn != null:
		if is_mobile_footer:
			_skip_btn.text = "Skip"
			_skip_btn.custom_minimum_size = Vector2(68, 32)
			_skip_btn.add_theme_font_size_override("font_size", 12)
		else:
			_skip_btn.text = "Skip Outro [Esc]"
			_skip_btn.custom_minimum_size = Vector2(0, 32)
			_skip_btn.add_theme_font_size_override("font_size", 13)

	if _dots_box != null:
		_dots_box.add_theme_constant_override("separation", 4 if is_mobile_footer else 6)
		var cur_act := int(SHOTS[clampi(_shot_idx, 0, SHOTS.size() - 1)]["act"])
		_rebuild_dots(cur_act)

	_layout_stage_frame()
	call_deferred("_layout_stage_frame")


func _layout_stage_frame() -> void:
	if _stage_slot == null or _frame_panel == null:
		return
	var vp := _get_viewport_size()
	var slot_sz := _stage_slot.size
	if slot_sz.x < 10.0 or slot_sz.y < 10.0:
		return
	var is_portrait_or_narrow := vp.x < vp.y or vp.x < 720.0
	if is_portrait_or_narrow:
		var max_w := slot_sz.x
		var max_h := minf(slot_sz.y, vp.y * 0.56)
		var fw := max_w
		var fh := maxf(16.0, fw - 4.0) * 9.0 / 16.0 + 4.0
		if fh > max_h:
			fh = max_h
			fw = minf(max_w, maxf(16.0, fh - 4.0) * 16.0 / 9.0 + 4.0)
		elif fh < 180.0 and max_h >= 180.0:
			fh = 180.0
		var pos := Vector2((slot_sz.x - fw) * 0.5, (slot_sz.y - fh) * 0.5)
		_frame_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_frame_panel.position = pos
		_frame_panel.size = Vector2(fw, fh)
		if _art_rect != null:
			_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	else:
		_frame_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_frame_panel.position = Vector2.ZERO
		_frame_panel.size = slot_sz
		if _art_rect != null:
			_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_update_camera_and_shader()
	if _fx_overlay != null:
		_fx_overlay.queue_redraw()


func _rebuild_dots(act_idx: int) -> void:
	if _dots_box == null:
		return
	for c in _dots_box.get_children():
		c.queue_free()
	var compact_pips := _get_viewport_size().x < 600.0
	var active_w := 14.0 if compact_pips else 22.0
	var idle_w := 6.0 if compact_pips else 10.0
	for i in SHOTS.size():
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(active_w if i == act_idx else idle_w, 6)
		r.color = Color("f5c542") if i == act_idx else Color("4a3d66")
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dots_box.add_child(r)


func _process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	_total_t += delta
	_shake = maxf(0.0, _shake - delta * 24.0)
	_flash_a = maxf(0.0, _flash_a - delta * 1.6)
	_chroma = maxf(0.0, _chroma - delta * 0.040)

	var prev := int(_shown_chars)
	_shown_chars = minf(float(_full_text.length()), _shown_chars + delta * 52.0)
	var cur := int(_shown_chars)
	if cur != prev:
		_body_lbl.text = _full_text.substr(0, cur)
		if audio != null and cur % 4 == 0 and cur < _full_text.length():
			audio.play_sfx("sfx_typewriter_tick", randf_range(0.95, 1.12), -14.0)

	for p in _particles:
		p["x"] = fposmod(float(p["x"]) + (float(p["vx"]) + sin(_total_t * 2.2 + float(p["ph"])) * 0.015) * delta, 1.0)
		p["y"] = fposmod(float(p["y"]) + float(p["vy"]) * delta, 1.0)
	for sh in _shards:
		sh["x"] = float(sh["x"]) + float(sh["vx"]) * delta
		sh["y"] = float(sh["y"]) + float(sh["vy"]) * delta
		sh["vx"] = float(sh["vx"]) * (1.0 - minf(0.8, delta * 0.9))
		sh["vy"] = float(sh["vy"]) * (1.0 - minf(0.8, delta * 0.9)) + 0.14 * delta
		sh["rot"] = float(sh["rot"]) + float(sh["vrot"]) * delta

	_update_camera_and_shader()
	_fx_overlay.queue_redraw()

	if _t >= float(SHOTS[_shot_idx]["dur"]):
		_advance()


func _update_camera_and_shader() -> void:
	if _art_rect == null or _stage_wrap == null:
		return
	var s: Dictionary = SHOTS[_shot_idx]
	var k := clampf(_t / maxf(0.1, float(s["dur"])), 0.0, 1.0)
	var ease_k := k * k * (3.0 - 2.0 * k)
	var vp := _get_viewport_size()
	var is_portrait_or_narrow := vp.x < vp.y or vp.x < 720.0
	var raw_zoom := lerpf(float(s["zoom_from"]), float(s["zoom_to"]), ease_k)
	var zoom := lerpf(1.0, raw_zoom, 0.35) if is_portrait_or_narrow else raw_zoom
	var tilt := float(s["tilt"])
	if is_portrait_or_narrow and absf(tilt) > 0.001:
		zoom = maxf(zoom, 1.025)
	var pan: Vector2 = (s["pan_from"] as Vector2).lerp(s["pan_to"] as Vector2, ease_k)
	if is_portrait_or_narrow:
		var max_pan := maxf(0.0, (zoom - 1.0) * 0.42)
		pan = Vector2(clampf(pan.x * 0.4, -max_pan, max_pan), clampf(pan.y * 0.4, -max_pan, max_pan))
	var sz := _stage_wrap.size
	if sz.x > 10.0 and sz.y > 10.0:
		_art_rect.pivot_offset = sz * 0.5
		_art_rect.scale = Vector2(zoom, zoom)
		var tilt_scale := 0.45 if is_portrait_or_narrow else 1.0
		_art_rect.rotation = tilt * tilt_scale * (1.0 - ease_k * 0.6)
		var shake_scale := clampf(sz.x / 960.0, 0.35, 1.0)
		var sh_mag := _shake * shake_scale
		var sh := Vector2(randf_range(-sh_mag, sh_mag), randf_range(-sh_mag, sh_mag)) if sh_mag > 0.2 else Vector2.ZERO
		_art_rect.position = pan * sz + sh

	if _mat != null:
		_mat.set_shader_parameter("time_sec", _total_t)
		_mat.set_shader_parameter("chroma_shift", _chroma)
		_mat.set_shader_parameter("impact_flash", _flash_a)
		_mat.set_shader_parameter("glow_pulse", 0.55 + 0.45 * sin(_total_t * 4.2))


func _draw_fx() -> void:
	var sz := _fx_overlay.size
	if sz.x < 10.0 or sz.y < 10.0:
		return
	var fx: String = String(SHOTS[_shot_idx]["fx"])
	var fx_scale := clampf(sz.x / 960.0, 0.45, 1.15)

	# 1. Floating spirit motes / sunlit dust / golden sparks
	var pcol := Color("ffe680", 0.85)
	if fx == "vanguard_ascend":
		pcol = Color("d8b8ff", 0.72)
	elif fx == "dawn_sunlight":
		pcol = Color("fff0b5", 0.62)
	for p in _particles:
		var pt := Vector2(float(p["x"]) * sz.x, float(p["y"]) * sz.y)
		var r := float(p["sz"]) * fx_scale * (0.8 + 0.3 * sin(_total_t * 5.0 + float(p["ph"])))
		_fx_overlay.draw_circle(pt, r * 2.2, Color(pcol.r, pcol.g, pcol.b, pcol.a * 0.24))
		_fx_overlay.draw_circle(pt, r, pcol)

	# 2. Act I — Golden Studio-Trigger radial speedlines + shattering Sovereign shards!
	if fx == "execution_cleave":
		var cx := sz.x * 0.50
		var cy := sz.y * 0.46
		var alpha := clampf(0.45 - _t * 0.06, 0.12, 0.45) * (0.85 + 0.15 * sin(_total_t * 24.0))
		for i in 30:
			var ang := float(i) * (TAU / 30.0) + sin(float(i) * 2.7 + _total_t * 3.0) * 0.03
			var inner := sz.x * (0.26 + 0.08 * fmod(float(i) * 0.41, 1.0))
			var outer := sz.x * 0.74
			var p1 := Vector2(cx, cy) + Vector2(cos(ang), sin(ang)) * inner
			var p2 := Vector2(cx, cy) + Vector2(cos(ang), sin(ang)) * outer
			_fx_overlay.draw_line(p1, p2, Color("ffe89a", alpha), (2.4 if i % 3 == 0 else 1.2) * fx_scale)
		var shard_fade := clampf(1.2 - _t * 0.25, 0.0, 1.0)
		for sh in _shards:
			var sp := Vector2(float(sh["x"]) * sz.x, float(sh["y"]) * sz.y)
			var sr := float(sh["sz"]) * fx_scale
			var rot := float(sh["rot"])
			var poly := PackedVector2Array()
			for v in 4:
				var a := rot + float(v) * TAU / 4.0
				var rad := sr * (1.3 if v % 2 == 0 else 0.55)
				poly.append(sp + Vector2(cos(a), sin(a)) * rad)
			var scol := Color("ffd166", 0.85 * shard_fade) if bool(sh["gold"]) else Color("b86eff", 0.85 * shard_fade)
			_fx_overlay.draw_colored_polygon(poly, scol)

	# 3. Act II — Warm ascending spirit rays as the Vanguard fades in peace
	if fx == "vanguard_ascend":
		var glow_a := 0.09 + 0.04 * sin(_total_t * 3.0)
		var top_hw := 28.0 * fx_scale
		var bot_hw := 74.0 * fx_scale
		for i in 5:
			var rx := sz.x * (0.16 + float(i) * 0.17)
			var poly := PackedVector2Array([
				Vector2(rx - top_hw, 0.0), Vector2(rx + top_hw, 0.0),
				Vector2(rx + bot_hw, sz.y), Vector2(rx - bot_hw, sz.y),
			])
			_fx_overlay.draw_colored_polygon(poly, Color("fff3c4", glow_a))

	# 4. Epilogue — Warm morning dawn sun-halo & smooth golden fade-out at end
	if fx == "dawn_sunlight":
		var sun_pos := Vector2(sz.x * 0.52, sz.y * 0.24)
		var halo := 1.0 + 0.08 * sin(_total_t * 3.2)
		_fx_overlay.draw_circle(sun_pos, sz.x * 0.22 * halo, Color("ffd97d", 0.11))
		_fx_overlay.draw_circle(sun_pos, sz.x * 0.11 * halo, Color("fff5cc", 0.16))
		var dur := float(SHOTS[_shot_idx]["dur"])
		if _t > dur - 1.3:
			var fade := clampf((_t - (dur - 1.3)) / 1.3, 0.0, 1.0)
			_fx_overlay.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.96, 0.84, fade * 0.72))

	# Cinematic anime letterbox bars
	var bar_h := clampf(sz.y * 0.028, 4.0, 14.0)
	_fx_overlay.draw_rect(Rect2(0, 0, sz.x, bar_h), Color(0, 0, 0, 0.72))
	_fx_overlay.draw_rect(Rect2(0, sz.y - bar_h, sz.x, bar_h), Color(0, 0, 0, 0.72))


func _advance() -> void:
	if _shot_idx + 1 < SHOTS.size():
		_start_shot(_shot_idx + 1)
	else:
		stop_and_finish()


func _ensure_bgm_unlocked() -> void:
	if not _input_audio_checked and audio != null:
		_input_audio_checked = true
		audio.play_ending_music()


func _gui_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_ensure_bgm_unlocked()
		if _shown_chars < float(_full_text.length()) - 1.0:
			_shown_chars = float(_full_text.length())
			_body_lbl.text = _full_text
		else:
			_advance()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_ensure_bgm_unlocked()
		if event.keycode == KEY_ESCAPE:
			stop_and_finish()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			if _shown_chars < float(_full_text.length()) - 1.0:
				_shown_chars = float(_full_text.length())
				_body_lbl.text = _full_text
			else:
				_advance()
			get_viewport().set_input_as_handled()
