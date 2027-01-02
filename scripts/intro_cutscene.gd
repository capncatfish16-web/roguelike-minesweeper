class_name IntroCutscene
extends Control
## Dark-Fantasy Anime Animated Intro Cutscene (6 cel-shaded sakuga keyframes
## across 4 story acts, driven by GPU heatwave/cel-bloom/chroma shader,
## multi-beat sakuga impact cuts, Studio-Trigger radial anime speedlines,
## dynamic camera dolly/zoom/tilt, live branching violet lightning, falling
## rubble, glowing lantern/ember particles, and heartbeat eyelid blackout).

signal finished

const SHOTS := [
	{
		"act": 0,
		"tag": "ACT I  •  THE IRONCLAD VANGUARD",
		"col": "f5c542",
		"img": "01_vanguard_march.jpg",
		"dur": 6.2,
		"zoom_from": 1.04, "zoom_to": 1.16,
		"pan_from": Vector2(-0.025, 0.0), "pan_to": Vector2(0.028, -0.012),
		"tilt": 0.0,
		"glow_col": "ffbe55",
		"fx": "embers",
		"text": "Four of us marched down the Amethyst Steps — Aldric, Mira, Bren, and Captain Veyra. One sworn contract: end the Crystal Wyrm sleeping beneath the keep.",
	},
	{
		"act": 1,
		"tag": "ACT II  •  THE FINAL BLOW",
		"col": "ff9e42",
		"img": "02_wyrm_leap.jpg",
		"dur": 3.4,
		"zoom_from": 1.03, "zoom_to": 1.15,
		"pan_from": Vector2(-0.02, 0.01), "pan_to": Vector2(0.02, -0.015),
		"tilt": -0.012,
		"glow_col": "ffb84d",
		"fx": "battle_sparks",
		"text": "Hours of blood and shattered amethyst. Vaelkor finally buckled to its knees — I leaped forward, greatsword blazing to finish the subjugation...",
	},
	{
		"act": 1,
		"tag": "ACT II  •  SHATTERING THE SCALES!",
		"col": "ffd166",
		"img": "03_wyrm_slash_impact.jpg",
		"dur": 3.2,
		"zoom_from": 1.22, "zoom_to": 1.06,
		"pan_from": Vector2(0.015, -0.01), "pan_to": Vector2(-0.01, 0.01),
		"tilt": 0.016,
		"glow_col": "ffe07a",
		"fx": "slash_impact",
		"text": "Steel met crystal in a blinding roar of fire and amethyst — victory was half a heartbeat away!",
	},
	{
		"act": 2,
		"tag": "ACT III  •  THE UNKNOWN THIRD PARTY",
		"col": "c78cff",
		"img": "04_sovereign_descent.jpg",
		"dur": 4.2,
		"zoom_from": 1.14, "zoom_to": 1.04,
		"pan_from": Vector2(0.0, -0.03), "pan_to": Vector2(0.0, 0.015),
		"tilt": 0.0,
		"glow_col": "b86eff",
		"fx": "ambush_storm",
		"text": "Then violet lightning tore the cathedral roof apart. Something had waited in the dark for us to break the beast...",
	},
	{
		"act": 2,
		"tag": "ACT III  •  THE HOLLOW SOVEREIGN",
		"col": "e0a8ff",
		"img": "05_sovereign_eyes_closeup.jpg",
		"dur": 4.8,
		"zoom_from": 1.04, "zoom_to": 1.20,
		"pan_from": Vector2(0.0, 0.01), "pan_to": Vector2(0.0, -0.018),
		"tilt": 0.0,
		"glow_col": "d9a6ff",
		"fx": "sovereign_blackout",
		"text": "As darkness swallowed my eyes and my heartbeat slowed... I caught one last glimpse of its glowing eyes reaching over us.",
	},
	{
		"act": 3,
		"tag": "ACT IV  •  AWAKENING ALONE",
		"col": "50d890",
		"img": "06_crypt_awakening.jpg",
		"dur": 6.4,
		"zoom_from": 1.12, "zoom_to": 1.02,
		"pan_from": Vector2(0.015, -0.01), "pan_to": Vector2(-0.015, 0.01),
		"tilt": 0.0,
		"glow_col": "ffba52",
		"fx": "awakening",
		"text": "I woke in silence. The Wyrm was gone. My company was gone. Only a lone lantern, a crimson ribbon, a chalk arrow... and flagstones rigged with iron mines.",
	},
]

const ART_DIR := "res://assets/cutscene_anime/"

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
var _hb1_done := false
var _hb2_done := false
var _input_audio_checked := false

var _particles: Array = []
var _bolts: Array = []
var _debris: Array = []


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
		audio.play_cutscene_music(true)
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
	_hb1_done = false
	_hb2_done = false
	_particles.clear()
	_bolts.clear()
	_debris.clear()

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

	for i in 48:
		_particles.append({
			"x": randf(), "y": randf(),
			"vx": randf_range(-0.04, 0.04),
			"vy": randf_range(-0.10, -0.02),
			"sz": randf_range(1.8, 4.4),
			"ph": randf() * TAU,
		})

	var fx: String = String(s["fx"])
	match fx:
		"slash_impact":
			_shake = 22.0
			_flash_a = 0.92
			_chroma = 0.022
			if _mat != null:
				_mat.set_shader_parameter("flash_tint", Color("fff4c2"))
			if audio != null:
				audio.play_sfx("sfx_cinder_burst", 0.92, -1.0)
				audio.play_sfx("sfx_bone_crack", 0.85, -1.0)
		"ambush_storm":
			_shake = 24.0
			_flash_a = 0.95
			_chroma = 0.024
			if _mat != null:
				_mat.set_shader_parameter("flash_tint", Color("dcb8ff"))
			if audio != null:
				audio.play_sfx("sfx_cutscene_ambush", 1.0, 0.0)
			_seed_debris()
			_regen_bolts()
		"sovereign_blackout":
			_shake = 10.0
			_flash_a = 0.50
			_chroma = 0.012
			if _mat != null:
				_mat.set_shader_parameter("flash_tint", Color("cba0ff"))
			_regen_bolts()
		_:
			_flash_a = 0.18
			_chroma = 0.0
	_update_camera_and_shader()


func _seed_debris() -> void:
	for i in 24:
		_debris.append({
			"x": randf_range(0.08, 0.92), "y": randf_range(-0.15, 0.35),
			"vx": randf_range(-0.12, 0.12), "vy": randf_range(0.14, 0.38),
			"rot": randf() * TAU, "vrot": randf_range(-5.0, 5.0),
			"sz": randf_range(6.0, 16.0),
		})


func _regen_bolts() -> void:
	_bolts.clear()
	for b in 3:
		var pts: Array[Vector2] = []
		var x := randf_range(0.18, 0.82)
		var y := 0.0
		pts.append(Vector2(x, y))
		for seg in 7:
			x += randf_range(-0.09, 0.09)
			y += randf_range(0.08, 0.14)
			pts.append(Vector2(clampf(x, 0.05, 0.95), minf(y, 0.88)))
		_bolts.append(pts)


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
	st.border_color = Color("f5c542", 0.60)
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
	bst.border_color = Color("4b3c6e")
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
	skip.text = "Skip Intro [Esc]"
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_font_size_override("font_size", 13)
	skip.pressed.connect(stop_and_finish)
	bot.add_child(skip)


func _rebuild_dots(act_idx: int) -> void:
	for c in _dots_box.get_children():
		c.queue_free()
	for i in 4:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(28 if i == act_idx else 10, 6)
		r.color = Color("f5c542") if i == act_idx else Color("4a3d66")
		_dots_box.add_child(r)


func _process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	_total_t += delta
	_shake = maxf(0.0, _shake - delta * 26.0)
	_flash_a = maxf(0.0, _flash_a - delta * 1.9)
	_chroma = maxf(0.0, _chroma - delta * 0.045)

	var prev := int(_shown_chars)
	_shown_chars = minf(float(_full_text.length()), _shown_chars + delta * 56.0)
	var cur := int(_shown_chars)
	if cur != prev:
		_body_lbl.text = _full_text.substr(0, cur)
		if audio != null and cur % 4 == 0 and cur < _full_text.length():
			audio.play_sfx("sfx_typewriter_tick", randf_range(0.95, 1.12), -14.0)

	for p in _particles:
		p["x"] = fposmod(float(p["x"]) + (float(p["vx"]) + sin(_total_t * 2.4 + float(p["ph"])) * 0.015) * delta, 1.0)
		p["y"] = fposmod(float(p["y"]) + float(p["vy"]) * delta, 1.0)
	for d in _debris:
		d["vy"] = float(d["vy"]) + 0.55 * delta
		d["x"] = float(d["x"]) + float(d["vx"]) * delta
		d["y"] = float(d["y"]) + float(d["vy"]) * delta
		d["rot"] = float(d["rot"]) + float(d["vrot"]) * delta

	var fx: String = String(SHOTS[_shot_idx]["fx"])
	if (fx == "ambush_storm" or fx == "sovereign_blackout") and int(_t * 8.0) != int((_t - delta) * 8.0):
		_regen_bolts()
	if fx == "sovereign_blackout":
		if _t > 1.6 and not _hb1_done:
			_hb1_done = true
			_shake = 6.0
			if audio != null:
				audio.play_sfx("sfx_cutscene_heartbeat", 1.0, -1.0)
		if _t > 3.1 and not _hb2_done:
			_hb2_done = true
			_shake = 5.0
			if audio != null:
				audio.play_sfx("sfx_cutscene_heartbeat", 0.85, -1.5)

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
		_art_rect.rotation = float(s["tilt"]) * (1.0 - ease_k * 0.5)
		var sh := Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)) if _shake > 0.2 else Vector2.ZERO
		_art_rect.position = pan * sz + sh

	if _mat != null:
		_mat.set_shader_parameter("time_sec", _total_t)
		_mat.set_shader_parameter("chroma_shift", _chroma)
		_mat.set_shader_parameter("impact_flash", _flash_a)
		_mat.set_shader_parameter("glow_pulse", 0.55 + 0.45 * sin(_total_t * 5.2))


func _draw_fx() -> void:
	var sz := _fx_overlay.size
	if sz.x < 10.0 or sz.y < 10.0:
		return
	var fx: String = String(SHOTS[_shot_idx]["fx"])

	# 1. Floating anime particles (torch embers / violet sparks / dust motes)
	var pcol := Color("ffbe55", 0.72)
	if fx == "battle_sparks":
		pcol = Color("80f0ff", 0.75)
	elif fx == "slash_impact":
		pcol = Color("ffe680", 0.90)
	elif fx == "ambush_storm" or fx == "sovereign_blackout":
		pcol = Color("dca8ff", 0.78)
	elif fx == "awakening":
		pcol = Color("ffe3a6", 0.42)
	for p in _particles:
		var pt := Vector2(float(p["x"]) * sz.x, float(p["y"]) * sz.y)
		var r := float(p["sz"]) * (0.8 + 0.3 * sin(_total_t * 6.0 + float(p["ph"])))
		_fx_overlay.draw_circle(pt, r * 2.1, Color(pcol.r, pcol.g, pcol.b, pcol.a * 0.24))
		_fx_overlay.draw_circle(pt, r, pcol)

	# 2. Studio-Trigger radial anime speedlines during Act II clash & slash impact!
	if fx == "slash_impact" or fx == "battle_sparks":
		var cx := sz.x * 0.52
		var cy := sz.y * 0.48
		var alpha := (0.45 if fx == "slash_impact" else 0.16) * (0.8 + 0.2 * sin(_total_t * 28.0))
		for i in 32:
			var ang := float(i) * (TAU / 32.0) + sin(float(i) * 3.1 + _total_t * 4.0) * 0.04
			var inner := sz.x * (0.28 + 0.08 * fmod(float(i) * 0.37, 1.0))
			var outer := sz.x * 0.72
			var p1 := Vector2(cx, cy) + Vector2(cos(ang), sin(ang)) * inner
			var p2 := Vector2(cx, cy) + Vector2(cos(ang), sin(ang)) * outer
			_fx_overlay.draw_line(p1, p2, Color("fff0b8", alpha), 2.5 if i % 3 == 0 else 1.2)

	# 3. Live crackling anime violet lightning + falling stone debris in Act III!
	if fx == "ambush_storm" or fx == "sovereign_blackout":
		for pts in _bolts:
			var arr := PackedVector2Array()
			for pt in pts:
				arr.append(Vector2(pt.x * sz.x, pt.y * sz.y))
			if arr.size() >= 2:
				_fx_overlay.draw_polyline(arr, Color("a84cff", 0.34), 10.0)
				_fx_overlay.draw_polyline(arr, Color("eccfff", 0.85), 3.2)
				_fx_overlay.draw_polyline(arr, Color("ffffff", 0.95), 1.4)
		for d in _debris:
			var dp := Vector2(float(d["x"]) * sz.x, float(d["y"]) * sz.y)
			var r := float(d["sz"])
			var rot := float(d["rot"])
			var poly := PackedVector2Array()
			for v in 5:
				var a := rot + float(v) * TAU / 5.0
				poly.append(dp + Vector2(cos(a), sin(a)) * r)
			_fx_overlay.draw_colored_polygon(poly, Color("1a1129", 0.92))
			_fx_overlay.draw_polyline(poly, Color("a57ce0", 0.65), 1.5)

	# 4. Act III Close-Up Heartbeat Eyelid Blackout!
	if fx == "sovereign_blackout" and _t > 1.4:
		var blink := clampf((_t - 1.4) / 3.0, 0.0, 1.0)
		var pulse := sin(blink * PI * 2.5) * 0.08
		var lid_h := clampf(blink * 0.54 + pulse, 0.0, 0.52) * sz.y
		_fx_overlay.draw_rect(Rect2(0, 0, sz.x, lid_h), Color("050309"))
		_fx_overlay.draw_rect(Rect2(0, sz.y - lid_h, sz.x, lid_h), Color("050309"))

	# 5. Act IV Wake-up fade from darkness + warm pulsing lantern halo
	if fx == "awakening":
		var halo := 1.0 + 0.12 * sin(_total_t * 6.5)
		_fx_overlay.draw_circle(Vector2(sz.x * 0.42, sz.y * 0.64), 110.0 * halo, Color("ffae38", 0.08))
		if _t < 1.3:
			_fx_overlay.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 1.0 - _t / 1.3))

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
		audio.play_cutscene_music(false)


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
