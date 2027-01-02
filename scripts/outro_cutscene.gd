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
var _stage_wrap: Control
var _art_rect: TextureRect
var _fx_overlay: Control
var _tag_lbl: Label
var _body_lbl: Label
var _hint_lbl: Label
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
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_load_frames()
	_build_ui()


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
	_start_shot(clampi(idx, 0, SHOTS.size() - 1))
	_t = time_offset
	_total_t += time_offset
	_shown_chars = 999.0
	_body_lbl.text = _full_text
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
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 32
	vbox.offset_right = -32
	vbox.offset_top = 20
	vbox.offset_bottom = -20
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)

	var frame_panel := PanelContainer.new()
	frame_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color("090612")
	st.border_color = Color("f5c542", 0.72)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	frame_panel.add_theme_stylebox_override("panel", st)
	vbox.add_child(frame_panel)

	_stage_wrap = Control.new()
	_stage_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_wrap.clip_contents = true
	frame_panel.add_child(_stage_wrap)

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
	_fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_overlay.draw.connect(_draw_fx)
	_stage_wrap.add_child(_fx_overlay)

	# Subtitle / Dialogue panel
	var box := PanelContainer.new()
	var bst := StyleBoxFlat.new()
	bst.bg_color = Color("150f22", 0.96)
	bst.border_color = Color("d9a441", 0.75)
	bst.set_border_width_all(2)
	bst.set_corner_radius_all(10)
	bst.content_margin_left = 20
	bst.content_margin_right = 20
	bst.content_margin_top = 12
	bst.content_margin_bottom = 12
	box.add_theme_stylebox_override("panel", bst)
	vbox.add_child(box)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	box.add_child(bv)

	var top := HBoxContainer.new()
	bv.add_child(top)
	_tag_lbl = Label.new()
	_tag_lbl.add_theme_font_size_override("font_size", 14)
	top.add_child(_tag_lbl)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_dots_box = HBoxContainer.new()
	_dots_box.add_theme_constant_override("separation", 6)
	top.add_child(_dots_box)

	_body_lbl = Label.new()
	_body_lbl.add_theme_font_size_override("font_size", 19)
	_body_lbl.add_theme_color_override("font_color", Color("f4f1ea"))
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.custom_minimum_size = Vector2(0, 52)
	bv.add_child(_body_lbl)

	var bot := HBoxContainer.new()
	bv.add_child(bot)
	_hint_lbl = Label.new()
	_hint_lbl.text = "Click or [Space] to continue  •  [Esc] Skip"
	_hint_lbl.add_theme_font_size_override("font_size", 13)
	_hint_lbl.add_theme_color_override("font_color", Color("9a91ab"))
	bot.add_child(_hint_lbl)

	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot.add_child(sp2)

	var skip := Button.new()
	skip.text = "Skip Outro [Esc]"
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_font_size_override("font_size", 13)
	skip.pressed.connect(stop_and_finish)
	bot.add_child(skip)


func _rebuild_dots(act_idx: int) -> void:
	for c in _dots_box.get_children():
		c.queue_free()
	for i in SHOTS.size():
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(28 if i == act_idx else 10, 6)
		r.color = Color("f5c542") if i == act_idx else Color("4a3d66")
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
	var s: Dictionary = SHOTS[_shot_idx]
	var k := clampf(_t / maxf(0.1, float(s["dur"])), 0.0, 1.0)
	var ease_k := k * k * (3.0 - 2.0 * k)
	var zoom := lerpf(float(s["zoom_from"]), float(s["zoom_to"]), ease_k)
	var pan: Vector2 = (s["pan_from"] as Vector2).lerp(s["pan_to"] as Vector2, ease_k)
	var sz := _stage_wrap.size
	if sz.x > 10.0 and sz.y > 10.0:
		_art_rect.pivot_offset = sz * 0.5
		_art_rect.scale = Vector2(zoom, zoom)
		_art_rect.rotation = float(s["tilt"]) * (1.0 - ease_k * 0.6)
		var sh := Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)) if _shake > 0.2 else Vector2.ZERO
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

	# 1. Floating spirit motes / sunlit dust / golden sparks
	var pcol := Color("ffe680", 0.85)
	if fx == "vanguard_ascend":
		pcol = Color("d8b8ff", 0.72)
	elif fx == "dawn_sunlight":
		pcol = Color("fff0b5", 0.62)
	for p in _particles:
		var pt := Vector2(float(p["x"]) * sz.x, float(p["y"]) * sz.y)
		var r := float(p["sz"]) * (0.8 + 0.3 * sin(_total_t * 5.0 + float(p["ph"])))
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
			_fx_overlay.draw_line(p1, p2, Color("ffe89a", alpha), 2.4 if i % 3 == 0 else 1.2)
		var shard_fade := clampf(1.2 - _t * 0.25, 0.0, 1.0)
		for sh in _shards:
			var sp := Vector2(float(sh["x"]) * sz.x, float(sh["y"]) * sz.y)
			var sr := float(sh["sz"])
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
		for i in 5:
			var rx := sz.x * (0.16 + float(i) * 0.17)
			var poly := PackedVector2Array([
				Vector2(rx - 28.0, 0.0), Vector2(rx + 28.0, 0.0),
				Vector2(rx + 74.0, sz.y), Vector2(rx - 74.0, sz.y),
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
	_fx_overlay.draw_rect(Rect2(0, 0, sz.x, 16), Color(0, 0, 0, 0.72))
	_fx_overlay.draw_rect(Rect2(0, sz.y - 16, sz.x, 16), Color(0, 0, 0, 0.72))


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
