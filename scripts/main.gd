extends Control
## Root UI:
## - Fixed responsive HUD layout (HFlow top bar + scrollable relic dock + clipped
##   status strip -> board NEVER shifts off-center & buttons NEVER clip!).
## - Reactive Balatro swirl shader ("BANG!" pulses & fluid shockwaves on tiles,
##   kills, vaults, traps, mines, and lore traces).
## - 8 unique per-floor Zelda-inspired themes + peaceful solo-harp Journal music.
## - Illustrated Expandable Field Journal ([J]) with "This Run" vs "Archive" tabs.
## - Full Monster Almanac / Bestiary Codex ([B]) with stats, lore, tips & fun facts.
## - Real 2D animated IntroCutscene.

const PANEL_BG := Color("1a1426", 0.96)
const PILL_BG := Color("140f1e", 0.90)
const CARD_BG := Color("251e34")
const PARCHMENT_BG := Color("231b2b")
const ACCENT := Color("a675f5")
const GOLD := Color("f5c542")
const RUBY := Color("fe5f55")
const EMERALD := Color("50d890")
const CYAN := Color("38b6ff")
const TEXT := Color("f3edf9")
const MUTED := Color("a59bb8")

const CODEX_PATH := "user://delvesweeper_codex.json"

const FLOOR_PALETTES := [
	[Color("25163d"), Color("432261"), Color("0c0714")], # 1: Amethyst Crypt
	[Color("122c29"), Color("225243"), Color("081211")], # 2: Mossy Catacomb
	[Color("12223d"), Color("1f466e"), Color("070e1a")], # 3: Flooded Vaults
	[Color("1e2c1a"), Color("4c2f59"), Color("09100a")], # 4: Fungal Warren
	[Color("3b161b"), Color("69271e"), Color("140709")], # 5: Cinder Forge
	[Color("26232e"), Color("474038"), Color("0b0a0e")], # 6: Sunken Ossuary
	[Color("201038"), Color("5c1f7a"), Color("090412")], # 7: Eclipse Gallery
	[Color("1d142b"), Color("4f3618"), Color("07050c")], # 8: Hollow Sanctum
]
const SHOP_PALETTE := [Color("3a2214"), Color("633818"), Color("140b07")]

const HOW_TO := [
	"Left-click: reveal a tile, attack an enemy, open a vault, chord a number, or re-read a trace.",
	"Right-click: flag.   [F] flag   [J] journal   [B] bestiary   [M] music   [C] CRT   [Esc] cancel.",
	"6 Slime variants & Goblin tribes lurk below — hover any creature on the board to inspect its ability!",
	"Goblin packs alert & ambush together; Symbiotic Tamers wear a Slime Shield until the Slime falls.",
	"Uncover illustrated dungeon traces & unlock monsters in your Bestiary Almanac across 8 floors!",
]

var run := RunController.new()
var audio: AudioManager
var intro: IntroCutscene
var swirl_rect: ColorRect
var crt_rect: ColorRect
var board_view: BoardView
var hearts: HeartsBar
var barrier_badge: Label
var floor_label: Label
var mines_label: Label
var keys_label: Label
var gold_label: Label
var interest_label: Label
var gold_pill: PanelContainer
var message_label: Label
var flag_button: Button
var mobile_flag_button: Button
var zoom_out_button: Button
var zoom_reset_button: Button
var zoom_in_button: Button
var zoom_hint_label: Label
var zoom_bar_panel: PanelContainer
var root_margin: MarginContainer
var overlay_panel: PanelContainer
var overlay_scroll: ScrollContainer
var codex_panel: PanelContainer
var journal_button: Button
var bestiary_button: Button
var items_button: Button
var save_button: Button
var music_button: Button
var crt_button: Button
var ability_box: HFlowContainer
var relic_box: HBoxContainer
var flash: ColorRect
var overlay: Control
var overlay_box: VBoxContainer
var trace_toast: PanelContainer
var trace_toast_thumb: TextureRect
var trace_toast_title: Label
var trace_toast_body: Label

# Unified Illustrated Codex Overlay (Journal + Bestiary + Item Vault!)
var codex_overlay: Control
var codex_tab_journal: Button
var codex_tab_bestiary: Button
var codex_tab_items: Button
var codex_sub_bar: HFlowContainer
var codex_content: VBoxContainer
var _codex_tab := "journal"       # "journal", "bestiary", or "items"
var _journal_scope := "run"       # "run" (This Run) or "archive" (All Runs)
var _expanded_trace_id := ""
var _expanded_bestiary_id := ""
var _expanded_item_id := ""
var _last_narrow := false

var selected_ability := ""
var crt_enabled := true
var intro_played := false
var _displayed_gold := 0.0
var _gold_pop := 0.0
var _toast_timer := 0.0
var _save_flash_timer := 0.0
var _relic_chips: Dictionary = {}
var _foil_shader: Shader
var _tex_cache: Dictionary = {}

# Reactive background shader state ("BANG!" feedback)
var _bg_pulse := 0.0
var _bg_pulse_col := GOLD
var _bg_shock_r := 0.0
var _bg_shock_s := 0.0
var _bg_swirl_phase := 0.0
var _bg_swirl_vel := 0.0

# Persistent Codex memory (Archive + Bestiary + Item Vault stats)
var _saved_traces: Array[String] = []
var _bestiary_stats: Dictionary = {}
var _item_stats: Dictionary = {}


func _ready() -> void:
	if ResourceLoader.exists("res://shaders/foil_shimmer.gdshader"):
		_foil_shader = load("res://shaders/foil_shimmer.gdshader")
	_load_codex()
	audio = AudioManager.new()
	add_child(audio)
	_build_ui()
	intro = IntroCutscene.new()
	intro.finished.connect(_on_intro_finished)
	add_child(intro)
	move_child(intro, crt_rect.get_index())

	board_view.run = run
	board_view.cell_pressed.connect(_on_cell_pressed)
	board_view.cell_hovered.connect(_on_cell_hovered)
	board_view.zoom_changed.connect(_on_zoom_changed)
	run.changed.connect(_refresh)
	run.notified.connect(_on_notified)
	run.damaged.connect(_on_damaged)
	run.state_changed.connect(_on_state_changed)
	run.sfx_event.connect(_on_sfx_event)
	run.relic_triggered.connect(_on_relic_triggered)
	run.trace_discovered.connect(_on_trace_discovered)
	run.bestiary_event.connect(_on_bestiary_event)
	_last_narrow = _is_narrow()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	_apply_palette(FLOOR_PALETTES[0], true)
	audio.play_floor_bgm(0)
	_show_title()
	_refresh()


func _process(delta: float) -> void:
	if absf(_displayed_gold - float(run.gold)) > 0.25:
		var diff := float(run.gold) - _displayed_gold
		var step := maxf(absf(diff) * 10.0, 28.0) * delta
		_displayed_gold = move_toward(_displayed_gold, float(run.gold), step)
		gold_label.text = "%dg" % int(round(_displayed_gold))
	elif int(round(_displayed_gold)) != run.gold:
		_displayed_gold = float(run.gold)
		gold_label.text = "%dg" % run.gold

	if _gold_pop > 0.0:
		_gold_pop = maxf(0.0, _gold_pop - delta * 5.0)
		var sc := 1.0 + sin(_gold_pop * PI) * 0.14
		gold_pill.pivot_offset = gold_pill.size * 0.5
		gold_pill.scale = Vector2(sc, sc)

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			var tw := create_tween()
			tw.tween_property(trace_toast, "modulate:a", 0.0, 0.35)
			tw.tween_callback(func() -> void: trace_toast.visible = false)

	if _save_flash_timer > 0.0:
		_save_flash_timer -= delta
		if _save_flash_timer <= 0.0 and save_button != null:
			save_button.text = "Save"

	# Drive reactive background shader uniforms every frame!
	_update_reactive_bg(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_autosave_if_active()
	elif what == NOTIFICATION_RESIZED:
		_apply_responsive_layout()


func _sync_mobile_scale() -> void:
	var win := get_window()
	if win == null:
		return
	var win_sz := win.size
	if win_sz.x <= 0 or win_sz.y <= 0:
		win_sz = DisplayServer.window_get_size()
	if win_sz.x <= 0 or win_sz.y <= 0:
		return
	var dpr := maxf(1.0, DisplayServer.screen_get_scale())
	var css_w := float(win_sz.x) / dpr
	var css_h := float(win_sz.y) / dpr
	var target: Vector2i
	if css_w < 760.0 or css_h < 600.0:
		target = Vector2i(maxi(320, int(round(css_w))), maxi(320, int(round(css_h))))
	else:
		target = Vector2i(1280, 800)
	if win.content_scale_size != target:
		win.content_scale_size = target


func _is_narrow() -> bool:
	var w := size.x
	if w <= 0.0 and get_viewport() != null:
		w = get_viewport().get_visible_rect().size.x
	return w > 0.0 and w < 760.0


func _apply_responsive_layout() -> void:
	_sync_mobile_scale()
	if root_margin == null:
		return
	var vw := size.x if size.x > 0.0 else 1280.0
	var vh := size.y if size.y > 0.0 else 800.0
	var narrow := _is_narrow()
	var pad := 6 if narrow else 12
	for side: String in ["left", "right", "top", "bottom"]:
		root_margin.add_theme_constant_override("margin_" + side, pad)

	# Keep toast inside viewport on phones
	if trace_toast != null:
		var tw := minf(700.0, maxf(260.0, vw - 24.0))
		trace_toast.offset_left = -tw * 0.5
		trace_toast.offset_right = tw * 0.5
		trace_toast.offset_top = 48.0 if narrow else 60.0

	# Keep Codex modal bounded cleanly inside viewport
	if codex_panel != null:
		var cw := minf(840.0, maxf(280.0, vw - 20.0))
		var ch := minf(580.0, maxf(260.0, vh - 28.0))
		codex_panel.custom_minimum_size = Vector2(cw, ch)

	# Keep Primary Overlay (Title / Reward / Shop / End) bounded & scrollable on mobile
	if overlay_panel != null and overlay_scroll != null:
		var max_w := minf(980.0, maxf(300.0, vw - 20.0))
		var max_h := maxf(240.0, vh - (88.0 if narrow else 110.0))
		var pad_x := 14 if narrow else 26
		var pad_y := 12 if narrow else 20
		overlay_panel.add_theme_stylebox_override("panel", _box(PANEL_BG, GOLD.darkened(0.25), 3, 14 if narrow else 16, pad_x, pad_y))
		if narrow or vh < 560.0:
			overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
			overlay_scroll.custom_minimum_size = Vector2(max_w - float(pad_x * 2), minf(max_h, 660.0) - float(pad_y * 2))
			overlay_panel.custom_minimum_size = Vector2(max_w, minf(max_h, 660.0))
		else:
			overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			overlay_scroll.custom_minimum_size = Vector2(0.0, 0.0)
			overlay_panel.custom_minimum_size = Vector2(0.0, 0.0)

	# Compact top HUD labels on narrow screens; hide duplicate Flag button (mobile toolbar has ⛏ Dig / 🚩 Flag!)
	if flag_button != null:
		flag_button.visible = not narrow
	if music_button != null and audio != null:
		var on := not music_button.button_pressed
		music_button.text = ("♪" if on else "✕") if narrow else ("♪ [M]" if on else "✕ [M]")
	if crt_button != null:
		crt_button.text = "CRT" if narrow else "CRT [C]"
	if zoom_hint_label != null:
		zoom_hint_label.text = "Pinch or +/− zoom • Hold or 🚩 flag" if narrow else "Pinch or +/− to zoom • Hold tile or 🚩 to flag"
		zoom_hint_label.add_theme_font_size_override("font_size", 11 if narrow else 12)

	_update_codex_buttons()
	_update_flag_buttons()

	if narrow != _last_narrow:
		_last_narrow = narrow
		if codex_overlay != null and codex_overlay.visible:
			_rebuild_codex()
		if overlay != null and overlay.visible:
			match run.state:
				RunController.State.TITLE:
					_show_title()
				RunController.State.PICK_START:
					_show_pick("Choose a Starting Relic", "Your company is missing. Claim one relic before clearing Floor 1.", false)
				RunController.State.REWARD:
					_show_pick("Floor %d Cleared!" % (run.floor_index + 1), "Claim one spoil — or skip for extra gold before visiting the Peddler.", true)
				RunController.State.SHOP:
					_show_shop()
				RunController.State.GAME_OVER:
					_show_end(false)
				RunController.State.VICTORY:
					_show_end(true)


func _set_flag_mode(enabled: bool, play_sfx: bool = false) -> void:
	if board_view != null:
		board_view.set_flag_mode(enabled)
	if flag_button != null and flag_button.button_pressed != enabled:
		flag_button.set_pressed_no_signal(enabled)
	if mobile_flag_button != null and mobile_flag_button.button_pressed != enabled:
		mobile_flag_button.set_pressed_no_signal(enabled)
	_update_flag_buttons()
	if play_sfx and audio != null:
		audio.play_ui_click()


func _update_flag_buttons() -> void:
	var in_run := run != null and run.board != null
	var is_flag := board_view != null and board_view.flag_mode
	var rem := run.flags_remaining() if in_run else 0
	var cap := run.flag_cap() if in_run else 0

	if flag_button != null:
		if in_run:
			flag_button.text = "Flags %d/%d [F]" % [rem, cap]
			var fcol := RUBY if rem == 0 else (GOLD if (is_flag or rem <= 2) else TEXT)
			flag_button.add_theme_color_override("font_color", fcol)
			flag_button.tooltip_text = "Flag Quiver: %d remaining of %d (~75%% of mines).\nUnflag tiles anytime to reclaim flags, or buy Flagsmith's Belt for +3!" % [rem, cap]
		else:
			flag_button.text = "Flag [F]"
			flag_button.add_theme_color_override("font_color", TEXT)

	if mobile_flag_button != null:
		var suffix := " (%d/%d)" % [rem, cap] if in_run else ""
		if is_flag:
			mobile_flag_button.text = "🚩 Flag" + suffix
			mobile_flag_button.add_theme_color_override("font_color", Color("fff2b2"))
			mobile_flag_button.add_theme_stylebox_override("normal", _box(Color("4c3515"), GOLD, 2, 8, 12, 6))
			mobile_flag_button.add_theme_stylebox_override("hover", _box(Color("5d421b"), GOLD.lightened(0.15), 2, 8, 12, 6))
			mobile_flag_button.add_theme_stylebox_override("pressed", _box(Color("4c3515"), GOLD, 2, 8, 12, 6))
		else:
			mobile_flag_button.text = "⛏ Dig" + suffix
			var dcol := RUBY if (in_run and rem == 0) else TEXT
			mobile_flag_button.add_theme_color_override("font_color", dcol)
			mobile_flag_button.add_theme_stylebox_override("normal", _box(CARD_BG, ACCENT.darkened(0.25), 2, 8, 12, 6))
			mobile_flag_button.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), ACCENT, 2, 8, 12, 6))
			mobile_flag_button.add_theme_stylebox_override("pressed", _box(Color("4c3515"), GOLD, 2, 8, 12, 6))
		if in_run:
			mobile_flag_button.tooltip_text = "Tap mode: %s • Quiver: %d/%d flags left" % ["FLAG (tap to flag tiles)" if is_flag else "DIG (tap to reveal tiles)", rem, cap]


func _on_zoom_changed(new_zoom: float) -> void:
	if zoom_reset_button != null:
		zoom_reset_button.text = "%d%%" % int(round(new_zoom * 100.0))
	if zoom_out_button != null:
		zoom_out_button.disabled = new_zoom <= BoardView.MIN_ZOOM + 0.01
	if zoom_in_button != null:
		zoom_in_button.disabled = new_zoom >= BoardView.MAX_ZOOM - 0.01


func _autosave_if_active(manual: bool = false) -> void:
	if run == null:
		return
	if run.state in [RunController.State.PLAYING, RunController.State.REWARD, RunController.State.SHOP, RunController.State.PICK_START]:
		if SaveManager.save_run(run):
			if save_button != null:
				save_button.text = "Saved ✓"
				_save_flash_timer = 1.6
			if manual:
				audio.play_ui_click()
				_set_message("Run saved safely! (Floor %d • %dg • Auto-saves every turn)" % [run.floor_index + 1, run.gold], EMERALD)
	elif run.state == RunController.State.GAME_OVER or run.state == RunController.State.VICTORY:
		SaveManager.clear_save()


func _react_bg(col: Color, pulse: float, shock: float, swirl_kick: float) -> void:
	_bg_pulse_col = col
	_bg_pulse = maxf(_bg_pulse, pulse)
	if shock > 0.05:
		_bg_shock_r = 0.05
		_bg_shock_s = maxf(_bg_shock_s, shock)
	_bg_swirl_vel += swirl_kick


func _update_reactive_bg(delta: float) -> void:
	var mat := swirl_rect.material as ShaderMaterial
	if mat == null:
		return
	_bg_pulse = move_toward(_bg_pulse, 0.0, delta * 2.4)
	if _bg_shock_s > 0.005:
		_bg_shock_r += delta * 1.45
		_bg_shock_s = move_toward(_bg_shock_s, 0.0, delta * 1.6)
	_bg_swirl_phase += _bg_swirl_vel * delta
	_bg_swirl_vel = move_toward(_bg_swirl_vel, 0.0, delta * 2.2)
	mat.set_shader_parameter("pulse_color", _bg_pulse_col)
	mat.set_shader_parameter("pulse_strength", _bg_pulse)
	mat.set_shader_parameter("shock_radius", _bg_shock_r)
	mat.set_shader_parameter("shock_strength", _bg_shock_s)
	mat.set_shader_parameter("swirl_phase", _bg_swirl_phase)


func _unhandled_input(event: InputEvent) -> void:
	if intro != null and intro.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F:
				_set_flag_mode(not board_view.flag_mode, true)
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				board_view.zoom_in()
			KEY_MINUS, KEY_KP_SUBTRACT:
				board_view.zoom_out()
			KEY_0, KEY_KP_0:
				board_view.reset_view()
			KEY_J:
				_open_or_toggle_codex("journal")
			KEY_B:
				_open_or_toggle_codex("bestiary")
			KEY_I:
				_open_or_toggle_codex("items")
			KEY_M:
				_toggle_music()
			KEY_C:
				_toggle_crt()
			KEY_ESCAPE:
				if codex_overlay.visible:
					_close_codex()
				else:
					selected_ability = ""
					_refresh()


# --- Intro Cutscene ----------------------------------------------------------

func _begin_with_intro(force_intro: bool = false) -> void:
	if not intro_played or force_intro:
		intro_played = true
		overlay.visible = false
		intro.play(audio)
	else:
		run.start_run()


func _on_intro_finished() -> void:
	if run.state == RunController.State.TITLE:
		run.start_run()
	else:
		if run.state == RunController.State.SHOP:
			audio.play_bgm("shop")
		else:
			audio.play_floor_bgm(run.floor_index)
		overlay.visible = run.state != RunController.State.PLAYING


# --- Input from the board ----------------------------------------------------

func _on_cell_pressed(p: Vector2i, button: int) -> void:
	if codex_overlay.visible:
		return
	match button:
		MOUSE_BUTTON_LEFT:
			if selected_ability != "":
				var id := selected_ability
				selected_ability = ""
				run.use_ability(id, p)
			else:
				var c := run.board.get_cell(p)
				if c.revealed and c.trace_id != "" and c.adjacent == 0:
					_expanded_trace_id = c.trace_id
					_open_codex("journal")
				else:
					run.primary_action(p)
		MOUSE_BUTTON_RIGHT:
			if selected_ability != "":
				selected_ability = ""
				audio.play_ui_click()
			else:
				run.secondary_action(p)
		MOUSE_BUTTON_MIDDLE:
			run.primary_action(p)
	_refresh()


func _on_cell_hovered(p: Vector2i) -> void:
	if run.board == null or run.state != RunController.State.PLAYING or not run.board.in_bounds(p):
		return
	var c := run.board.get_cell(p)
	if c.is_slime():
		var def := Slimes.get_def(c.slime_type)
		var extra := " • ARMORED" if c.armor_intact else (" • FLEES!" if bool(def["flees"]) else (" • %d DMG" % c.enemy_damage))
		var t_str := "%dt" % c.enemy_timer if c.enemy_awake else "sleeping"
		_set_message("%s [%d/%d HP • %s%s] — %s" % [
			String(def["name"]), c.enemy_hp, c.enemy_max_hp, t_str, extra, String(def["desc"])
		], Slimes.color_of(c.slime_type))
	elif c.is_goblin():
		var role_name := "Goblin Raider"
		match c.goblin_role:
			"exile": role_name = "Exiled Goblin"
			"tamer": role_name = "Goblin Tamer"
			"burrower": role_name = "Burrow Slink"
			"briber": role_name = "Gilded Herald"
		var prev := run.goblin_steal_preview(c.goblin_role, c.goblin_raids, run.gold)
		var extra := " • Next raid: -%dg (%dg+%d%%)" % [int(prev["final"]), int(prev["flat"]), int(prev["pct_int"])]
		if c.goblin_role == "burrower":
			if c.goblin_raids >= 2:
				extra += " • ESCAPES FOREVER NEXT RAID!"
			else:
				extra += " • Escapes on Raid 3 (%d/3)" % c.goblin_raids
		elif c.goblin_role == "briber":
			extra += " • Greed Bribe: Slimes -2t!"
		elif c.goblin_role == "tamer" and run.board.has_living_bond(p):
			extra += " • SLIME SHIELD"
		elif not run.board.living_packmates(p).is_empty():
			extra += " • PACK AMBUSH"
		elif c.goblin_role == "raider":
			extra += " • PANICKED (no counter!)"
		if c.stolen_gold > 0:
			extra += " • Sack: %dg" % c.stolen_gold
		if c.stolen_relic != "" and Relics.DEFS.has(c.stolen_relic):
			extra += " • HOLDING YOUR %s!" % String(Relics.DEFS[c.stolen_relic]["name"]).to_upper()
		var t_str := "%dt" % c.enemy_timer if c.enemy_awake else "sleeping"
		var hcol := Color("ff9e42") if c.goblin_role == "burrower" else (ACCENT if c.goblin_role == "briber" else GOLD)
		_set_message("%s [%d/%d HP • %s%s]" % [role_name, c.enemy_hp, c.enemy_max_hp, t_str, extra], hcol)
	elif c.frosted and not c.revealed:
		_set_message("Permafrost Tile — refrozen by a Frost Slime. Click to crack it back open!", CYAN)
	elif run.board.is_tile_spored(p):
		_set_message("Spore Cloud — obscured by a Venom Slime! Slay or corner it to reveal the number.", ACCENT)
	elif c.revealed and c.trace_id != "" and Lore.TRACES.has(c.trace_id):
		_set_message("Trace: %s — click tile or press [J] to inspect full illustrated entry!" % String(Lore.TRACES[c.trace_id]["title"]), GOLD)


func _on_ability_pressed(id: String) -> void:
	audio.play_ui_click()
	if Relics.is_self_cast(id):
		run.activate_self_ability(id)
		_refresh()
		return
	selected_ability = "" if selected_ability == id else id
	if selected_ability != "":
		_set_message("Aim %s on any tile (right-click or Esc to cancel)." % Relics.DEFS[id]["name"], CYAN)
	_refresh()


func _toggle_music() -> void:
	var on := audio.toggle_music()
	music_button.text = ("♪" if on else "✕") if _is_narrow() else ("♪ [M]" if on else "✕ [M]")
	music_button.button_pressed = not on
	audio.play_ui_click()


func _toggle_crt() -> void:
	crt_enabled = not crt_enabled
	crt_button.button_pressed = crt_enabled
	var mat := crt_rect.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("enabled", 1.0 if crt_enabled else 0.0)
	audio.play_ui_click()


# --- Persistent Codex (Journal + Bestiary!) ----------------------------------

func _load_codex() -> void:
	if not FileAccess.file_exists(CODEX_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CODEX_PATH))
	if parsed is Dictionary:
		for raw in parsed.get("traces", []):
			var id := String(raw)
			if Lore.TRACES.has(id) and not _saved_traces.has(id):
				_saved_traces.append(id)
		var bs: Variant = parsed.get("bestiary", {})
		if bs is Dictionary:
			_bestiary_stats = bs.duplicate(true)
		var ist: Variant = parsed.get("items", {})
		if ist is Dictionary:
			_item_stats = ist.duplicate(true)


func _save_codex() -> void:
	var f := FileAccess.open(CODEX_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"traces": _saved_traces,
			"bestiary": _bestiary_stats,
			"items": _item_stats,
		}))


func _record_item(item_id: String, forged: bool = false) -> void:
	if not Relics.DEFS.has(item_id) and not Relics.SUPPLIES.has(item_id):
		return
	if Relics.is_consumable(item_id):
		return
	var changed_any := false
	if not _item_stats.has(item_id):
		_item_stats[item_id] = {"found": 1, "forged": 1 if forged else 0}
		changed_any = true
	else:
		var st: Dictionary = _item_stats[item_id]
		if forged and int(st.get("forged", 0)) == 0:
			st["forged"] = 1
			changed_any = true
	if changed_any:
		_save_codex()


func _sync_discovered_items() -> void:
	for rid in run.relics:
		_record_item(rid, run.is_upgraded(rid))
	for item in run.shop_relics:
		if bool(item.get("sold", false)):
			_record_item(String(item.get("id", "")), false)
	for item in run.shop_supplies:
		if bool(item.get("sold", false)):
			_record_item(String(item.get("id", "")), false)
	if not run.shop_legendary.is_empty() and bool(run.shop_legendary.get("sold", false)):
		_record_item(String(run.shop_legendary.get("id", "")), false)


func _on_bestiary_event(entry_id: String, kind: String, amount: int) -> void:
	if not Bestiary.ENTRIES.has(entry_id):
		return
	if not _bestiary_stats.has(entry_id):
		_bestiary_stats[entry_id] = {"seen": 0, "slain": 0, "cornered": 0, "stolen": 0}
	var st: Dictionary = _bestiary_stats[entry_id]
	st[kind] = int(st.get(kind, 0)) + amount
	_save_codex()


func _on_trace_discovered(trace_id: String, _pos: Vector2i) -> void:
	if not _saved_traces.has(trace_id):
		_saved_traces.append(trace_id)
		_save_codex()
	_show_trace_toast(trace_id)
	_update_codex_buttons()


func _show_trace_toast(trace_id: String) -> void:
	if not Lore.TRACES.has(trace_id):
		return
	var t: Dictionary = Lore.TRACES[trace_id]
	var f: Dictionary = Lore.FACTIONS[String(t["faction"])]
	var col := Color.html(String(f["color"]))
	trace_toast.add_theme_stylebox_override("panel", _box(Color("1b1526", 0.96), col, 2, 10, 14, 10))
	trace_toast_title.text = "%s  —  %s" % [String(f["label"]), String(t["title"])]
	trace_toast_title.add_theme_color_override("font_color", col)
	trace_toast_body.text = "%s   [Press J to read full illustrated entry]" % String(t["teaser"])
	var art_path := "res://assets/journal/" + String(t["art"])
	if ResourceLoader.exists(art_path):
		trace_toast_thumb.texture = load(art_path)
		trace_toast_thumb.visible = true
	else:
		trace_toast_thumb.visible = false
	trace_toast.visible = true
	trace_toast.modulate.a = 0.0
	_toast_timer = 7.0
	var tw := create_tween()
	tw.tween_property(trace_toast, "modulate:a", 1.0, 0.25)


func _open_or_toggle_codex(tab: String) -> void:
	if codex_overlay.visible and _codex_tab == tab:
		_close_codex()
	else:
		_open_codex(tab)


func _open_codex(tab: String) -> void:
	audio.play_ui_click()
	_codex_tab = tab
	if not codex_overlay.visible:
		audio.enter_codex_music()
	codex_overlay.visible = true
	_rebuild_codex()


func _close_codex() -> void:
	audio.play_ui_click()
	codex_overlay.visible = false
	_expanded_trace_id = ""
	_expanded_bestiary_id = ""
	_expanded_item_id = ""
	audio.exit_codex_music()


func _update_codex_buttons() -> void:
	var narrow := _is_narrow()
	if journal_button != null:
		journal_button.text = ("Journal (%d)" if narrow else "Journal (%d) [J]") % run.discovered_traces.size()
	if bestiary_button != null:
		bestiary_button.text = ("Almanac (%d)" if narrow else "Almanac (%d) [B]") % _bestiary_stats.size()
	if items_button != null:
		items_button.text = ("Items (%d)" if narrow else "Items (%d) [I]") % _item_stats.size()


func _rebuild_codex() -> void:
	for ch in codex_sub_bar.get_children():
		ch.queue_free()
	for ch in codex_content.get_children():
		ch.queue_free()

	codex_tab_journal.button_pressed = _codex_tab == "journal"
	codex_tab_bestiary.button_pressed = _codex_tab == "bestiary"
	codex_tab_items.button_pressed = _codex_tab == "items"

	if _codex_tab == "journal":
		_build_journal_view()
	elif _codex_tab == "bestiary":
		_build_bestiary_view()
	else:
		_build_items_view()


func _build_items_view() -> void:
	var narrow := _is_narrow()
	var sub := _label("Item Vault — Relics & Supplies recovered across your delves. Tap any discovered item for Masterwork +1 & Lore.", 13, MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_sub_bar.add_child(sub)

	if _expanded_item_id != "" and (Relics.DEFS.has(_expanded_item_id) or Relics.SUPPLIES.has(_expanded_item_id)):
		var is_sup := Relics.SUPPLIES.has(_expanded_item_id)
		var def: Dictionary = Relics.SUPPLIES[_expanded_item_id] if is_sup else Relics.DEFS[_expanded_item_id]
		var col := Relics.color_of(_expanded_item_id)
		var st: Dictionary = _item_stats.get(_expanded_item_id, {})

		var back := _button("← Back to Item Vault", MUTED, 14)
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back.pressed.connect(func() -> void:
			audio.play_ui_click()
			_expanded_item_id = ""
			_rebuild_codex()
		)
		codex_content.add_child(back)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box(PARCHMENT_BG, col, 2, 12, 14 if narrow else 22, 14 if narrow else 18))
		var layout_box: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
		layout_box.add_theme_constant_override("separation", 14 if narrow else 22)
		card.add_child(layout_box)

		var left := VBoxContainer.new()
		left.custom_minimum_size = Vector2(0 if narrow else 180, 0)
		left.add_theme_constant_override("separation", 8)
		layout_box.add_child(left)
		var portrait_box := PanelContainer.new()
		portrait_box.add_theme_stylebox_override("panel", _box(PILL_BG, col.darkened(0.25), 2, 12, 16, 16))
		var sname := ("supply_" if is_sup else "relic_") + _expanded_item_id + ".png"
		var port := _sprite_rect(sname, 72 if narrow else 88)
		if port != null:
			port.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			portrait_box.add_child(port)
		left.add_child(portrait_box)
		var rarity := "SUPPLY" if is_sup else String(def.get("rarity", "Relic")).to_upper()
		left.add_child(_label(rarity, 12, col, true))
		left.add_child(_label("Base Price: %dg" % Relics.base_cost(_expanded_item_id), 13, GOLD, true))
		if not is_sup:
			var forged_txt := "Masterwork +1 Forged: %s" % ("YES ★" if int(st.get("forged", 0)) > 0 else "Not yet")
			left.add_child(_label(forged_txt, 12, EMERALD if int(st.get("forged", 0)) > 0 else MUTED, true))

		var right := VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.add_theme_constant_override("separation", 10)
		layout_box.add_child(right)
		var name_l := _label(String(def["name"]), 22 if narrow else 26, col)
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(name_l)

		right.add_child(_label("EFFECT", 12, MUTED))
		var eff := _label(String(def["desc"]), 15, TEXT)
		eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(eff)

		if def.has("up_desc"):
			var up_box := PanelContainer.new()
			up_box.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.30), 2, 8, 12, 8))
			var uv := VBoxContainer.new()
			uv.add_theme_constant_override("separation", 3)
			var up_title := _label("⚒ MERCHANT'S ANVIL — MASTERWORK +1 (%dg base)" % Relics.anvil_base_cost(_expanded_item_id), 11, GOLD)
			up_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			uv.add_child(up_title)
			var ul := _label(String(def["up_desc"]), 14, Color("ffeeb5"))
			ul.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			uv.add_child(ul)
			up_box.add_child(uv)
			right.add_child(up_box)

		right.add_child(_label("RELIC LORE", 12, ACCENT.lightened(0.2)))
		var lore_l := _label("\"%s\"" % String(def.get("lore", "Recovered from the forgotten depths.")), 14, Color("e6dcf5"))
		lore_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(lore_l)
		codex_content.add_child(card)
		return

	# Compact 1-or-2 Column Grid of all 25 Relics + 6 Supplies
	var grid := GridContainer.new()
	grid.columns = 1 if narrow else 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_content.add_child(grid)

	var all_ids: Array[String] = []
	all_ids.append_array(Relics.codex_relic_ids())
	all_ids.append_array(Relics.codex_supply_ids())

	for iid: String in all_ids:
		var is_sup := Relics.SUPPLIES.has(iid)
		var def: Dictionary = Relics.SUPPLIES[iid] if is_sup else Relics.DEFS[iid]
		var col := Relics.color_of(iid)
		var known := _item_stats.has(iid)
		var forged := known and int((_item_stats[iid] as Dictionary).get("forged", 0)) > 0

		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.disabled = not known
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 74)
		btn.add_theme_stylebox_override("normal", _box(CARD_BG, (GOLD if forged else col.darkened(0.35)), 2, 10, 10, 6))
		btn.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.08), col, 2, 10, 10, 6))
		btn.add_theme_stylebox_override("disabled", _box(PILL_BG, Color("2b2538"), 2, 10, 10, 6))
		if known:
			btn.mouse_entered.connect(func() -> void: audio.play_ui_hover())
			btn.pressed.connect(func() -> void:
				audio.play_ui_click()
				_expanded_item_id = iid
				_rebuild_codex()
			)

		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.offset_right = -10
		row.offset_top = 8
		row.offset_bottom = -8
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		btn.add_child(row)

		var sname := ("supply_" if is_sup else "relic_") + iid + ".png"
		var ic := _sprite_rect(sname, 42)
		if ic != null:
			if not known:
				ic.modulate = Color(0.08, 0.06, 0.12, 0.9)
			row.add_child(ic)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 2)
		row.add_child(vb)
		var tag := "SUPPLY" if is_sup else String(def.get("rarity", "Relic")).to_upper()
		if known:
			vb.add_child(_label("%s  •  %dg%s" % [tag, Relics.base_cost(iid), "  •  ★ +1" if forged else ""], 11, GOLD if forged else col))
			vb.add_child(_label(String(def["name"]), 15, TEXT))
			var dl := _label(String(def["desc"]), 12, MUTED)
			dl.clip_text = true
			dl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			vb.add_child(dl)
		else:
			vb.add_child(_label(tag, 11, MUTED))
			vb.add_child(_label("??? — Undiscovered", 14, MUTED))
			vb.add_child(_label("Acquire in a run to record its lore.", 12, MUTED.darkened(0.25)))
		grid.add_child(btn)


func _build_journal_view() -> void:
	var narrow := _is_narrow()
	# Sub-filter: "This Run" (randomized per run!) vs "Archive (All Runs)" — ZERO floor/total spoilers!
	var b_run := _button("This Run (%d found)" % run.discovered_traces.size(), GOLD, 14)
	b_run.toggle_mode = true
	b_run.button_pressed = _journal_scope == "run"
	b_run.pressed.connect(func() -> void:
		audio.play_ui_click()
		_journal_scope = "run"
		_expanded_trace_id = ""
		_rebuild_codex()
	)
	codex_sub_bar.add_child(b_run)

	var b_arch := _button("Archive (%d recovered)" % _saved_traces.size(), ACCENT, 14)
	b_arch.toggle_mode = true
	b_arch.button_pressed = _journal_scope == "archive"
	b_arch.pressed.connect(func() -> void:
		audio.play_ui_click()
		_journal_scope = "archive"
		_expanded_trace_id = ""
		_rebuild_codex()
	)
	codex_sub_bar.add_child(b_arch)

	var tip := _label("Tap any fragment to unfold the full illustrated journal page.", 13, MUTED)
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if narrow else HORIZONTAL_ALIGNMENT_RIGHT
	codex_sub_bar.add_child(tip)

	# Expanded full illustrated two-column (or stacked on mobile) journal page!
	if _expanded_trace_id != "" and Lore.TRACES.has(_expanded_trace_id):
		var t: Dictionary = Lore.TRACES[_expanded_trace_id]
		var f: Dictionary = Lore.FACTIONS[String(t["faction"])]
		var col := Color.html(String(f["color"]))

		var back := _button("← Back to Field Notes", MUTED, 14)
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back.pressed.connect(func() -> void:
			audio.play_ui_click()
			_expanded_trace_id = ""
			_rebuild_codex()
		)
		codex_content.add_child(back)

		var page := PanelContainer.new()
		page.add_theme_stylebox_override("panel", _box(PARCHMENT_BG, col, 2, 12, 14 if narrow else 20, 14 if narrow else 18))
		var layout_box: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
		layout_box.add_theme_constant_override("separation", 14 if narrow else 22)
		page.add_child(layout_box)

		# Left column: Large framed parchment sketch + wax faction crest
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", 10)
		left.custom_minimum_size = Vector2(0 if narrow else 280, 0)
		layout_box.add_child(left)
		var art_path := "res://assets/journal/" + String(t["art"])
		if ResourceLoader.exists(art_path):
			var pic := TextureRect.new()
			pic.texture = load(art_path)
			pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.custom_minimum_size = Vector2(220, 144) if narrow else Vector2(272, 178)
			left.add_child(pic)
		var frow := HBoxContainer.new()
		frow.alignment = BoxContainer.ALIGNMENT_CENTER
		frow.add_theme_constant_override("separation", 6)
		var fic := _sprite_rect(String(f["icon"]), 20)
		if fic != null:
			frow.add_child(fic)
		frow.add_child(_label(String(f["label"]), 13, col))
		left.add_child(frow)
		var auth := _label(String(t["author"]), 13, MUTED, true)
		auth.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(auth)

		# Right column: Title + full multi-paragraph letter/journal prose
		var right := VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.add_theme_constant_override("separation", 10)
		layout_box.add_child(right)
		var title_l := _label(String(t["title"]), 20 if narrow else 24, GOLD)
		title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(title_l)
		var body := _label(String(t["text"]), 14 if narrow else 15, Color("f5eedc"))
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(body)
		codex_content.add_child(page)
		return

	# Compact expandable entry list!
	var list: Array[String] = run.discovered_traces if _journal_scope == "run" else _saved_traces
	if list.is_empty():
		var empty_msg := "No traces recovered on this delve yet — uncover glowing relics hidden beneath the flagstones!" if _journal_scope == "run" else "Your archive is still blank. Explore the dungeon to recover lost fragments."
		codex_content.add_child(_spacer(30))
		var el := _label(empty_msg, 15, MUTED, true)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		codex_content.add_child(el)
		return

	for tid in list:
		if not Lore.TRACES.has(tid):
			continue
		var t: Dictionary = Lore.TRACES[tid]
		var f: Dictionary = Lore.FACTIONS[String(t["faction"])]
		var col := Color.html(String(f["color"]))
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 78)
		btn.add_theme_stylebox_override("normal", _box(CARD_BG, col.darkened(0.35), 2, 10, 12, 8))
		btn.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.08), col, 2, 10, 12, 8))
		btn.add_theme_stylebox_override("pressed", _box(CARD_BG.darkened(0.08), col, 2, 10, 12, 8))
		btn.mouse_entered.connect(func() -> void: audio.play_ui_hover())
		btn.pressed.connect(func() -> void:
			audio.play_ui_click()
			_expanded_trace_id = tid
			_rebuild_codex()
		)
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.offset_right = -12
		row.offset_top = 8
		row.offset_bottom = -8
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		btn.add_child(row)

		var art_path := "res://assets/journal/" + String(t["art"])
		if ResourceLoader.exists(art_path):
			var thumb := TextureRect.new()
			thumb.texture = load(art_path)
			thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			thumb.custom_minimum_size = Vector2(68, 48) if narrow else Vector2(92, 60)
			thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(thumb)

		var txt := VBoxContainer.new()
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt.add_theme_constant_override("separation", 2)
		row.add_child(txt)
		txt.add_child(_label("%s  •  %s" % [String(f["label"]), String(t["author"])], 11, col))
		txt.add_child(_label(String(t["title"]), 15 if narrow else 16, TEXT))
		var teas := _label(String(t["teaser"]), 12 if narrow else 13, MUTED)
		teas.clip_text = true
		teas.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		txt.add_child(teas)

		if not narrow:
			row.add_child(_label("Read →", 13, GOLD))
		codex_content.add_child(btn)


func _build_bestiary_view() -> void:
	var narrow := _is_narrow()
	var sub := _label("Monster Almanac — creatures & hazards encountered across your delves. Tap an entry for lore, tactics & trivia.", 13, MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_sub_bar.add_child(sub)

	if _expanded_bestiary_id != "" and Bestiary.ENTRIES.has(_expanded_bestiary_id):
		var e: Dictionary = Bestiary.ENTRIES[_expanded_bestiary_id]
		var col := Bestiary.color_of(_expanded_bestiary_id)
		var st: Dictionary = _bestiary_stats.get(_expanded_bestiary_id, {})

		var back := _button("← Back to Almanac", MUTED, 14)
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back.pressed.connect(func() -> void:
			audio.play_ui_click()
			_expanded_bestiary_id = ""
			_rebuild_codex()
		)
		codex_content.add_child(back)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box(PARCHMENT_BG, col, 2, 12, 14 if narrow else 22, 14 if narrow else 18))
		var layout_box: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
		layout_box.add_theme_constant_override("separation", 14 if narrow else 22)
		card.add_child(layout_box)

		var left := VBoxContainer.new()
		left.custom_minimum_size = Vector2(0 if narrow else 180, 0)
		left.add_theme_constant_override("separation", 8)
		layout_box.add_child(left)
		var portrait_box := PanelContainer.new()
		portrait_box.add_theme_stylebox_override("panel", _box(PILL_BG, col.darkened(0.25), 2, 12, 16, 16))
		var port := _sprite_rect(String(e["sprite"]), 76 if narrow else 96)
		if port != null:
			port.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			portrait_box.add_child(port)
		left.add_child(portrait_box)
		left.add_child(_label(String(e["category"]), 12, col, true))
		left.add_child(_label("Encountered: %d" % int(st.get("seen", 0)), 13, TEXT, true))
		left.add_child(_label("Slain: %d  •  Cornered: %d" % [int(st.get("slain", 0)), int(st.get("cornered", 0))], 13, EMERALD, true))
		if int(st.get("stolen", 0)) > 0:
			left.add_child(_label("Gold Stolen: %dg" % int(st.get("stolen", 0)), 13, GOLD, true))

		var right := VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.add_theme_constant_override("separation", 10)
		layout_box.add_child(right)
		var bname := _label(String(e["name"]), 22 if narrow else 26, col)
		bname.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(bname)
		var bstats := _label(String(e["stats"]), 13 if narrow else 14, GOLD)
		bstats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(bstats)

		right.add_child(_label("ECOLOGY & LORE", 12, MUTED))
		var lore_l := _label(String(e["lore"]), 14, TEXT)
		lore_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(lore_l)

		right.add_child(_label("HOW TO BEAT", 12, EMERALD))
		var tip_l := _label(String(e["tips"]), 14, Color("d8ffe8"))
		tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(tip_l)

		var fun_box := PanelContainer.new()
		fun_box.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.35), 2, 8, 12, 8))
		var fun_v := VBoxContainer.new()
		fun_v.add_theme_constant_override("separation", 3)
		fun_v.add_child(_label("WEIRD FIELD NOTE", 11, GOLD))
		var fun_l := _label(String(e["fun_fact"]), 13, Color("ffeeb5"))
		fun_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fun_v.add_child(fun_l)
		fun_box.add_child(fun_v)
		right.add_child(fun_box)
		codex_content.add_child(card)
		return

	# Compact Bestiary Grid (1 column on phones, 2 columns on desktop!)
	var grid := GridContainer.new()
	grid.columns = 1 if narrow else 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_content.add_child(grid)

	for bid: String in Bestiary.ORDER:
		var e: Dictionary = Bestiary.ENTRIES[bid]
		var col := Bestiary.color_of(bid)
		var known := _bestiary_stats.has(bid)
		var st: Dictionary = _bestiary_stats.get(bid, {})

		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.disabled = not known
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 74)
		btn.add_theme_stylebox_override("normal", _box(CARD_BG, col.darkened(0.35), 2, 10, 10, 6))
		btn.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.08), col, 2, 10, 10, 6))
		btn.add_theme_stylebox_override("disabled", _box(PILL_BG, Color("2b2538"), 2, 10, 10, 6))
		if known:
			btn.mouse_entered.connect(func() -> void: audio.play_ui_hover())
			btn.pressed.connect(func() -> void:
				audio.play_ui_click()
				_expanded_bestiary_id = bid
				_rebuild_codex()
			)
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.offset_right = -10
		row.offset_top = 8
		row.offset_bottom = -8
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		btn.add_child(row)

		var ic := _sprite_rect(String(e["sprite"]), 44)
		if ic != null:
			if not known:
				ic.modulate = Color(0.08, 0.06, 0.12, 0.9)
			row.add_child(ic)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 2)
		row.add_child(vb)
		if known:
			vb.add_child(_label("%s  •  Slain: %d" % [String(e["category"]), int(st.get("slain", 0))], 11, col))
			vb.add_child(_label(String(e["name"]), 16, TEXT))
			var sl := _label(String(e["stats"]), 12, MUTED)
			sl.clip_text = true
			sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			vb.add_child(sl)
		else:
			vb.add_child(_label(String(e["category"]), 11, MUTED))
			vb.add_child(_label("??? — Undiscovered", 15, MUTED))
			vb.add_child(_label("Encounter in the dungeon to record.", 12, MUTED.darkened(0.25)))
		grid.add_child(btn)


# --- RunController signals ---------------------------------------------------

func _on_notified(text: String, pos: Vector2i, color: Color) -> void:
	_set_message(text, color)
	if pos.x >= 0:
		board_view.add_float(text, pos, color)


func _on_sfx_event(kind: String, pos: Vector2i, meta: Dictionary) -> void:
	audio.handle_game_event(kind, meta)
	board_view.trigger_vfx(kind, pos, meta)
	if kind in ["coin", "treasure", "shop_buy", "shop_sell", "floor_clear", "goblin_steal", "goblin_die"]:
		_gold_pop = 1.0

	# Reactive Background "BANG!" cues!
	match kind:
		"reveal":
			var n: int = meta.get("positions", []).size()
			if n >= 5:
				_react_bg(CYAN, 0.45, 0.55, 0.35)
			else:
				_react_bg(ACCENT.lightened(0.2), 0.16, 0.22, 0.10)
		"slime_die":
			_react_bg(EMERALD, 0.72, 0.80, 0.55)
		"goblin_die":
			_react_bg(GOLD, 0.82, 0.90, 0.65)
		"goblin_burrow":
			_react_bg(RUBY, 0.92, 0.95, -0.85)
		"goblin_bribe":
			_react_bg(ACCENT, 0.85, 0.92, -0.60)
		"relic_pilfer":
			_react_bg(Color("ff5a8a"), 0.88, 0.90, -0.75)
		"anvil_forge":
			_react_bg(GOLD, 0.90, 0.95, 0.80)
		"legendary_buy":
			_react_bg(ACCENT.lightened(0.25), 0.95, 1.0, 0.95)
		"treasure", "vault_open":
			_react_bg(GOLD, 0.85, 0.95, 0.70)
		"mine", "cinder_burst":
			_react_bg(RUBY, 1.0, 1.0, -0.95)
		"trap":
			_react_bg(RUBY, 0.85, 0.90, -0.70)
		"frost_freeze":
			_react_bg(CYAN, 0.75, 0.85, -0.45)
		"venom_spore":
			_react_bg(ACCENT, 0.55, 0.65, 0.30)
		"bone_crack", "shield_block":
			_react_bg(Color("dce6ff"), 0.65, 0.75, 0.40)
		"trace_found":
			_react_bg(Color("e0b3ff"), 0.68, 0.78, 0.45)
		"floor_clear", "victory":
			_react_bg(GOLD, 0.95, 1.0, 0.90)


func _on_relic_triggered(id: String) -> void:
	audio.play_relic_pop()
	if _relic_chips.has(id) and is_instance_valid(_relic_chips[id]):
		var chip: Control = _relic_chips[id]
		chip.pivot_offset = chip.size * 0.5
		var tw := create_tween()
		tw.tween_property(chip, "scale", Vector2(1.20, 1.20), 0.09).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(chip, "modulate", Color(1.45, 1.38, 1.15), 0.09)
		tw.tween_property(chip, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(chip, "modulate", Color.WHITE, 0.18)


func _on_damaged(amount: int) -> void:
	board_view.shake(7.0 + amount * 4.0)
	_react_bg(RUBY, 0.90, 0.95, -0.75)
	flash.color.a = 0.38
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.45)


func _on_state_changed(state: int) -> void:
	selected_ability = ""
	match state:
		RunController.State.PICK_START:
			_apply_palette(FLOOR_PALETTES[0], false)
			audio.play_floor_bgm(0)
			_show_pick("Choose a Starting Relic", "Your company is missing. Claim one relic before clearing Floor 1.", false)
		RunController.State.PLAYING:
			overlay.visible = false
			board_view.clear_effects()
			board_view.reset_view()
			var pal: Array = FLOOR_PALETTES[clampi(run.floor_index, 0, FLOOR_PALETTES.size() - 1)]
			_apply_palette(pal, false)
			audio.play_floor_bgm(run.floor_index)
		RunController.State.REWARD:
			_show_pick("Floor %d Cleared!" % (run.floor_index + 1), "Claim one spoil — or skip for extra gold before visiting the Peddler.", true)
		RunController.State.SHOP:
			_apply_palette(SHOP_PALETTE, false)
			audio.play_bgm("shop")
			_show_shop()
		RunController.State.GAME_OVER:
			await get_tree().create_timer(1.0).timeout
			if run.state == RunController.State.GAME_OVER:
				_show_end(false)
		RunController.State.VICTORY:
			await get_tree().create_timer(0.75).timeout
			if run.state == RunController.State.VICTORY:
				_show_end(true)
	_refresh()


func _apply_palette(pal: Array, instant: bool) -> void:
	var mat := swirl_rect.material as ShaderMaterial
	if mat == null:
		return
	if instant:
		mat.set_shader_parameter("color_1", pal[0])
		mat.set_shader_parameter("color_2", pal[1])
		mat.set_shader_parameter("color_3", pal[2])
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(c: Color) -> void: mat.set_shader_parameter("color_1", c), mat.get_shader_parameter("color_1"), pal[0], 0.85)
	tw.tween_method(func(c: Color) -> void: mat.set_shader_parameter("color_2", c), mat.get_shader_parameter("color_2"), pal[1], 0.85)
	tw.tween_method(func(c: Color) -> void: mat.set_shader_parameter("color_3", c), mat.get_shader_parameter("color_3"), pal[2], 0.85)


# --- HUD ---------------------------------------------------------------------

func _refresh() -> void:
	hearts.set_values(run.hp, run.max_hp)
	barrier_badge.visible = run.aegis_barrier
	var in_run := run.board != null
	floor_label.text = "F%d/%d %s" % [run.floor_index + 1, run.floor_count(), run.floor_name()]
	mines_label.text = "%d" % (run.board.dangers_left() if in_run else 0)
	keys_label.text = "%d" % run.keys
	_update_flag_buttons()
	if board_view != null:
		_on_zoom_changed(board_view.get_zoom())
	var nxt_int := run.interest_preview()
	interest_label.text = "+%dg" % nxt_int
	gold_pill.tooltip_text = "Gold: %dg\nInterest at floor clear: +1g per %dg held (max +%dg).\nCurrent payout: +%dg." % [
		run.gold, run.interest_step(), run.interest_cap(), nxt_int,
	]
	_sync_discovered_items()
	_autosave_if_active(false)
	_update_codex_buttons()
	_rebuild_abilities()
	_rebuild_relics()
	if run.state == RunController.State.SHOP and overlay.visible:
		_show_shop()
	board_view.preview = selected_ability
	board_view.queue_redraw()


func _rebuild_abilities() -> void:
	for ch in ability_box.get_children():
		ch.queue_free()
	for id in run.relics:
		if not Relics.is_active(id):
			continue
		var n := int(run.charges.get(id, 0))
		var short_name := String(Relics.DEFS[id]["name"]).split(" ")[0]
		var plus := " +1" if run.is_upgraded(id) else ""
		var b := _button("%s%s (%d)" % [short_name, plus, n], Relics.color_of(id), 13)
		b.toggle_mode = not Relics.is_self_cast(id)
		b.button_pressed = selected_ability == id
		b.disabled = n <= 0 or run.state != RunController.State.PLAYING
		var desc := String(Relics.DEFS[id]["up_desc"]) if run.is_upgraded(id) and Relics.DEFS[id].has("up_desc") else String(Relics.DEFS[id]["desc"])
		b.tooltip_text = "%s%s\n%s" % [String(Relics.DEFS[id]["name"]), plus, desc]
		b.pressed.connect(_on_ability_pressed.bind(id))
		ability_box.add_child(b)


func _rebuild_relics() -> void:
	_relic_chips.clear()
	for ch in relic_box.get_children():
		ch.queue_free()
	if run.relics.is_empty():
		relic_box.add_child(_label("none yet", 13, MUTED))
		return
	var in_shop := run.state == RunController.State.SHOP
	for id in run.relics:
		var up := run.is_upgraded(id)
		var col := GOLD if up else Relics.color_of(id)
		var sell_val := Relics.sell_value(id, up)
		var chip := Button.new()
		chip.focus_mode = Control.FOCUS_NONE
		chip.disabled = not in_shop
		var border := GOLD if (in_shop or up) else col.darkened(0.2)
		chip.add_theme_stylebox_override("normal", _box(CARD_BG, border, 2, 7, 8, 3))
		chip.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), GOLD, 2, 7, 8, 3))
		chip.add_theme_stylebox_override("pressed", _box(CARD_BG.darkened(0.1), GOLD, 2, 7, 8, 3))
		chip.add_theme_stylebox_override("disabled", _box(CARD_BG, border if up else col.darkened(0.25), 2, 7, 8, 3))
		var tip := String(Relics.DEFS[id]["desc"])
		if up and Relics.DEFS[id].has("up_desc"):
			tip += "\n★ MASTERWORK " + String(Relics.DEFS[id]["up_desc"])
		chip.tooltip_text = tip + ("\n\nClick to sell for +%dg!" % sell_val if in_shop else "")
		if in_shop:
			chip.mouse_entered.connect(func() -> void: audio.play_ui_hover())
			chip.pressed.connect(func() -> void: run.sell_relic(id))

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 5)
		var icon := _sprite_rect("relic_" + id + ".png", 18)
		if icon != null:
			row.add_child(icon)
		var base_name := ("★ " if up else "") + String(Relics.DEFS[id]["name"]) + (" +1" if up else "")
		var txt := "%s (+%dg)" % [base_name, sell_val] if in_shop else base_name
		row.add_child(_label(txt, 13, GOLD if (in_shop or up) else col))
		chip.add_child(row)
		chip.custom_minimum_size = Vector2(maxf(104.0, txt.length() * 7.6 + 34.0), 30.0)
		row.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		relic_box.add_child(chip)
		_relic_chips[id] = chip


func _set_message(text: String, color: Color) -> void:
	message_label.text = text
	message_label.add_theme_color_override("font_color", color)


# --- Overlay screens ---------------------------------------------------------

func _show_title() -> void:
	_clear_overlay()
	var narrow := _is_narrow()
	var crest := HBoxContainer.new()
	crest.alignment = BoxContainer.ALIGNMENT_CENTER
	crest.add_theme_constant_override("separation", 8 if narrow else 14)
	var i1 := _sprite_rect("mine.png", 30 if narrow else 44)
	var i2 := _sprite_rect("goblin_raider.png", 30 if narrow else 44)
	if i1 != null:
		crest.add_child(i1)
	crest.add_child(_label("DELVESWEEPER", 30 if narrow else 52, GOLD, true))
	if i2 != null:
		crest.add_child(i2)
	overlay_box.add_child(crest)
	var sub := _label("a medieval dungeon roguelike minesweeper  •  8 floors", 14 if narrow else 18, ACCENT.lightened(0.25), true)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(sub)
	overlay_box.add_child(_spacer(4))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.45), 2, 10, 12 if narrow else 18, 10 if narrow else 12))
	var rules := VBoxContainer.new()
	rules.add_theme_constant_override("separation", 5)
	for line: String in HOW_TO:
		var rl := _label("•  " + line, 12 if narrow else 14, TEXT)
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rules.add_child(rl)
	box.add_child(rules)
	overlay_box.add_child(box)
	overlay_box.add_child(_spacer(6))
	var btn_row := HFlowContainer.new()
	btn_row.alignment = FlowContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("h_separation", 12)
	btn_row.add_theme_constant_override("v_separation", 10)

	var save_sum := SaveManager.get_summary()
	if not save_sum.is_empty():
		var cont_txt := "▶ Continue — F%d • %d/%d HP • %dg" % [
			int(save_sum["floor_index"]) + 1,
			int(save_sum["hp"]),
			int(save_sum["max_hp"]),
			int(save_sum["gold"]),
		] if narrow else "▶ Continue Run — F%d (%s) • %d/%d HP • %dg" % [
			int(save_sum["floor_index"]) + 1,
			String(save_sum["floor_name"]),
			int(save_sum["hp"]),
			int(save_sum["max_hp"]),
			int(save_sum["gold"]),
		]
		var cont := _button(cont_txt, EMERALD, 15 if narrow else 18)
		cont.custom_minimum_size = Vector2(310 if narrow else 460, 48 if narrow else 52)
		cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cont.pressed.connect(func() -> void:
			audio.play_ui_click()
			intro_played = true
			SaveManager.load_run(run)
		)
		overlay_box.add_child(cont)
		overlay_box.add_child(_spacer(4))

	var start := _button("New Delve" if not save_sum.is_empty() else "Descend Into the Crypt", GOLD, 17 if narrow else 20)
	start.custom_minimum_size = Vector2(210 if narrow else 260, 46 if narrow else 50)
	start.pressed.connect(func() -> void:
		audio.play_ui_click()
		SaveManager.clear_save()
		_begin_with_intro(false)
	)
	btn_row.add_child(start)
	var replay := _button("Watch Anime Intro", ACCENT, 15 if narrow else 16)
	replay.custom_minimum_size = Vector2(180 if narrow else 205, 46 if narrow else 50)
	replay.pressed.connect(func() -> void:
		audio.play_ui_click()
		_begin_with_intro(true)
	)
	btn_row.add_child(replay)
	overlay_box.add_child(btn_row)


func _show_pick(title: String, subtitle: String, show_cashout: bool) -> void:
	_clear_overlay()
	var narrow := _is_narrow()
	var tl := _label(title, 24 if narrow else 34, GOLD if show_cashout else ACCENT.lightened(0.15), true)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(tl)
	var sl := _label(subtitle, 13 if narrow else 15, MUTED, true)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(sl)

	if show_cashout and not run.last_cashout.is_empty():
		var co := run.last_cashout
		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_CENTER
		pill.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.3), 2, 10, 12 if narrow else 18, 8))
		var hbox := HFlowContainer.new()
		hbox.alignment = FlowContainer.ALIGNMENT_CENTER
		hbox.add_theme_constant_override("h_separation", 14)
		hbox.add_theme_constant_override("v_separation", 4)
		hbox.add_child(_label("Floor Bonus: +%dg" % int(co["floor_bonus"]), 14 if narrow else 15, GOLD))
		hbox.add_child(_label("Interest: +%dg" % int(co["interest"]), 14 if narrow else 15, EMERALD if int(co["interest"]) > 0 else MUTED))
		if bool(co["flawless"]):
			hbox.add_child(_label("Flawless! +%dg" % int(co["flawless_bonus"]), 14 if narrow else 15, CYAN))
		hbox.add_child(_label("Total: +%dg" % int(co["total"]), 15 if narrow else 16, Color("fff3a8")))
		pill.add_child(hbox)
		overlay_box.add_child(pill)

	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 10 if narrow else 16)
	row.add_theme_constant_override("v_separation", 10 if narrow else 14)
	for i in run.reward_options.size():
		row.add_child(_foil_card(run.reward_options[i], false, -1, false, func() -> void:
			audio.play_ui_click()
			run.choose_reward(i)
		, float(i) * 0.35))
	overlay_box.add_child(row)

	if show_cashout:
		var skip := _button("Skip Spoils & Pocket +%dg  →  Visit Shop" % RunController.SKIP_REWARD_GOLD, GOLD, 14 if narrow else 15)
		skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		skip.pressed.connect(func() -> void:
			audio.play_ui_click()
			run.skip_reward()
		)
		overlay_box.add_child(_spacer(2))
		overlay_box.add_child(skip)


func _show_shop() -> void:
	_clear_overlay()
	var narrow := _is_narrow()
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	var icon := _sprite_rect("icon_gold.png", 24 if narrow else 30)
	if icon != null:
		head.add_child(icon)
	var title_txt := "THE PEDDLER'S BLACK MARKET" if not run.shop_legendary.is_empty() else "THE PEDDLER'S CAMP"
	head.add_child(_label(title_txt, 20 if narrow else 28, ACCENT.lightened(0.25) if not run.shop_legendary.is_empty() else GOLD, true))
	overlay_box.add_child(head)

	var disc := "35% OFF!" if run.is_upgraded("merchant_ledger") else "25% OFF!"
	var info_line := "Gold: %dg   •   Next Interest: +%dg (max +%dg at %dg)" % [
		run.gold, run.interest_preview(), run.interest_cap(), run.interest_cap() * run.interest_step(),
	]
	if run.has_relic("merchant_ledger"):
		info_line += "   •   Ledger: " + disc
	var info_lbl := _label(info_line, 13 if narrow else 14, Color("ffe399"), true)
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(info_lbl)

	# Main Wares Shelf: 2 Relics + 2 Supplies + C3 Black Market Legendary Pedestal (Floors 5-8)!
	var shelf := HFlowContainer.new()
	shelf.alignment = FlowContainer.ALIGNMENT_CENTER
	shelf.add_theme_constant_override("h_separation", 8 if narrow else 10)
	shelf.add_theme_constant_override("v_separation", 8 if narrow else 10)
	for i in run.shop_relics.size():
		var item: Dictionary = run.shop_relics[i]
		shelf.add_child(_foil_card(item["id"], false, int(item["cost"]), bool(item["sold"]), func() -> void:
			run.buy_shop_relic(i)
		, float(i) * 0.4))
	for i in run.shop_supplies.size():
		var item: Dictionary = run.shop_supplies[i]
		shelf.add_child(_foil_card(item["id"], true, int(item["cost"]), bool(item["sold"]), func() -> void:
			run.buy_shop_supply(i)
		, 0.8 + float(i) * 0.4))
	if not run.shop_legendary.is_empty():
		var leg: Dictionary = run.shop_legendary
		var leg_card := _foil_card(String(leg["id"]), false, int(leg["cost"]), bool(leg["sold"]), func() -> void:
			run.buy_shop_legendary()
		, 1.8)
		shelf.add_child(leg_card)
	overlay_box.add_child(shelf)

	# C2: MERCHANT'S ANVIL — Forge any owned Relic into a +1 Masterwork!
	var upg_list := run.upgradeable_relics()
	if not upg_list.is_empty():
		var anvil_panel := PanelContainer.new()
		anvil_panel.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.28), 2, 10, 12, 8))
		var av := VBoxContainer.new()
		av.add_theme_constant_override("separation", 6)
		anvil_panel.add_child(av)
		var albl := _label("⚒ MERCHANT'S ANVIL — Forge Owned Relics to Masterwork +1", 12 if narrow else 13, GOLD, true)
		albl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		av.add_child(albl)
		var a_scroll := ScrollContainer.new()
		a_scroll.custom_minimum_size = Vector2(0, 44)
		a_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		a_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		av.add_child(a_scroll)
		var a_row := HBoxContainer.new()
		a_row.add_theme_constant_override("separation", 8)
		a_scroll.add_child(a_row)
		for rid in upg_list:
			var cost := run.anvil_cost(rid)
			var can_pay := run.gold >= cost
			var btn := Button.new()
			btn.focus_mode = Control.FOCUS_NONE
			btn.disabled = not can_pay
			var bcol := GOLD if can_pay else RUBY.darkened(0.3)
			btn.add_theme_stylebox_override("normal", _box(CARD_BG, bcol, 2, 8, 10, 4))
			btn.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), GOLD.lightened(0.15), 2, 8, 10, 4))
			btn.add_theme_stylebox_override("disabled", _box(CARD_BG.darkened(0.35), Color("3c344a"), 2, 8, 10, 4))
			btn.tooltip_text = "%s → %s +1 (%dg)\n%s" % [
				Relics.DEFS[rid]["name"], Relics.DEFS[rid]["name"], cost, String(Relics.DEFS[rid]["up_desc"])
			]
			if can_pay:
				btn.mouse_entered.connect(func() -> void: audio.play_ui_hover())
				btn.pressed.connect(func() -> void: run.forge_relic(rid))
			var brow := HBoxContainer.new()
			brow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			brow.add_theme_constant_override("separation", 6)
			var ric := _sprite_rect("relic_" + rid + ".png", 20)
			if ric != null:
				brow.add_child(ric)
			var ftxt := "⚒ %s +1  (%dg)" % [Relics.DEFS[rid]["name"], cost]
			brow.add_child(_label(ftxt, 13, GOLD if can_pay else MUTED))
			btn.add_child(brow)
			btn.custom_minimum_size = Vector2(maxf(168.0, ftxt.length() * 7.8 + 38.0), 36.0)
			brow.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			a_row.add_child(btn)
		overlay_box.add_child(anvil_panel)

	var actions := HFlowContainer.new()
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("h_separation", 12)
	actions.add_theme_constant_override("v_separation", 8)
	var rcost := run.reroll_cost()
	var reroll_txt := "Reroll Wares (FREE!)" if rcost == 0 else "Reroll Wares (%dg)" % rcost
	var reroll := _button(reroll_txt, CYAN, 14 if narrow else 15)
	reroll.disabled = run.gold < rcost
	reroll.custom_minimum_size = Vector2(180 if narrow else 205, 40)
	reroll.pressed.connect(func() -> void: run.reroll_shop())
	actions.add_child(reroll)

	var next_idx := run.floor_index + 1
	var next_name: String = RunController.FLOOR_NAMES[clampi(next_idx, 0, RunController.FLOOR_NAMES.size() - 1)]
	var descend := _button("Descend to Floor %d: %s  →" % [next_idx + 1, next_name], EMERALD, 14 if narrow else 16)
	descend.custom_minimum_size = Vector2(260 if narrow else 315, 40)
	descend.pressed.connect(func() -> void:
		audio.play_ui_click()
		run.leave_shop()
	)
	actions.add_child(descend)
	overlay_box.add_child(actions)
	var tip_l := _label("Tip: Tap any owned relic in the bottom bar to sell for 50% gold!", 12, MUTED, true)
	tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(tip_l)


func _show_end(victory: bool) -> void:
	_clear_overlay()
	var narrow := _is_narrow()
	var title := "THE HOLLOW SANCTUM IS CLEARED!" if victory else "FALLEN ON FLOOR %d (%s)" % [run.floor_index + 1, run.floor_name()]
	var tl := _label(title, 24 if narrow else 34, EMERALD if victory else RUBY, true)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(tl)
	var s := run.stats
	var names := PackedStringArray()
	for id in run.relics:
		names.append(Relics.DEFS[id]["name"])
	var lines := [
		"Gold Held: %dg   •   Total Earned: %dg   •   Interest: %dg   •   Stolen by Goblins: %dg" % [run.gold, int(s["gold_earned"]), int(s["interest_earned"]), int(s["gold_stolen"])],
		"Enemies Slain: %d (Goblins: %d)   •   Vaults: %d   •   Traces Found: %d" % [int(s["enemies_slain"]), int(s["goblins_slain"]), int(s["vaults_opened"]), int(s["traces_found"])],
		"Mines Hit: %d   •   Traps Sprung: %d   •   Shop Purchases: %d" % [int(s["mines_hit"]), int(s["traps_hit"]), int(s["items_bought"])],
		"Relics: %s" % (", ".join(names) if not names.is_empty() else "none"),
		"Run Seed: %d" % run.run_seed,
	]
	for line: String in lines:
		var ll := _label(line, 13 if narrow else 15, TEXT, true)
		ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		overlay_box.add_child(ll)
	var again := _button("Delve Again", GOLD, 19 if narrow else 21)
	again.custom_minimum_size = Vector2(220 if narrow else 240, 48 if narrow else 50)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	again.pressed.connect(func() -> void:
		audio.play_ui_click()
		run.start_run()
	)
	overlay_box.add_child(_spacer(6))
	overlay_box.add_child(again)


func _foil_card(id: String, is_supply: bool, price: int, sold: bool, on_press: Callable, phase: float) -> Button:
	var def: Dictionary = Relics.SUPPLIES[id] if is_supply else Relics.DEFS[id]
	var is_leg := (not is_supply) and Relics.is_legendary(id)
	var col := Relics.color_of(id)
	var affordable := price < 0 or run.gold >= price
	var narrow := _is_narrow()
	var card_w := (164.0 if narrow else 184.0) if price >= 0 else (172.0 if narrow else 238.0)
	var card_h := (208.0 if narrow else 222.0) if price >= 0 else (210.0 if narrow else 224.0)

	var b := Button.new()
	b.custom_minimum_size = Vector2(card_w, card_h)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = sold
	b.pivot_offset = Vector2(card_w * 0.5, card_h * 0.5)

	var bg_col := Color("2b1840") if is_leg else CARD_BG
	var border_col := (GOLD if is_leg else col.darkened(0.2)) if affordable else RUBY.darkened(0.4)
	b.add_theme_stylebox_override("normal", _box(bg_col, border_col, 3 if is_leg else 2, 12))
	b.add_theme_stylebox_override("hover", _box(bg_col.lightened(0.10), GOLD if is_leg else col.lightened(0.15), 3, 12))
	b.add_theme_stylebox_override("pressed", _box(bg_col.darkened(0.08), col, 3, 12))
	b.add_theme_stylebox_override("disabled", _box(CARD_BG.darkened(0.42), Color("3a3344"), 2, 12))
	b.pressed.connect(on_press)

	var sheen := ColorRect.new()
	sheen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _foil_shader != null and not sold:
		var smat := ShaderMaterial.new()
		smat.shader = _foil_shader
		smat.set_shader_parameter("sheen_color", GOLD.lightened(0.3) if is_leg else col.lightened(0.4))
		smat.set_shader_parameter("phase_offset", phase)
		smat.set_shader_parameter("hover_boost", 0.35 if is_leg else 0.0)
		sheen.material = smat
		b.mouse_entered.connect(func() -> void:
			audio.play_ui_hover()
			smat.set_shader_parameter("hover_boost", 1.0)
			var tw := create_tween()
			tw.tween_property(b, "scale", Vector2(1.04, 1.04), 0.11).set_ease(Tween.EASE_OUT)
		)
		b.mouse_exited.connect(func() -> void:
			smat.set_shader_parameter("hover_boost", 0.35 if is_leg else 0.0)
			var tw := create_tween()
			tw.tween_property(b, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_OUT)
		)
	else:
		sheen.color = Color(0, 0, 0, 0)
	b.add_child(sheen)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8 if narrow else 10)
	b.add_child(margin)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4 if narrow else 5)
	margin.add_child(box)

	var tag_txt := "★ LEGENDARY" if is_leg else ("SUPPLY" if is_supply else ("ACTIVE RELIC" if Relics.is_active(id) else ("INSTANT" if Relics.is_consumable(id) else String(def.get("rarity", "RELIC")).to_upper())))
	box.add_child(_label(tag_txt, 11, GOLD if is_leg else MUTED, true))

	var sprite_name := ("supply_" if is_supply else "relic_") + id + ".png"
	var icon := _sprite_rect(sprite_name, 40 if narrow else 46)
	if icon != null:
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if sold:
			icon.modulate = Color(0.45, 0.45, 0.5, 0.55)
		box.add_child(icon)

	var nl := _label(String(def["name"]), 13 if narrow else 15, MUTED if sold else (GOLD if is_leg else col), true)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(nl)
	var desc := _label(String(def["desc"]), 11, MUTED if sold else TEXT, true)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(desc)

	if price >= 0:
		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var p_col := MUTED if sold else (GOLD if affordable else RUBY)
		badge.add_theme_stylebox_override("panel", _box(PILL_BG, p_col.darkened(0.25), 2, 7, 12, 3))
		badge.add_child(_label("SOLD" if sold else "%dg" % price, 15, p_col, true))
		box.add_child(badge)

	return b


func _clear_overlay() -> void:
	for ch in overlay_box.get_children():
		overlay_box.remove_child(ch)
		ch.queue_free()
	overlay.visible = true


# --- UI construction (BUG-FIXED responsive layout!) --------------------------

func _build_ui() -> void:
	swirl_rect = ColorRect.new()
	swirl_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	swirl_rect.color = Color("181224")
	if ResourceLoader.exists("res://shaders/dungeon_swirl.gdshader"):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/dungeon_swirl.gdshader")
		swirl_rect.material = mat
	add_child(swirl_rect)

	root_margin = MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.clip_contents = true
	for side: String in ["left", "right", "top", "bottom"]:
		root_margin.add_theme_constant_override("margin_" + side, 12)
	add_child(root_margin)

	var root := VBoxContainer.new()
	root.clip_contents = true
	root.add_theme_constant_override("separation", 6)
	root_margin.add_child(root)

	# Top HUD bar using HFlowContainer so buttons NEVER clip off-screen or shift the board!
	var top := HFlowContainer.new()
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("h_separation", 6)
	top.add_theme_constant_override("v_separation", 5)
	root.add_child(top)

	var hp_pill := PanelContainer.new()
	hp_pill.add_theme_stylebox_override("panel", _box(PILL_BG, RUBY.darkened(0.35), 2, 9, 8, 4))
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 6)
	hearts = HeartsBar.new()
	hearts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(hearts)
	barrier_badge = _label("AEGIS", 12, GOLD)
	barrier_badge.visible = false
	hp_row.add_child(barrier_badge)
	hp_pill.add_child(hp_row)
	top.add_child(hp_pill)

	floor_label = _label("", 14, TEXT)
	top.add_child(_stat_pill("icon_stairs.png", floor_label, ACCENT))

	mines_label = _label("", 15, RUBY.lightened(0.15))
	var mine_pill := _stat_pill("icon_mine.png", mines_label, RUBY)
	mine_pill.tooltip_text = "Unflagged mines & traps remaining"
	top.add_child(mine_pill)

	keys_label = _label("", 15, GOLD)
	var key_pill := _stat_pill("icon_key.png", keys_label, GOLD)
	key_pill.tooltip_text = "Keys for opening locked vaults"
	top.add_child(key_pill)

	gold_pill = PanelContainer.new()
	gold_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	gold_pill.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.2), 2, 9, 8, 4))
	var gbox := HBoxContainer.new()
	gbox.add_theme_constant_override("separation", 5)
	var gicon := _sprite_rect("icon_gold.png", 18)
	if gicon != null:
		gbox.add_child(gicon)
	gold_label = _label("0g", 16, GOLD)
	gbox.add_child(gold_label)
	interest_label = _label("+0g", 12, EMERALD)
	gbox.add_child(interest_label)
	gold_pill.add_child(gbox)
	top.add_child(gold_pill)

	ability_box = HFlowContainer.new()
	ability_box.add_theme_constant_override("h_separation", 6)
	ability_box.add_theme_constant_override("v_separation", 4)
	top.add_child(ability_box)

	flag_button = _button("Flag [F]", RUBY, 13)
	flag_button.toggle_mode = true
	flag_button.toggled.connect(func(pressed: bool) -> void: _set_flag_mode(pressed, true))
	top.add_child(flag_button)

	journal_button = _button("Journal (0) [J]", GOLD, 13)
	journal_button.pressed.connect(func() -> void: _open_or_toggle_codex("journal"))
	top.add_child(journal_button)

	bestiary_button = _button("Almanac (0) [B]", EMERALD, 13)
	bestiary_button.pressed.connect(func() -> void: _open_or_toggle_codex("bestiary"))
	top.add_child(bestiary_button)

	items_button = _button("Items (0) [I]", CYAN, 13)
	items_button.pressed.connect(func() -> void: _open_or_toggle_codex("items"))
	top.add_child(items_button)

	save_button = _button("Save", EMERALD, 13)
	save_button.tooltip_text = "Auto-saves after every turn! Click anytime to save manually."
	save_button.pressed.connect(func() -> void: _autosave_if_active(true))
	top.add_child(save_button)

	music_button = _button("♪ [M]", ACCENT, 13)
	music_button.toggle_mode = true
	music_button.pressed.connect(_toggle_music)
	top.add_child(music_button)

	crt_button = _button("CRT [C]", CYAN, 13)
	crt_button.toggle_mode = true
	crt_button.button_pressed = crt_enabled
	crt_button.pressed.connect(_toggle_crt)
	top.add_child(crt_button)

	# Center board (ALWAYS centered inside full width, clips zoomed board cleanly!)
	board_view = BoardView.new()
	board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_view.clip_contents = true
	root.add_child(board_view)

	# Compact Mobile & Desktop Zoom + Flag Mode Toolbar right below the board!
	zoom_bar_panel = PanelContainer.new()
	zoom_bar_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom_bar_panel.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.45), 1, 9, 8, 4))
	root.add_child(zoom_bar_panel)

	var zflow := HFlowContainer.new()
	zflow.alignment = FlowContainer.ALIGNMENT_CENTER
	zflow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zflow.add_theme_constant_override("h_separation", 8)
	zflow.add_theme_constant_override("v_separation", 4)
	zoom_bar_panel.add_child(zflow)

	var zcontrols := HBoxContainer.new()
	zcontrols.alignment = BoxContainer.ALIGNMENT_CENTER
	zcontrols.add_theme_constant_override("separation", 6)
	zflow.add_child(zcontrols)

	mobile_flag_button = _button("⛏ Dig", ACCENT, 14)
	mobile_flag_button.toggle_mode = true
	mobile_flag_button.custom_minimum_size = Vector2(118, 36)
	mobile_flag_button.toggled.connect(func(pressed: bool) -> void: _set_flag_mode(pressed, true))
	zcontrols.add_child(mobile_flag_button)

	zoom_out_button = _button("−", CYAN, 18)
	zoom_out_button.custom_minimum_size = Vector2(38, 36)
	zoom_out_button.tooltip_text = "Zoom out (−)"
	zoom_out_button.pressed.connect(func() -> void:
		audio.play_ui_click()
		board_view.zoom_out()
	)
	zcontrols.add_child(zoom_out_button)

	zoom_reset_button = _button("100%", GOLD, 13)
	zoom_reset_button.custom_minimum_size = Vector2(64, 36)
	zoom_reset_button.tooltip_text = "Reset zoom & pan to 100% (0)"
	zoom_reset_button.pressed.connect(func() -> void:
		audio.play_ui_click()
		board_view.reset_view()
	)
	zcontrols.add_child(zoom_reset_button)

	zoom_in_button = _button("+", CYAN, 18)
	zoom_in_button.custom_minimum_size = Vector2(38, 36)
	zoom_in_button.tooltip_text = "Zoom in (+)"
	zoom_in_button.pressed.connect(func() -> void:
		audio.play_ui_click()
		board_view.zoom_in()
	)
	zcontrols.add_child(zoom_in_button)

	zoom_hint_label = _label("Pinch or +/− to zoom • Hold tile or 🚩 to flag", 12, MUTED, true)
	zoom_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	zoom_hint_label.tooltip_text = "Pinch with 2 fingers or tap +/− to zoom, drag to pan when zoomed, hold any tile or toggle 🚩 Flag mode to flag."
	zflow.add_child(zoom_hint_label)

	# Dedicated slim Status & Hover Inspector strip (clipped cleanly, NEVER widens root!)
	var status_pill := PanelContainer.new()
	status_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_pill.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.55), 1, 7, 10, 4))
	message_label = _label("", 13, TEXT, true)
	message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_label.clip_text = true
	message_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status_pill.add_child(message_label)
	root.add_child(status_pill)

	# Bottom Relic Dock inside a horizontal ScrollContainer (NEVER overflows even with 15+ relics!)
	var bottom_panel := PanelContainer.new()
	bottom_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_panel.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.45), 2, 9, 10, 5))
	root.add_child(bottom_panel)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	bottom_panel.add_child(bottom)
	bottom.add_child(_label("RELICS:", 12, MUTED))

	var relic_scroll := ScrollContainer.new()
	relic_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relic_scroll.custom_minimum_size = Vector2(0, 34)
	relic_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	relic_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bottom.add_child(relic_scroll)

	relic_box = HBoxContainer.new()
	relic_box.add_theme_constant_override("separation", 6)
	relic_scroll.add_child(relic_box)

	# Floating Illustrated Lore Trace Parchment Toast (non-blocking at top-center!)
	trace_toast = PanelContainer.new()
	trace_toast.visible = false
	trace_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trace_toast.anchor_left = 0.5
	trace_toast.anchor_right = 0.5
	trace_toast.anchor_top = 0.0
	trace_toast.offset_left = -350.0
	trace_toast.offset_right = 350.0
	trace_toast.offset_top = 60.0
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 12)
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trace_toast.add_child(th)
	trace_toast_thumb = TextureRect.new()
	trace_toast_thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	trace_toast_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	trace_toast_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	trace_toast_thumb.custom_minimum_size = Vector2(78, 52)
	trace_toast_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(trace_toast_thumb)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 3)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trace_toast_title = _label("", 13, GOLD)
	trace_toast_body = _label("", 13, TEXT)
	trace_toast_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(trace_toast_title)
	tv.add_child(trace_toast_body)
	th.add_child(tv)
	add_child(trace_toast)

	# Damage flash
	flash = ColorRect.new()
	flash.color = Color(0.95, 0.14, 0.18, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(flash)

	# Primary Overlay (Title, Spoils, Shop, End)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.offset_bottom = -64.0
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	overlay.add_child(center)
	overlay_panel = PanelContainer.new()
	overlay_panel.add_theme_stylebox_override("panel", _box(PANEL_BG, GOLD.darkened(0.25), 3, 16, 26, 20))
	center.add_child(overlay_panel)
	overlay_scroll = ScrollContainer.new()
	overlay_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay_panel.add_child(overlay_scroll)
	overlay_box = VBoxContainer.new()
	overlay_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_box.add_theme_constant_override("separation", 10)
	overlay_scroll.add_child(overlay_box)

	# Unified Illustrated Codex Overlay (Field Journal [J] + Monster Almanac [B])
	codex_overlay = Control.new()
	codex_overlay.visible = false
	codex_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(codex_overlay)
	var jdim := ColorRect.new()
	jdim.color = Color(0.02, 0.01, 0.05, 0.84)
	jdim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	codex_overlay.add_child(jdim)
	var jcenter := CenterContainer.new()
	jcenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	codex_overlay.add_child(jcenter)
	codex_panel = PanelContainer.new()
	codex_panel.custom_minimum_size = Vector2(840, 580)
	codex_panel.add_theme_stylebox_override("panel", _box(PANEL_BG, GOLD.darkened(0.2), 3, 16, 22, 18))
	jcenter.add_child(codex_panel)
	var jroot := VBoxContainer.new()
	jroot.add_theme_constant_override("separation", 10)
	codex_panel.add_child(jroot)

	var jhead := HFlowContainer.new()
	jhead.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jhead.add_theme_constant_override("h_separation", 8)
	jhead.add_theme_constant_override("v_separation", 6)
	codex_tab_journal = _button("Field Journal [J]", GOLD, 15)
	codex_tab_journal.toggle_mode = true
	codex_tab_journal.pressed.connect(func() -> void:
		audio.play_ui_click()
		_codex_tab = "journal"
		_expanded_trace_id = ""
		_rebuild_codex()
	)
	jhead.add_child(codex_tab_journal)

	codex_tab_bestiary = _button("Monster Almanac [B]", EMERALD, 15)
	codex_tab_bestiary.toggle_mode = true
	codex_tab_bestiary.pressed.connect(func() -> void:
		audio.play_ui_click()
		_codex_tab = "bestiary"
		_expanded_bestiary_id = ""
		_rebuild_codex()
	)
	jhead.add_child(codex_tab_bestiary)

	codex_tab_items = _button("Item Vault [I]", CYAN, 15)
	codex_tab_items.toggle_mode = true
	codex_tab_items.pressed.connect(func() -> void:
		audio.play_ui_click()
		_codex_tab = "items"
		_expanded_item_id = ""
		_rebuild_codex()
	)
	jhead.add_child(codex_tab_items)

	var jclose := _button("Close [Esc]", RUBY, 14)
	jclose.pressed.connect(_close_codex)
	jhead.add_child(jclose)
	jroot.add_child(jhead)

	codex_sub_bar = HFlowContainer.new()
	codex_sub_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_sub_bar.add_theme_constant_override("h_separation", 8)
	codex_sub_bar.add_theme_constant_override("v_separation", 6)
	jroot.add_child(codex_sub_bar)

	var jscroll := ScrollContainer.new()
	jscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	jscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	jroot.add_child(jscroll)
	codex_content = VBoxContainer.new()
	codex_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_content.add_theme_constant_override("separation", 8)
	jscroll.add_child(codex_content)

	# Topmost CRT scanline & vignette overlay
	crt_rect = ColorRect.new()
	crt_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crt_rect.color = Color(0, 0, 0, 0)
	if ResourceLoader.exists("res://shaders/crt_overlay.gdshader"):
		var cmat := ShaderMaterial.new()
		cmat.shader = load("res://shaders/crt_overlay.gdshader")
		cmat.set_shader_parameter("enabled", 1.0 if crt_enabled else 0.0)
		crt_rect.material = cmat
	add_child(crt_rect)


func _stat_pill(icon_name: String, lbl: Label, accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.add_theme_stylebox_override("panel", _box(PILL_BG, accent.darkened(0.35), 2, 9, 8, 4))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	var ic := _sprite_rect(icon_name, 18)
	if ic != null:
		hb.add_child(ic)
	hb.add_child(lbl)
	p.add_child(hb)
	return p


func _sprite_rect(filename: String, sz: int) -> TextureRect:
	var path := "res://assets/sprites/" + filename
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	var tex: Texture2D = _tex_cache[path]
	if tex == null:
		return null
	var tr := TextureRect.new()
	tr.texture = tex
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _label(text: String, font_size: int, color: Color, centered: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(text: String, accent: Color, font_size: int = 15) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", MUTED.darkened(0.35))
	b.add_theme_stylebox_override("normal", _box(CARD_BG, accent.darkened(0.3), 2, 8, 10, 6))
	b.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), accent, 2, 8, 10, 6))
	b.add_theme_stylebox_override("pressed", _box(accent.darkened(0.45), accent, 2, 8, 10, 6))
	b.add_theme_stylebox_override("disabled", _box(CARD_BG.darkened(0.32), CARD_BG, 2, 8, 10, 6))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			audio.play_ui_hover()
	)
	return b


func _box(bg: Color, border: Color, border_w: int, radius: int, pad_x: int = 0, pad_y: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
