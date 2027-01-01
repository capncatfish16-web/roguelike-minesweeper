class_name IntroCutscene
extends Control
## Real-time 60 FPS 2D Puppet-Rigged Animated Cutscene (zero static slideshow!).
## Loads 13 articulated pixel-art rig parts (knight body/cape/greatsword,
## Vanguard companions Mira/Bren/Veyra, segmented Crystal Wyrm body/wing/head,
## Hollow Sovereign body/crown/claws, and crypt lantern) and animates them
## live with bone pivots, volumetric light shafts, spell beams, sword slash
## trails, shattering stone debris, rotating eclipse runes, branching violet
## lightning, and heartbeat eyelid blackout.

signal finished

const ACTS := [
	{
		"tag": "ACT I  •  THE IRONCLAD VANGUARD",
		"col": "f5c542",
		"dur": 7.6,
		"text": "Four of us marched down the Amethyst Steps — Aldric, Mira, Bren, and Captain Veyra. One sworn contract: end the Crystal Wyrm sleeping beneath the keep.",
	},
	{
		"tag": "ACT II  •  THE FINAL BLOW",
		"col": "ff9e42",
		"dur": 7.8,
		"text": "Hours of blood and shattered amethyst. Vaelkor finally buckled to its knees — I leaped forward, greatsword raised to finish the subjugation...",
	},
	{
		"tag": "ACT III  •  THE UNKNOWN THIRD PARTY",
		"col": "c78cff",
		"dur": 8.6,
		"text": "Then violet lightning tore the cathedral open. Something had waited for us to break the beast. As darkness swallowed my eyes... I glimpsed the shadow standing over us.",
	},
	{
		"tag": "ACT IV  •  AWAKENING ALONE",
		"col": "50d890",
		"dur": 7.4,
		"text": "I woke in silence. The Wyrm was gone. My company was gone. Only a lone lantern, a red ribbon, a chalk arrow... and flagstones rigged with iron mines.",
	},
]

const RIG_DIR := "res://assets/cutscene_rig/"

var audio: AudioManager
var _stage: Control
var _tag_lbl: Label
var _body_lbl: Label
var _hint_lbl: Label
var _dots_box: HBoxContainer
var _rigs: Dictionary = {}

var _active := false
var _act := 0
var _act_t := 0.0
var _shake := 0.0
var _flash_a := 0.0
var _flash_col := Color("d08cff")
var _full_text := ""
var _shown_chars := 0.0
var _hb1_done := false
var _hb2_done := false
var _slash_sfx_done := false

var _embers: Array = []
var _debris: Array = []
var _bolts: Array = []
var _motes: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_load_rigs()
	_build_ui()


func _load_rigs() -> void:
	for fname: String in [
		"knight_body", "knight_cape", "knight_sword",
		"mage_mira", "bren_shield", "veyra_rogue",
		"wyrm_body", "wyrm_wing", "wyrm_head",
		"sovereign_body", "sovereign_crown", "sovereign_hand",
		"crypt_lantern",
	]:
		var path: String = RIG_DIR + fname + ".png"
		if ResourceLoader.exists(path):
			_rigs[fname] = load(path)


func play(audio_mgr: AudioManager) -> void:
	audio = audio_mgr
	_active = true
	visible = true
	if audio != null:
		audio.play_bgm("cutscene")
	_start_act(0)


func stop_and_finish() -> void:
	if not _active:
		return
	_active = false
	visible = false
	finished.emit()


func _start_act(idx: int) -> void:
	_act = idx
	_act_t = 0.0
	_hb1_done = false
	_hb2_done = false
	_slash_sfx_done = false
	_embers.clear()
	_debris.clear()
	_bolts.clear()
	_motes.clear()
	var a: Dictionary = ACTS[idx]
	_tag_lbl.text = String(a["tag"])
	_tag_lbl.add_theme_color_override("font_color", Color.html(String(a["col"])))
	_full_text = String(a["text"])
	_shown_chars = 0.0
	_body_lbl.text = ""
	_rebuild_dots(idx)

	for i in 44:
		_embers.append({
			"x": randf(), "y": randf(), "vy": randf_range(0.03, 0.09),
			"vx": randf_range(-0.016, 0.016), "sz": randf_range(2.0, 4.5), "ph": randf() * TAU,
		})
	for i in 48:
		_motes.append({
			"x": randf(), "y": randf(), "vy": randf_range(-0.02, 0.015),
			"vx": randf_range(-0.01, 0.01), "sz": randf_range(1.6, 3.6), "ph": randf() * TAU,
		})
	if idx == 2:
		_trigger_ambush()


func _trigger_ambush() -> void:
	_shake = 22.0
	_flash_a = 0.85
	_flash_col = Color("cfa0ff")
	if audio != null:
		audio.play_sfx("sfx_cutscene_ambush", 1.0, 0.0)
	_debris.clear()
	for i in 36:
		_debris.append({
			"x": randf_range(0.14, 0.86),
			"y": randf_range(-0.18, 0.25),
			"vx": randf_range(-0.14, 0.14),
			"vy": randf_range(0.06, 0.26),
			"rot": randf() * TAU,
			"vrot": randf_range(-5.5, 5.5),
			"sz": randf_range(8.0, 22.0),
		})
	_regen_bolts()


func _regen_bolts() -> void:
	_bolts.clear()
	for b in 4:
		var pts: Array[Vector2] = []
		var x := randf_range(0.42, 0.58)
		var y := 0.0
		pts.append(Vector2(x, y))
		for seg in 8:
			x += randf_range(-0.08, 0.08)
			y += randf_range(0.07, 0.11)
			pts.append(Vector2(clampf(x, 0.12, 0.88), minf(y, 0.72)))
		_bolts.append(pts)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("07050d")
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 36
	vbox.offset_right = -36
	vbox.offset_top = 24
	vbox.offset_bottom = -22
	vbox.add_theme_constant_override("separation", 12)
	add_child(vbox)

	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color("0e0a18")
	st.border_color = Color("f5c542", 0.55)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	stage_panel.add_theme_stylebox_override("panel", st)
	vbox.add_child(stage_panel)

	_stage = Control.new()
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage.draw.connect(_draw_stage)
	stage_panel.add_child(_stage)

	var box := PanelContainer.new()
	var bst := StyleBoxFlat.new()
	bst.bg_color = Color("161024", 0.96)
	bst.border_color = Color("463765")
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
	_body_lbl.custom_minimum_size = Vector2(0, 56)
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


func _rebuild_dots(active_idx: int) -> void:
	for c in _dots_box.get_children():
		c.queue_free()
	for i in ACTS.size():
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(28 if i == active_idx else 10, 6)
		r.color = Color("f5c542") if i == active_idx else Color("4a3d66")
		_dots_box.add_child(r)


func _process(delta: float) -> void:
	if not _active:
		return
	_act_t += delta
	_shake = maxf(0.0, _shake - delta * 24.0)
	_flash_a = maxf(0.0, _flash_a - delta * 1.4)

	var prev := int(_shown_chars)
	_shown_chars = minf(float(_full_text.length()), _shown_chars + delta * 52.0)
	var cur := int(_shown_chars)
	if cur != prev:
		_body_lbl.text = _full_text.substr(0, cur)
		if audio != null and cur % 4 == 0 and cur < _full_text.length():
			audio.play_sfx("sfx_typewriter_tick", randf_range(0.95, 1.12), -14.0)

	for e in _embers:
		e["y"] = float(e["y"]) - float(e["vy"]) * delta
		e["x"] = float(e["x"]) + (float(e["vx"]) + sin(_act_t * 2.5 + float(e["ph"])) * 0.014) * delta
		if float(e["y"]) < -0.05:
			e["y"] = 1.05
			e["x"] = randf()
	for m in _motes:
		m["x"] = fposmod(float(m["x"]) + float(m["vx"]) * delta, 1.0)
		m["y"] = fposmod(float(m["y"]) + float(m["vy"]) * delta, 1.0)
	for d in _debris:
		d["vy"] = float(d["vy"]) + 0.55 * delta
		d["x"] = float(d["x"]) + float(d["vx"]) * delta
		d["y"] = float(d["y"]) + float(d["vy"]) * delta
		d["rot"] = float(d["rot"]) + float(d["vrot"]) * delta

	if _act == 1 and _act_t > 2.4 and not _slash_sfx_done:
		_slash_sfx_done = true
		_shake = 14.0
		_flash_a = 0.45
		_flash_col = Color("fff2b8")
		if audio != null:
			audio.play_sfx("sfx_hit", 0.85, -1.0)
	if _act == 2:
		if int(_act_t * 9.0) != int((_act_t - delta) * 9.0) and _act_t < 5.5:
			_regen_bolts()
		if _act_t > 4.2 and not _hb1_done:
			_hb1_done = true
			if audio != null:
				audio.play_sfx("sfx_cutscene_heartbeat", 1.0, -1.0)
		if _act_t > 5.7 and not _hb2_done:
			_hb2_done = true
			if audio != null:
				audio.play_sfx("sfx_cutscene_heartbeat", 0.85, -1.5)

	_stage.queue_redraw()
	if _act_t >= float(ACTS[_act]["dur"]):
		_advance()


func _advance() -> void:
	if _act + 1 < ACTS.size():
		_start_act(_act + 1)
	else:
		stop_and_finish()


func _gui_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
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


# --- 2D Puppet Rig Draw Helpers ----------------------------------------------

func _draw_rig(key: String, pos: Vector2, scale_vec: Vector2, rot: float = 0.0, pivot_norm: Vector2 = Vector2(0.5, 0.5), tint: Color = Color.WHITE) -> void:
	if not _rigs.has(key):
		return
	var tex: Texture2D = _rigs[key]
	var sz := tex.get_size()
	_stage.draw_set_transform(pos, rot, scale_vec)
	_stage.draw_texture_rect(tex, Rect2(-sz * pivot_norm, sz), false, tint)
	_stage.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_knight_puppet(pos: Vector2, sc: float, walk_phase: float, sword_rot: float, cape_wave: float, tint: Color = Color.WHITE) -> void:
	var bob := absf(sin(walk_phase)) * -6.0 * sc
	var base := pos + Vector2(0.0, bob)
	# Shadow
	_stage.draw_circle(pos + Vector2(0, 4 * sc), 18 * sc, Color(0, 0, 0, 0.45))
	# Flowing cape behind knight
	_draw_rig("knight_cape", base + Vector2(-8 * sc, -30 * sc), Vector2(sc, sc), cape_wave, Vector2(0.75, 0.15), tint)
	# Body & visored helm
	_draw_rig("knight_body", base, Vector2(sc, sc), sin(walk_phase) * 0.04, Vector2(0.5, 0.95), tint)
	# Articulated sword arm + greatsword
	_draw_rig("knight_sword", base + Vector2(8 * sc, -26 * sc), Vector2(sc, sc), sword_rot, Vector2(0.18, 0.85), tint)


func _draw_stage() -> void:
	var sz := _stage.size
	if sz.x < 10.0 or sz.y < 10.0:
		return
	var shake_off := Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)) if _shake > 0.2 else Vector2.ZERO
	_stage.draw_set_transform(shake_off, 0.0, Vector2.ONE)

	match _act:
		0: _draw_act_march(sz)
		1: _draw_act_wyrm_battle(sz)
		2: _draw_act_shadow_ambush(sz)
		3: _draw_act_awakening(sz)

	_stage.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _flash_a > 0.01:
		_stage.draw_rect(Rect2(Vector2.ZERO, sz), Color(_flash_col.r, _flash_col.g, _flash_col.b, _flash_a))
	# Cinematic letterbox vignette
	_stage.draw_rect(Rect2(0, 0, sz.x, 18), Color(0, 0, 0, 0.55))
	_stage.draw_rect(Rect2(0, sz.y - 18, sz.x, 18), Color(0, 0, 0, 0.55))


func _draw_cathedral_bg(sz: Vector2, top_c: Color, bot_c: Color, torch_alpha: float, scroll_x: float = 0.0, violet_tint: float = 0.0) -> void:
	# Multi-band gothic gradient backdrop
	var bands := 14
	for i in bands:
		var k := float(i) / float(bands)
		var y0 := k * sz.y
		var h := sz.y / float(bands) + 2.0
		_stage.draw_rect(Rect2(0, y0, sz.x, h), top_c.lerp(bot_c, k))

	# Distant vaulted cathedral windows with eerie amethyst light shafts
	var spacing := 190.0
	var ox := fposmod(-scroll_x, spacing)
	var col_idx := 0
	var x := ox - spacing
	while x < sz.x + spacing:
		# Tall gothic lancet window behind pillars
		var wx := x + spacing * 0.5
		_stage.draw_rect(Rect2(wx - 28, sz.y * 0.14, 56, sz.y * 0.44), Color("160f28").lerp(Color("421b6b"), violet_tint))
		_stage.draw_circle(Vector2(wx, sz.y * 0.14), 28, Color("160f28").lerp(Color("421b6b"), violet_tint))
		# Diagonal volumetric god-ray shaft from window
		var ray_col := Color("a86cff", 0.05 + violet_tint * 0.08)
		_stage.draw_colored_polygon(PackedVector2Array([
			Vector2(wx - 24, sz.y * 0.14), Vector2(wx + 24, sz.y * 0.14),
			Vector2(wx + 90, sz.y * 0.78), Vector2(wx - 10, sz.y * 0.78),
		]), ray_col)

		# Massive stone rib pillar
		_stage.draw_rect(Rect2(x - 20, 0, 40, sz.y * 0.78), Color("221833"))
		_stage.draw_rect(Rect2(x - 16, 0, 8, sz.y * 0.78), Color("34264e"))
		_stage.draw_rect(Rect2(x + 12, 0, 6, sz.y * 0.78), Color("120c1d"))
		# Pointed gothic arch between pillars
		_stage.draw_arc(Vector2(x + spacing * 0.5, sz.y * 0.16), spacing * 0.5, PI, TAU, 22, Color("291d3f"), 12.0)

		# Animated wall brazier / sconce torch!
		if torch_alpha > 0.01:
			var ty := sz.y * 0.42
			var fl := 0.85 + 0.20 * sin(_act_t * 14.0 + float(col_idx) * 1.9)
			_stage.draw_rect(Rect2(x - 6, ty + 4, 12, 16), Color("3e364c"))
			_stage.draw_circle(Vector2(x, ty - 2), 68.0 * fl, Color("ff9e3b", 0.11 * torch_alpha))
			_stage.draw_circle(Vector2(x, ty - 2), 28.0 * fl, Color("ffbf52", 0.22 * torch_alpha))
			_stage.draw_colored_polygon(PackedVector2Array([
				Vector2(x - 7, ty + 4), Vector2(x + 7, ty + 4),
				Vector2(x + sin(_act_t * 18.0 + col_idx) * 3.0, ty - 16.0 * fl),
			]), Color("ff7b29", torch_alpha))
			_stage.draw_circle(Vector2(x, ty - 2), 4.5, Color("fff3c4", torch_alpha))
		x += spacing
		col_idx += 1

	# Perspective flagstone cathedral floor
	var fy := sz.y * 0.76
	_stage.draw_rect(Rect2(0, fy, sz.x, sz.y - fy), Color("1a1426"))
	_stage.draw_line(Vector2(0, fy), Vector2(sz.x, fy), Color("524273"), 3.0)
	for i in 18:
		var fx := fposmod(float(i) * 86.0 - scroll_x * 1.35, sz.x + 120.0) - 60.0
		_stage.draw_line(Vector2(fx, fy), Vector2(fx - 36.0, sz.y), Color("28203a"), 2.0)
	_stage.draw_line(Vector2(0, fy + (sz.y - fy) * 0.45), Vector2(sz.x, fy + (sz.y - fy) * 0.45), Color("241c36"), 2.0)


# --- ACT I: THE IRONCLAD VANGUARD MARCHING DOWN THE AMETHYST STEPS -----------

func _draw_act_march(sz: Vector2) -> void:
	_draw_cathedral_bg(sz, Color("100b1d"), Color("23163b"), 1.0, _act_t * 38.0, 0.12)
	var fy := sz.y * 0.76
	var sc := clampf(sz.y / 285.0, 1.8, 2.8)
	var lead_x := lerpf(sz.x * 0.24, sz.x * 0.60, clampf(_act_t / 7.2, 0.0, 1.0))

	# Companion 1: Mira (Archmage with glowing cyan staff aura)
	var m_pos := Vector2(lead_x - 235.0, fy + sin(_act_t * 5.2 + 1.0) * -4.0)
	_stage.draw_circle(m_pos + Vector2(16 * sc, -48 * sc), 44.0 + sin(_act_t * 6.0) * 6.0, Color("66e5ff", 0.16))
	_stage.draw_circle(m_pos + Vector2(0, 4 * sc), 16 * sc, Color(0, 0, 0, 0.42))
	_draw_rig("mage_mira", m_pos, Vector2(sc, sc), sin(_act_t * 5.2) * 0.03, Vector2(0.5, 0.95))

	# Companion 2: Bren (Heavy Kite Shield Paladin)
	var b_pos := Vector2(lead_x - 145.0, fy + absf(sin(_act_t * 4.8 + 0.6)) * -5.0)
	_stage.draw_circle(b_pos + Vector2(0, 4 * sc), 18 * sc, Color(0, 0, 0, 0.45))
	_draw_rig("bren_shield", b_pos, Vector2(sc, sc), sin(_act_t * 4.8) * 0.03, Vector2(0.5, 0.95))

	# Companion 3: Captain Veyra (facing right on the march!)
	var v_pos := Vector2(lead_x - 62.0, fy + absf(sin(_act_t * 6.0 + 2.0)) * -6.0)
	_stage.draw_circle(v_pos + Vector2(0, 4 * sc), 16 * sc, Color(0, 0, 0, 0.42))
	_draw_rig("veyra_rogue", v_pos, Vector2(-sc, sc), -sin(_act_t * 6.0) * 0.04, Vector2(0.5, 0.95))

	# Lead Hero: Sir Aldric (articulated cape + sword held at ready!)
	_draw_knight_puppet(Vector2(lead_x, fy), sc * 1.06, _act_t * 5.5, -0.35 + sin(_act_t * 5.5) * 0.07, -0.15 + sin(_act_t * 7.5) * 0.14)

	# Glowing amethyst abyss crystals rising on the far right horizon
	var gx := sz.x * 0.90
	_stage.draw_circle(Vector2(gx, fy - 40), 150.0 + sin(_act_t * 3.0) * 14.0, Color("a855ff", 0.14))
	for k in 5:
		var cx := sz.x * 0.80 + float(k) * 44.0
		var ch := 48.0 + float((k * 29) % 45)
		_stage.draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 12, fy), Vector2(cx, fy - ch), Vector2(cx + 12, fy),
		]), Color("9244e8", 0.65))
		_stage.draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 4, fy), Vector2(cx, fy - ch + 8), Vector2(cx + 3, fy),
		]), Color("e6b8ff", 0.75))

	# Floating golden torch embers
	for e in _embers:
		_stage.draw_circle(Vector2(float(e["x"]) * sz.x, float(e["y"]) * sz.y), float(e["sz"]), Color("ffbe55", 0.70))


# --- ACT II: THE FINAL BLOW AGAINST VAELKOR THE CRYSTAL WYRM -----------------

func _draw_act_wyrm_battle(sz: Vector2) -> void:
	_draw_cathedral_bg(sz, Color("170b22"), Color("2e163d"), 0.92, 0.0, 0.25)
	var fy := sz.y * 0.76
	var sc := clampf(sz.y / 280.0, 1.85, 2.75)

	# --- Massive Articulated Crystal Wyrm Vaelkor (Right) ---
	var wx := sz.x * 0.71
	var wy := fy
	var stagger := clampf((_act_t - 2.4) * 1.4, 0.0, 1.0)
	var breath := sin(_act_t * 3.8)
	var wing_rot := -0.28 + sin(_act_t * 5.2) * 0.22 + stagger * 0.35
	var head_rot := -0.18 + sin(_act_t * 4.4) * 0.14 + stagger * 0.38
	var hit_tint := Color(1.6, 1.35, 1.5, 1.0) if (_act_t > 2.4 and _act_t < 2.8) else Color.WHITE

	# Wyrm ground shadow & crystal aura
	_stage.draw_circle(Vector2(wx, wy + 8), 110.0, Color(0, 0, 0, 0.50))
	_stage.draw_circle(Vector2(wx - 10, wy - 85), 145.0 + breath * 12.0, Color("c455ff", 0.16))
	# Back wing (animated flap)
	_draw_rig("wyrm_wing", Vector2(wx + 24, wy - 76 + stagger * 18), Vector2(sc * 1.15, sc * 1.15), wing_rot, Vector2(0.12, 0.85), hit_tint)
	# Coiled body
	_draw_rig("wyrm_body", Vector2(wx, wy + 10 + stagger * 14), Vector2(sc * 1.18, sc * 1.18), stagger * 0.08, Vector2(0.5, 0.92), hit_tint)
	# Articulated rearing head & roaring jaw
	_draw_rig("wyrm_head", Vector2(wx - 70 * sc * 0.55, wy - 56 * sc * 0.55 + stagger * 22), Vector2(sc * 1.15, sc * 1.15), head_rot, Vector2(0.86, 0.62), hit_tint)

	# --- Vanguard Companions Fighting ---
	# Mira channeling glowing arcane spell beam from left!
	var m_pos := Vector2(sz.x * 0.14, fy)
	_stage.draw_circle(m_pos + Vector2(0, 4 * sc), 16 * sc, Color(0, 0, 0, 0.42))
	_draw_rig("mage_mira", m_pos, Vector2(sc, sc), 0.04, Vector2(0.5, 0.95))
	var staff_tip := m_pos + Vector2(18 * sc, -48 * sc)
	var wyrm_chest := Vector2(wx - 50, wy - 80 + stagger * 18)
	var beam_w := 10.0 + sin(_act_t * 24.0) * 3.5
	_stage.draw_line(staff_tip, wyrm_chest, Color("5ce1ff", 0.28), beam_w * 2.2)
	_stage.draw_line(staff_tip, wyrm_chest, Color("c4f8ff", 0.85), beam_w * 0.7)
	_stage.draw_circle(staff_tip, 18.0 + sin(_act_t * 20.0) * 4.0, Color("80f0ff", 0.65))
	_stage.draw_circle(wyrm_chest, 26.0 + sin(_act_t * 24.0) * 7.0, Color("a8f4ff", 0.45))

	# Bren bracing with tower shield
	var b_pos := Vector2(sz.x * 0.26, fy)
	_stage.draw_circle(b_pos + Vector2(0, 4 * sc), 18 * sc, Color(0, 0, 0, 0.45))
	_draw_rig("bren_shield", b_pos, Vector2(sc, sc), -0.05, Vector2(0.5, 0.95))

	# Veyra flanking behind the Wyrm on the far right!
	var v_pos := Vector2(sz.x * 0.88, fy - absf(sin(_act_t * 7.0)) * 10.0)
	_stage.draw_circle(v_pos + Vector2(0, 4 * sc), 16 * sc, Color(0, 0, 0, 0.42))
	_draw_rig("veyra_rogue", v_pos, Vector2(sc, sc), -0.08, Vector2(0.5, 0.95))

	# --- Sir Aldric Leaping Forward for the Decisive Greatsword Slash! ---
	var leap_t := clampf((_act_t - 0.8) / 1.7, 0.0, 1.0)
	var ease_t := 1.0 - pow(1.0 - leap_t, 3.0)
	var kx := lerpf(sz.x * 0.36, sz.x * 0.51, ease_t)
	var ky := fy - sin(leap_t * PI) * 58.0
	var sword_ang := lerpf(-1.25, 1.35, clampf((_act_t - 2.15) / 0.45, 0.0, 1.0))
	_draw_knight_puppet(Vector2(kx, ky), sc * 1.12, _act_t * 7.0, sword_ang, -0.35 + sin(_act_t * 11.0) * 0.16)

	# Sweeping Golden Greatsword Energy Slash Arc!
	if _act_t > 2.25 and _act_t < 4.5:
		var sa := clampf(1.0 - (_act_t - 2.45) * 0.75, 0.0, 1.0)
		var arc_c := Vector2(kx + 44, ky - 56)
		_stage.draw_arc(arc_c, 98.0, -1.6, 0.85, 28, Color("ffae38", sa * 0.45), 26.0)
		_stage.draw_arc(arc_c, 96.0, -1.5, 0.80, 28, Color("ffe87a", sa * 0.88), 11.0)
		_stage.draw_arc(arc_c, 94.0, -1.4, 0.75, 28, Color("ffffff", sa * 0.95), 4.0)

	# Amethyst crystal shards flying off Vaelkor!
	for e in _embers:
		_stage.draw_circle(Vector2(float(e["x"]) * sz.x, float(e["y"]) * sz.y), float(e["sz"]), Color("e29cff", 0.75))


# --- ACT III: THE UNKNOWN THIRD PARTY (HOLLOW SOVEREIGN & ECLIPSE) -----------

func _draw_act_shadow_ambush(sz: Vector2) -> void:
	_draw_cathedral_bg(sz, Color("130624"), Color("2a0f47"), 0.28, 0.0, 0.95)
	var fy := sz.y * 0.76
	var cx := sz.x * 0.50
	var sc := clampf(sz.y / 270.0, 1.9, 2.75)

	# --- Shattered Eclipse Rift Opening in the Ceiling ---
	var eclipse_c := Vector2(cx, sz.y * 0.16)
	_stage.draw_circle(eclipse_c, 165.0 + sin(_act_t * 5.0) * 14.0, Color("9d3dff", 0.24))
	_stage.draw_circle(eclipse_c, 92.0, Color("cfa2ff", 0.22))
	_stage.draw_circle(eclipse_c, 52.0, Color("090412"))
	_stage.draw_arc(eclipse_c, 54.0, 0.0, TAU, 40, Color("f0d8ff", 0.95), 4.5)
	# Rotating arcane eclipse rune ring!
	for i in 12:
		var ang := _act_t * 0.75 + float(i) * (TAU / 12.0)
		var p1 := eclipse_c + Vector2(cos(ang), sin(ang)) * 68.0
		var p2 := eclipse_c + Vector2(cos(ang), sin(ang)) * 84.0
		_stage.draw_line(p1, p2, Color("d8a6ff", 0.65), 2.5)

	# --- Branching Crackling Violet Lightning Bolts ---
	for pts in _bolts:
		var arr := PackedVector2Array()
		for pt in pts:
			arr.append(Vector2(pt.x * sz.x, pt.y * sz.y))
		if arr.size() >= 2:
			_stage.draw_polyline(arr, Color("b45cff", 0.40), 12.0)
			_stage.draw_polyline(arr, Color("e6c4ff", 0.92), 4.5)
			_stage.draw_polyline(arr, Color("ffffff", 0.95), 1.8)

	# --- Falling Cathedral Stone Debris ---
	for d in _debris:
		var dp := Vector2(float(d["x"]) * sz.x, float(d["y"]) * sz.y)
		var r := float(d["sz"])
		var rot := float(d["rot"])
		var poly := PackedVector2Array()
		for v in 5:
			var a := rot + float(v) * TAU / 5.0
			poly.append(dp + Vector2(cos(a), sin(a)) * r)
		_stage.draw_colored_polygon(poly, Color("2e2242"))
		_stage.draw_polyline(poly, Color("8a68b8", 0.65), 1.5)

	# --- Fallen Vanguard Companions Blown Back ---
	_draw_rig("bren_shield", Vector2(sz.x * 0.20, fy + 6), Vector2(sc * 0.95, sc * 0.95), -1.35, Vector2(0.5, 0.8), Color(0.65, 0.58, 0.78))
	_draw_rig("knight_body", Vector2(sz.x * 0.30, fy + 10), Vector2(sc * 0.95, sc * 0.95), -1.48, Vector2(0.5, 0.8), Color(0.68, 0.60, 0.82))
	_draw_rig("mage_mira", Vector2(sz.x * 0.78, fy + 8), Vector2(sc * 0.95, sc * 0.95), 1.42, Vector2(0.5, 0.8), Color(0.65, 0.58, 0.78))

	# --- THE HOLLOW SOVEREIGN Descending Through the Rift ---
	var desc_y := lerpf(sz.y * 0.30, fy - 12.0, clampf(_act_t / 3.2, 0.0, 1.0)) + sin(_act_t * 2.6) * 8.0
	var sov_pos := Vector2(cx, desc_y)

	# Undulating shadow tendrils radiating from the Sovereign
	for i in 8:
		var side := -1.0 if i % 2 == 0 else 1.0
		var idx := int(i / 2)
		var base := sov_pos + Vector2(side * 24.0, -56.0 - float(idx) * 26.0)
		var tend := PackedVector2Array()
		for k in 7:
			var t := float(k) / 6.0
			var tx := base.x + side * (t * 118.0)
			var ty := base.y + sin(_act_t * 4.5 + float(i) + t * 4.0) * 22.0 - t * 20.0
			tend.append(Vector2(tx, ty))
		_stage.draw_polyline(tend, Color("140724", 0.92), 11.0)
		_stage.draw_polyline(tend, Color("b464ff", 0.55), 3.0)

	# Sovereign body + floating obsidian crown + reaching shadow claws!
	_stage.draw_circle(sov_pos + Vector2(0, -100), 115.0, Color("9d3dff", 0.22))
	_draw_rig("sovereign_body", sov_pos, Vector2(sc * 0.95, sc * 0.95), 0.0, Vector2(0.5, 0.95))
	var crown_bob := sin(_act_t * 3.8) * 6.0
	_draw_rig("sovereign_crown", sov_pos + Vector2(0, -124.0 * sc * 0.95 + crown_bob), Vector2(sc * 0.95, sc * 0.95), sin(_act_t * 2.2) * 0.05, Vector2(0.5, 0.5))
	var hand_l := sov_pos + Vector2(-62.0 * sc * 0.8, -62.0 * sc * 0.8 + sin(_act_t * 3.2) * 9.0)
	var hand_r := sov_pos + Vector2(62.0 * sc * 0.8, -62.0 * sc * 0.8 + cos(_act_t * 3.2) * 9.0)
	_draw_rig("sovereign_hand", hand_l, Vector2(-sc * 0.85, sc * 0.85), -0.35 + sin(_act_t * 3.0) * 0.12, Vector2(0.5, 0.5))
	_draw_rig("sovereign_hand", hand_r, Vector2(sc * 0.85, sc * 0.85), 0.35 - sin(_act_t * 3.0) * 0.12, Vector2(0.5, 0.5))

	# Twin piercing eyes flare brighter as consciousness fades!
	var eye_y := sov_pos.y - 104.0 * sc * 0.95
	var eye_g := 1.0 + 0.35 * sin(_act_t * 7.0)
	_stage.draw_circle(Vector2(cx - 10.0 * sc * 0.95, eye_y), 14.0 * eye_g, Color("e6b8ff", 0.35))
	_stage.draw_circle(Vector2(cx + 10.0 * sc * 0.95, eye_y), 14.0 * eye_g, Color("e6b8ff", 0.35))

	# Heartbeat Eyelid Blackout Closing Over Camera (Act III finale)
	if _act_t > 4.0:
		var blink := clampf((_act_t - 4.0) / 3.8, 0.0, 1.0)
		var pulse := sin(blink * PI * 2.5) * 0.09
		var lid_h := clampf(blink * 0.54 + pulse, 0.0, 0.52) * sz.y
		_stage.draw_rect(Rect2(0, 0, sz.x, lid_h), Color("050309"))
		_stage.draw_rect(Rect2(0, sz.y - lid_h, sz.x, lid_h), Color("050309"))


# --- ACT IV: AWAKENING ALONE IN THE CRYPT ------------------------------------

func _draw_act_awakening(sz: Vector2) -> void:
	_draw_cathedral_bg(sz, Color("07060d"), Color("120e1c"), 0.0, 0.0, 0.04)
	var fy := sz.y * 0.76
	var cx := sz.x * 0.50
	var sc := clampf(sz.y / 280.0, 1.9, 2.7)

	# Warm golden lantern halo illuminating the dusty crypt floor
	var lx := cx - 96.0
	var ly := fy - 2.0
	var glow_p := 1.0 + 0.12 * sin(_act_t * 7.5)
	_stage.draw_circle(Vector2(lx, ly - 24), 210.0 * glow_p, Color("ffaa3b", 0.09))
	_stage.draw_circle(Vector2(lx, ly - 24), 105.0 * glow_p, Color("ffd166", 0.18))
	_draw_rig("crypt_lantern", Vector2(lx, ly + 4), Vector2(sc * 0.85, sc * 0.85), 0.0, Vector2(0.5, 0.95))

	# Sir Aldric slowly rising back to his feet
	var rise := clampf(_act_t / 3.4, 0.0, 1.0)
	var k_rot := lerpf(-0.92, 0.0, rise)
	_draw_knight_puppet(Vector2(cx + 8.0, fy + lerpf(16.0, 0.0, rise)), sc * 1.06, 0.0, lerpf(1.2, -0.22, rise), -0.10 + sin(_act_t * 3.0) * 0.06)
	if k_rot < -0.1:
		# Subtle dust motes puffing off floor as knight stands
		_stage.draw_circle(Vector2(cx, fy), 28.0 * (1.0 - rise), Color("9a8cb5", 0.20 * (1.0 - rise)))

	# Torn Crimson Ribbon fluttering on a broken spear shaft!
	var rx := cx + 148.0
	_stage.draw_line(Vector2(rx, fy + 6), Vector2(rx + 6, fy - 76), Color("5b4d6e"), 4.0)
	var rib := PackedVector2Array()
	for k in 7:
		var t := float(k) / 6.0
		rib.append(Vector2(rx + 6 + t * 52.0, fy - 62 + sin(_act_t * 5.0 + t * 4.2) * 9.0 + t * 14.0))
	_stage.draw_polyline(rib, Color("fe5f55"), 7.0)

	# Glowing white chalk arrow scratched on the flagstones -> pointing deeper!
	var ay := fy + (sz.y - fy) * 0.52
	_stage.draw_line(Vector2(cx - 50, ay), Vector2(cx + 75, ay), Color("e6e1f2", 0.65), 4.0)
	_stage.draw_line(Vector2(cx + 52, ay - 14), Vector2(cx + 75, ay), Color("e6e1f2", 0.65), 4.0)
	_stage.draw_line(Vector2(cx + 52, ay + 14), Vector2(cx + 75, ay), Color("e6e1f2", 0.65), 4.0)

	# Half-buried spiked iron mine glinting in the right foreground!
	var mx := sz.x * 0.78
	var my := fy + 26.0
	_stage.draw_circle(Vector2(mx, my), 15.0, Color("2e2a3d"))
	_stage.draw_arc(Vector2(mx, my), 15.0, PI, TAU, 16, Color("6c6384"), 2.0)
	_stage.draw_circle(Vector2(mx, my - 5), 4.0, Color("ff4d4d", 0.6 + 0.4 * sin(_act_t * 8.0)))

	# Floating golden dust motes
	for m in _motes:
		_stage.draw_circle(Vector2(float(m["x"]) * sz.x, float(m["y"]) * sz.y), float(m["sz"]), Color("ffe6a8", 0.32))

	# Smooth fade-in from blackout at start of Act IV
	if _act_t < 1.3:
		_stage.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 1.0 - _act_t / 1.3))
