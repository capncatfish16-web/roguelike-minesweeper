class_name IntroCutscene
extends Control
## Animated 4-scene story cutscene introducing the Ironclad Vanguard,
## the subjugation of Vaelkor the Crystal Wyrm, the unknown 3rd-party eclipse
## ambush (glimpse of the Shadowy Figure before blackout), and awakening alone.

signal finished

const SCENES := [
	{
		"img": "res://assets/cutscene/01_descent.png",
		"tag": "I. THE IRONCLAD VANGUARD",
		"tag_col": "f5c542",
		"text": "Four of us marched down the Amethyst Steps — Aldric, Mira, Bren, and Captain Veyra. One sworn contract: subjugate the Crystal Wyrm sleeping beneath the keep.",
		"pan_from": Vector2(0.0, 0.0),
		"pan_to": Vector2(-28.0, -14.0),
		"zoom_from": 1.02,
		"zoom_to": 1.11,
		"fx": "march",
		"auto_hold": 2.4,
	},
	{
		"img": "res://assets/cutscene/02_wyrm_stand.png",
		"tag": "II. THE FINAL BLOW",
		"tag_col": "ffad42",
		"text": "After hours of shattered crystal and blood, the mythical beast finally knelt. Victory was one swing away — I raised my greatsword to finish our mission...",
		"pan_from": Vector2(12.0, 0.0),
		"pan_to": Vector2(-22.0, -8.0),
		"zoom_from": 1.04,
		"zoom_to": 1.13,
		"fx": "boss",
		"auto_hold": 2.3,
	},
	{
		"img": "res://assets/cutscene/03_shadow_ambush.png",
		"tag": "III. THE UNKNOWN THIRD PARTY",
		"tag_col": "c78cff",
		"text": "Then violet fire split the vault ceiling. Something had waited in the dark for us to weaken the Wyrm. As my vision collapsed... I glimpsed twin pale eyes standing over my fallen company.",
		"pan_from": Vector2(0.0, 12.0),
		"pan_to": Vector2(0.0, -18.0),
		"zoom_from": 1.12,
		"zoom_to": 1.24,
		"fx": "ambush",
		"auto_hold": 2.8,
	},
	{
		"img": "res://assets/cutscene/04_awakening.png",
		"tag": "IV. AWAKENING ALONE",
		"tag_col": "50d890",
		"text": "I woke in silence. The Wyrm was gone. My companions were gone. Only a lone lantern, a chalk arrow, a torn crimson ribbon... and a floor freshly rigged with iron mines.",
		"pan_from": Vector2(-16.0, 6.0),
		"pan_to": Vector2(12.0, -6.0),
		"zoom_from": 1.06,
		"zoom_to": 1.01,
		"fx": "wake",
		"auto_hold": 2.6,
	},
]

var audio: AudioManager

var _stage: Control
var _art: TextureRect
var _flash: ColorRect
var _eyelid_top: ColorRect
var _eyelid_bot: ColorRect
var _fade: ColorRect
var _tag_lbl: Label
var _body_lbl: Label
var _hint_lbl: Label
var _dots_box: HBoxContainer
var _skip_btn: Button

var _scene_idx := 0
var _full_text := ""
var _shown_chars := 0.0
var _typing := false
var _hold_timer := 0.0
var _shake := 0.0
var _base_art_pos := Vector2.ZERO
var _art_tween: Tween
var _fx_tween: Tween
var _tick_accum := 0.0
var _active := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()


func play(audio_mgr: AudioManager) -> void:
	audio = audio_mgr
	_active = true
	visible = true
	_scene_idx = 0
	if audio != null:
		audio.play_bgm("cutscene")
	_show_scene(0)


func stop_and_finish() -> void:
	if not _active:
		return
	_active = false
	visible = false
	if _art_tween != null:
		_art_tween.kill()
	if _fx_tween != null:
		_fx_tween.kill()
	finished.emit()


func _process(delta: float) -> void:
	if not _active:
		return
	if _shake > 0.0:
		_shake = move_toward(_shake, 0.0, delta * 36.0)
		_stage.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	else:
		_stage.position = Vector2.ZERO

	if _typing:
		var prev := int(_shown_chars)
		_shown_chars = minf(float(_full_text.length()), _shown_chars + delta * 44.0)
		var cur := int(_shown_chars)
		if cur != prev:
			_body_lbl.text = _full_text.substr(0, cur)
			_tick_accum += delta
			if audio != null and cur % 3 == 0:
				audio.play_sfx("sfx_typewriter_tick", randf_range(0.92, 1.08), -11.0)
		if cur >= _full_text.length():
			_typing = false
			_hold_timer = float(SCENES[_scene_idx]["auto_hold"])
			_hint_lbl.text = "Click or [Space] to continue   •   [Esc] Skip"
	else:
		_hold_timer -= delta
		if _hold_timer <= 0.0:
			_advance()


func _gui_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_continue()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			stop_and_finish()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_handle_continue()
			get_viewport().set_input_as_handled()


func _handle_continue() -> void:
	if _typing:
		_shown_chars = float(_full_text.length())
		_body_lbl.text = _full_text
		_typing = false
		_hold_timer = float(SCENES[_scene_idx]["auto_hold"])
		_hint_lbl.text = "Click or [Space] to continue   •   [Esc] Skip"
	else:
		_advance()


func _advance() -> void:
	if _scene_idx + 1 >= SCENES.size():
		stop_and_finish()
	else:
		_scene_idx += 1
		_show_scene(_scene_idx)


func _show_scene(idx: int) -> void:
	var s: Dictionary = SCENES[idx]
	if _art_tween != null:
		_art_tween.kill()
	if _fx_tween != null:
		_fx_tween.kill()

	var path: String = s["img"]
	if ResourceLoader.exists(path):
		_art.texture = load(path)

	_tag_lbl.text = String(s["tag"])
	_tag_lbl.add_theme_color_override("font_color", Color.html(String(s["tag_col"])))
	_full_text = String(s["text"])
	_shown_chars = 0.0
	_body_lbl.text = ""
	_typing = true
	_hint_lbl.text = "Click or [Space] to reveal   •   [Esc] Skip"
	_rebuild_dots(idx)

	# Reset overlays
	_eyelid_top.size.y = 0.0
	_eyelid_bot.size.y = 0.0
	_flash.color = Color(0.75, 0.35, 1.0, 0.0)

	# Ken Burns smooth camera pan & zoom
	_art.pivot_offset = _art.size * 0.5
	var z0: float = float(s["zoom_from"])
	var z1: float = float(s["zoom_to"])
	var p0: Vector2 = s["pan_from"]
	var p1: Vector2 = s["pan_to"]
	_art.scale = Vector2(z0, z0)
	_art.position = _base_art_pos + p0

	_art_tween = create_tween().set_parallel(true)
	_art_tween.tween_property(_art, "scale", Vector2(z1, z1), 7.2).set_ease(Tween.EASE_OUT)
	_art_tween.tween_property(_art, "position", _base_art_pos + p1, 7.2).set_ease(Tween.EASE_OUT)

	# Scene-specific dramatic FX & audio!
	var fx_kind: String = s["fx"]
	_fx_tween = create_tween()
	match fx_kind:
		"march":
			_fade.color.a = 1.0
			_fx_tween.tween_property(_fade, "color:a", 0.0, 0.85)
		"boss":
			_fade.color.a = 0.65
			_fx_tween.tween_property(_fade, "color:a", 0.0, 0.45)
			_shake = 6.0
			if audio != null:
				audio.play_sfx("sfx_slime_hit", 0.72, -3.0)
		"ambush":
			# Blinding violet eclipse lightning strike + violent shake + blackout blink!
			_fade.color.a = 0.0
			_flash.color = Color(0.86, 0.52, 1.0, 0.92)
			_shake = 22.0
			if audio != null:
				audio.play_sfx("sfx_cutscene_ambush", 1.0, 0.0)
			_fx_tween.tween_property(_flash, "color:a", 0.0, 0.65)
			_fx_tween.tween_interval(1.35)
			_fx_tween.tween_callback(func() -> void:
				if audio != null:
					audio.play_sfx("sfx_cutscene_heartbeat", 1.0, -1.0)
			)
			# First dizzy eyelid blink
			_fx_tween.tween_property(_eyelid_top, "custom_minimum_size:y", 190.0, 0.25)
			_fx_tween.parallel().tween_property(_eyelid_bot, "custom_minimum_size:y", 190.0, 0.25)
			_fx_tween.tween_property(_eyelid_top, "custom_minimum_size:y", 70.0, 0.35)
			_fx_tween.parallel().tween_property(_eyelid_bot, "custom_minimum_size:y", 70.0, 0.35)
			_fx_tween.tween_interval(0.95)
			_fx_tween.tween_callback(func() -> void:
				if audio != null:
					audio.play_sfx("sfx_cutscene_heartbeat", 0.86, -1.5)
			)
			# Fading blackout close
			_fx_tween.tween_property(_fade, "color:a", 0.78, 1.1)
		"wake":
			_fade.color.a = 1.0
			_fx_tween.tween_property(_fade, "color:a", 0.0, 1.35)
			if audio != null:
				audio.play_sfx("sfx_trace_found", 0.92, -3.0)


func _rebuild_dots(active_idx: int) -> void:
	for ch in _dots_box.get_children():
		ch.queue_free()
	for i in SCENES.size():
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(28 if i == active_idx else 10, 6)
		dot.color = Color("f5c542") if i == active_idx else Color("4a4160")
		_dots_box.add_child(dot)


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("07050c")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)

	# Clipped widescreen art viewport
	var clip := Control.new()
	clip.clip_contents = true
	clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip.offset_top = 42.0
	clip.offset_bottom = -168.0
	clip.offset_left = 48.0
	clip.offset_right = -48.0
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(clip)

	_art = TextureRect.new()
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(_art)

	# Eyelid blackout bars inside clip
	var lid_box := VBoxContainer.new()
	lid_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lid_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(lid_box)
	_eyelid_top = ColorRect.new()
	_eyelid_top.color = Color(0.02, 0.01, 0.04, 0.96)
	_eyelid_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lid_box.add_child(_eyelid_top)
	var mid_sp := Control.new()
	mid_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lid_box.add_child(mid_sp)
	_eyelid_bot = ColorRect.new()
	_eyelid_bot.color = Color(0.02, 0.01, 0.04, 0.96)
	_eyelid_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lid_box.add_child(_eyelid_bot)

	# Golden frame border around illustration
	var frame := Panel.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0, 0, 0, 0)
	fsb.border_color = Color("f5c542", 0.55)
	fsb.set_border_width_all(3)
	frame.add_theme_stylebox_override("panel", fsb)
	clip.add_child(frame)

	# Violet lightning flash + black fade overlays
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(0.8, 0.4, 1.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(_flash)

	_fade = ColorRect.new()
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0.02, 0.01, 0.04, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(_fade)

	# Bottom cinematic dialogue box
	var caption_panel := PanelContainer.new()
	caption_panel.anchor_left = 0.0
	caption_panel.anchor_right = 1.0
	caption_panel.anchor_top = 1.0
	caption_panel.anchor_bottom = 1.0
	caption_panel.offset_left = 48.0
	caption_panel.offset_right = -48.0
	caption_panel.offset_top = -156.0
	caption_panel.offset_bottom = -18.0
	caption_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color("161022", 0.96)
	csb.border_color = Color("6a5c8a")
	csb.set_border_width_all(2)
	csb.set_corner_radius_all(12)
	csb.content_margin_left = 24
	csb.content_margin_right = 24
	csb.content_margin_top = 14
	csb.content_margin_bottom = 12
	caption_panel.add_theme_stylebox_override("panel", csb)
	add_child(caption_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_panel.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_row)

	_tag_lbl = Label.new()
	_tag_lbl.add_theme_font_size_override("font_size", 15)
	_tag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_tag_lbl)

	_dots_box = HBoxContainer.new()
	_dots_box.add_theme_constant_override("separation", 6)
	_dots_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_dots_box)

	_body_lbl = Label.new()
	_body_lbl.add_theme_font_size_override("font_size", 20)
	_body_lbl.add_theme_color_override("font_color", Color("f3edf9"))
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_body_lbl)

	var bot_row := HBoxContainer.new()
	vbox.add_child(bot_row)

	_hint_lbl = Label.new()
	_hint_lbl.add_theme_font_size_override("font_size", 13)
	_hint_lbl.add_theme_color_override("font_color", Color("9c93ad"))
	_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_row.add_child(_hint_lbl)

	_skip_btn = Button.new()
	_skip_btn.text = "Skip Intro [Esc]"
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.add_theme_font_size_override("font_size", 13)
	_skip_btn.pressed.connect(stop_and_finish)
	bot_row.add_child(_skip_btn)
