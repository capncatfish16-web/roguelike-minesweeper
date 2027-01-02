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
	[Color("381030"), Color("6e1c4a"), Color("110514")], # 4: BOSS 1 — Shattered Vault of Chains (Vaelkor)
	[Color("1e2c1a"), Color("4c2f59"), Color("09100a")], # 5: Fungal Warren
	[Color("3b161b"), Color("69271e"), Color("140709")], # 6: Cinder Forge
	[Color("26232e"), Color("474038"), Color("0b0a0e")], # 7: Sunken Ossuary
	[Color("3b2410"), Color("784414"), Color("140a05")], # 8: BOSS 2 — The Harmonic Quarry (Kragmora)
	[Color("201038"), Color("5c1f7a"), Color("090412")], # 9: Eclipse Gallery
	[Color("2b182e"), Color("572638"), Color("0e0712")], # 10: Shattered Bastion
	[Color("171130"), Color("3d1b5c"), Color("06040f")], # 11: Threshold of the Hollow
	[Color("2a0b24"), Color("611430"), Color("08030c")], # 12: FINAL BOSS — The Hollow Sanctum (Sovereign)
]
const SHOP_PALETTE := [Color("3a2214"), Color("633818"), Color("140b07")]

const HOW_TO := [
	"Left-click: reveal a tile, attack an enemy, open a vault, chord a number, or tap a flag to unflag & reveal.",
	"Right-click: flag mines OR place tactical marker flags on cleared tiles.  [F] flag  [J] journal  [B] almanac  [I] items.",
	"12 Floors with 3 punishing Boss Arenas (Floors 4, 8, 12), 6 Slime variants & 5 Goblin archetypes.",
	"Hover any card or relic for auto-keyword popovers; Right-click (or tap [i]) to inspect Masterwork +1 & Lore!",
	"Toggle ECO 30 anytime for cool, battery-friendly mobile play  •  [M] music  [C] CRT  [Esc] cancel.",
]

const OutroCutsceneScript := preload("res://scripts/outro_cutscene.gd")
const ChangelogScript := preload("res://scripts/changelog_data.gd")
const MOBILE_ACTIVE_LABELS := {
	"scanner": "Scan",
	"aegis_buckler": "Aegis",
	"defuser": "Defuse",
	"sovereign_hourglass": "Clock",
	"war_horn": "Horn",
}

var run := RunController.new()
var audio: AudioManager
var intro: IntroCutscene
var outro: Control
var swirl_rect: ColorRect
var crt_rect: ColorRect
var board_view: BoardView
var hearts: HeartsBar
var compact_hp_row: HBoxContainer
var compact_hp_label: Label
var barrier_badge: Label
var hp_pill: PanelContainer
var floor_pill: PanelContainer
var mine_pill: PanelContainer
var key_pill: PanelContainer
var floor_label: Label
var mines_label: Label
var keys_label: Label
var gold_label: Label
var interest_label: Label
var gold_pill: PanelContainer
var status_pill: PanelContainer
var bottom_panel: PanelContainer
var relic_scroll: ScrollContainer
var relics_title_label: Label
var message_label: Label
var flag_button: Button
var mobile_flag_button: Button
var recall_flags_button: Button
var zoom_controls_box: HBoxContainer
var zoom_out_button: Button
var zoom_reset_button: Button
var zoom_in_button: Button
var zoom_hint_label: Label
var zoom_bar_panel: PanelContainer
var root_margin: MarginContainer
var root_vbox: VBoxContainer
var top_flow: HFlowContainer
var mobile_row2: HBoxContainer
var mobile_ability_scroll: ScrollContainer
var mobile_ability_box: HBoxContainer
var mobile_floor_name_label: Label
var mobile_menu_button: Button
var overlay_panel: PanelContainer
var overlay_scroll: ScrollContainer
var codex_panel: PanelContainer
var journal_button: Button
var bestiary_button: Button
var items_button: Button
var save_button: Button
var eco_button: Button
var music_button: Button
var crt_button: Button
var ability_box: HFlowContainer
var relic_box: HBoxContainer
var flash: ColorRect
var overlay: Control
var overlay_box: VBoxContainer
var _overlay_mode := "title"
var trace_toast: PanelContainer
var trace_toast_thumb: TextureRect
var trace_toast_title: Label
var trace_toast_body: Label

# Boss HUD Strip & Dramatic Boss/Spell/Defeat Banner
var boss_hud_panel: PanelContainer
var boss_hud_top_row: HBoxContainer
var boss_hud_name: Label
var boss_hud_phase: Label
var boss_hp_wrap: Control
var boss_hud_hp_bar: ProgressBar
var boss_hud_hp_text: Label
var boss_hud_meta_inline: HBoxContainer
var boss_hud_meta_row: HBoxContainer
var boss_banner: PanelContainer
var boss_banner_tag: Label
var boss_banner_title: Label
var boss_banner_sub: Label
var _boss_banner_timer := 0.0

# Mobile Quick-Menu Modal
var mobile_menu_overlay: Control
var mobile_menu_panel: PanelContainer
var mobile_menu_box: VBoxContainer

# UI-2 Floating Hover Popover + Expanded Item Inspector Modal
var hover_popover: PanelContainer
var hover_popover_box: VBoxContainer
var _hover_active := false
var inspector_overlay: Control
var inspector_panel: PanelContainer
var inspector_box: VBoxContainer

# "What's New" Versioned Changelog Modal
var changelog_overlay: Control
var changelog_panel: PanelContainer
var changelog_box: VBoxContainer
var _past_updates_expanded := false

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
var eco_mode := false
var _eco_pref := -1
var _app_backgrounded := false
var intro_played := false
var _execution_playing := false
var _outro_queued := false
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
	_eco_pref = SaveManager.get_eco_mode_pref()
	eco_mode = _resolve_default_eco_mode()
	crt_enabled = not eco_mode

	audio = AudioManager.new()
	add_child(audio)
	_build_ui()

	intro = IntroCutscene.new()
	intro.finished.connect(_on_intro_finished)
	intro.visibility_changed.connect(func() -> void:
		if intro.visible:
			_hide_changelog()
			_hide_hover_popover()
	)
	add_child(intro)
	move_child(intro, crt_rect.get_index())

	outro = OutroCutsceneScript.new()
	outro.finished.connect(_on_outro_finished)
	outro.visibility_changed.connect(func() -> void:
		if outro.visible:
			_hide_changelog()
			_hide_hover_popover()
	)
	add_child(outro)
	move_child(outro, crt_rect.get_index())

	board_view.run = run
	board_view.cell_pressed.connect(_on_cell_pressed)
	board_view.cell_hovered.connect(_on_cell_hovered)
	board_view.zoom_changed.connect(_on_zoom_changed)
	board_view.execution_finished.connect(_on_execution_finished)
	run.changed.connect(_refresh)
	run.notified.connect(_on_notified)
	run.damaged.connect(_on_damaged)
	run.state_changed.connect(_on_state_changed)
	run.sfx_event.connect(_on_sfx_event)
	run.relic_triggered.connect(_on_relic_triggered)
	run.trace_discovered.connect(_on_trace_discovered)
	run.bestiary_event.connect(_on_bestiary_event)
	run.boss_floor_entered.connect(_on_boss_floor_entered)
	run.boss_spell_cast.connect(_on_boss_spell_cast)
	run.boss_defeated_event.connect(_on_boss_defeated)
	run.boss_execution_triggered.connect(_on_boss_execution_triggered)
	run.boss_sfx_requested.connect(_on_boss_sfx_requested)
	run.game_outro_requested.connect(_on_game_outro_requested)

	_last_narrow = _is_narrow()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_eco_mode(eco_mode, true)
	_apply_responsive_layout()
	_apply_palette(FLOOR_PALETTES[0], true)
	audio.play_floor_bgm(0)
	_show_title()
	if ChangelogScript.has_unseen_update(SaveManager.get_last_seen_changelog()):
		_show_changelog()
	_refresh()


func _resolve_default_eco_mode() -> bool:
	if _eco_pref == 1:
		return true
	if _eco_pref == 0:
		return false
	return OS.has_feature("web") or DisplayServer.is_touchscreen_available() or _is_narrow()


func _apply_eco_mode(enabled: bool, sync_crt: bool = false) -> void:
	eco_mode = enabled
	if _app_backgrounded:
		Engine.max_fps = 5
	else:
		Engine.max_fps = 30 if eco_mode else 60
	Engine.physics_ticks_per_second = 30 if eco_mode else 60
	if board_view != null:
		board_view.set_eco_mode(eco_mode)
	if swirl_rect != null:
		var smat := swirl_rect.material as ShaderMaterial
		if smat != null:
			smat.set_shader_parameter("eco_mode", 1.0 if eco_mode else 0.0)
	if sync_crt and eco_mode:
		crt_enabled = false
		_sync_crt_visuals()
	if eco_button != null:
		eco_button.set_pressed_no_signal(eco_mode)
		eco_button.text = "ECO 30" if eco_mode else "60 FPS"
		eco_button.add_theme_color_override("font_color", EMERALD if eco_mode else GOLD)
		eco_button.tooltip_text = "Thermal Eco Mode: %s\nON: 30 FPS cap, 12Hz idle board redraws, low-ALU backdrop & CRT off by default.\nOFF: Full 60 FPS fluid swirl." % ("ON (Cool & Battery Saver)" if eco_mode else "OFF (Full 60 FPS)")


func _toggle_eco_mode() -> void:
	var next := not eco_mode
	_eco_pref = 1 if next else 0
	SaveManager.set_eco_mode_pref(_eco_pref)
	_apply_eco_mode(next, next)
	audio.play_ui_click()
	_set_message("Thermal Eco Mode %s (%d FPS%s)" % [
		"ENABLED" if eco_mode else "DISABLED",
		30 if eco_mode else 60,
		" • low-power backdrop" if eco_mode else " • full swirl",
	], EMERALD if eco_mode else CYAN)


func _sync_crt_visuals() -> void:
	if crt_button != null:
		crt_button.set_pressed_no_signal(crt_enabled)
	if crt_rect != null:
		crt_rect.visible = crt_enabled
		var mat := crt_rect.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("enabled", 1.0 if crt_enabled else 0.0)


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

	if _boss_banner_timer > 0.0:
		_boss_banner_timer -= delta
		if _boss_banner_timer <= 0.0 and boss_banner != null:
			var tw := create_tween()
			tw.tween_property(boss_banner, "modulate:a", 0.0, 0.40)
			tw.tween_callback(func() -> void: boss_banner.visible = false)

	if _save_flash_timer > 0.0:
		_save_flash_timer -= delta
		if _save_flash_timer <= 0.0 and save_button != null:
			save_button.text = "Save"

	if _hover_active and hover_popover != null and hover_popover.visible:
		_position_hover_popover()

	# Drive reactive background shader uniforms!
	_update_reactive_bg(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_autosave_if_active()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_app_backgrounded = true
		Engine.max_fps = 5
		if what == NOTIFICATION_APPLICATION_PAUSED:
			_autosave_if_active()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_app_backgrounded = false
		Engine.max_fps = 30 if eco_mode else 60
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
	if css_w < 720.0 or css_h < 600.0:
		target = Vector2i(maxi(320, int(round(css_w))), maxi(320, int(round(css_h))))
	else:
		target = Vector2i(1280, 800)
	if win.content_scale_size != target:
		win.content_scale_size = target


func _is_narrow() -> bool:
	var w := size.x
	if w <= 0.0 and get_viewport() != null:
		w = get_viewport().get_visible_rect().size.x
	return w > 0.0 and w < 720.0


func _viewport_size() -> Vector2:
	var vw := size.x
	var vh := size.y
	if (vw <= 0.0 or vh <= 0.0) and get_viewport() != null:
		var vr := get_viewport().get_visible_rect().size
		if vw <= 0.0:
			vw = vr.x
		if vh <= 0.0:
			vh = vr.y
	return Vector2(vw if vw > 0.0 else 1280.0, vh if vh > 0.0 else 800.0)


func _overlay_target_width(mode: String, vw: float, narrow: bool) -> float:
	if narrow:
		return maxf(290.0, vw - 20.0)
	var avail := maxf(360.0, vw - 32.0)
	match mode:
		"pick":
			return minf(920.0, avail)
		"shop":
			return minf(980.0, avail)
		"end":
			return minf(680.0, avail)
		"title":
			return minf(760.0, avail)
		_:
			return minf(840.0, avail)


func _fit_overlay_panel() -> void:
	if overlay_panel == null or overlay_scroll == null or overlay_box == null:
		return
	var vsz := _viewport_size()
	var vw := vsz.x
	var vh := vsz.y
	var narrow := _is_narrow()
	var dock_reserve := 50.0 if narrow else 62.0
	if overlay != null:
		overlay.offset_bottom = -dock_reserve

	var pad_x := 12 if narrow else 22
	var pad_y := 10 if narrow else 16
	overlay_panel.add_theme_stylebox_override("panel", _box(PANEL_BG, GOLD.darkened(0.25), 3, 14 if narrow else 16, pad_x, pad_y))

	var panel_w := _overlay_target_width(_overlay_mode, vw, narrow)
	var inner_w := maxf(240.0, panel_w - float(pad_x * 2) - 4.0)
	overlay_box.custom_minimum_size = Vector2(inner_w, 0.0)

	# Strictly clamp overlay height inside the visible area above the Relic Dock (<= vh - 72px)!
	var max_panel_h := maxf(220.0, minf(vh - 56.0, vh - dock_reserve - 20.0))
	var max_scroll_h := maxf(160.0, max_panel_h - float(pad_y * 2))
	var natural_h := overlay_box.get_combined_minimum_size().y + 8.0
	var scroll_h := minf(maxf(natural_h, 120.0), max_scroll_h)

	overlay_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	overlay_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_scroll.custom_minimum_size = Vector2(inner_w, scroll_h)
	overlay_panel.custom_minimum_size = Vector2(panel_w, scroll_h + float(pad_y * 2))
	overlay_panel.reset_size()


func _apply_responsive_layout() -> void:
	_sync_mobile_scale()
	if root_margin == null:
		return
	var vsz := _viewport_size()
	var vw := vsz.x
	var vh := vsz.y
	var narrow := _is_narrow()
	var pad := 4 if narrow else 12
	for side: String in ["left", "right", "top", "bottom"]:
		root_margin.add_theme_constant_override("margin_" + side, pad)
	if root_vbox != null:
		root_vbox.add_theme_constant_override("separation", 3 if narrow else 6)

	# Auto-enable Eco Mode on narrow/mobile resize if user hasn't forced a preference
	if _eco_pref == -1 and narrow and not eco_mode:
		_apply_eco_mode(true, true)

	# Compact 2-row Mobile Top HUD vs Full Rich Desktop Top HUD
	var ultra_narrow := vw < 400.0
	var pill_px := 4 if ultra_narrow else (6 if narrow else 8)
	var pill_py := 2 if narrow else 4
	if top_flow != null:
		top_flow.add_theme_constant_override("h_separation", 3 if ultra_narrow else (4 if narrow else 6))
		top_flow.add_theme_constant_override("v_separation", 3 if narrow else 5)
	if hearts != null:
		hearts.visible = not narrow
	if compact_hp_row != null:
		compact_hp_row.visible = narrow
	if compact_hp_label != null:
		compact_hp_label.add_theme_font_size_override("font_size", 12 if ultra_narrow else 13)
	if interest_label != null:
		interest_label.visible = not narrow
	if hp_pill != null:
		hp_pill.add_theme_stylebox_override("panel", _box(PILL_BG, RUBY.darkened(0.35), 2, 7 if narrow else 9, pill_px, pill_py))
	if floor_pill != null:
		floor_pill.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.35), 2, 7 if narrow else 9, pill_px, pill_py))
	if mine_pill != null:
		mine_pill.add_theme_stylebox_override("panel", _box(PILL_BG, RUBY.darkened(0.35), 2, 7 if narrow else 9, pill_px, pill_py))
	if key_pill != null:
		key_pill.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.35), 2, 7 if narrow else 9, pill_px, pill_py))
	if gold_pill != null:
		gold_pill.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.2), 2, 7 if narrow else 9, pill_px, pill_py))
	if floor_label != null:
		floor_label.add_theme_font_size_override("font_size", 11 if ultra_narrow else (12 if narrow else 14))
	if mines_label != null:
		mines_label.add_theme_font_size_override("font_size", 12 if ultra_narrow else (13 if narrow else 15))
	if keys_label != null:
		keys_label.add_theme_font_size_override("font_size", 12 if ultra_narrow else (13 if narrow else 15))
	if gold_label != null:
		gold_label.add_theme_font_size_override("font_size", 12 if ultra_narrow else (13 if narrow else 16))

	# On narrow phones, move secondary buttons into Mobile Quick-Menu so Top HUD is strictly 2 sleek rows!
	if ability_box != null:
		ability_box.visible = not narrow
	if flag_button != null:
		flag_button.visible = not narrow
	if journal_button != null:
		journal_button.visible = not narrow
	if bestiary_button != null:
		bestiary_button.visible = not narrow
	if items_button != null:
		items_button.visible = not narrow
	if save_button != null:
		save_button.visible = not narrow
	if eco_button != null:
		eco_button.visible = not narrow
		eco_button.text = "ECO 30" if eco_mode else "60 FPS"
	if music_button != null and audio != null:
		music_button.visible = not narrow
		var on := not music_button.button_pressed
		music_button.text = "BGM [M]" if on else "MUTE [M]"
	if crt_button != null:
		crt_button.visible = not narrow
		crt_button.text = "CRT [C]"
	if mobile_row2 != null:
		mobile_row2.visible = narrow
		mobile_row2.add_theme_constant_override("separation", 6)
	if mobile_menu_button != null:
		mobile_menu_button.custom_minimum_size = Vector2(54 if ultra_narrow else 62, 26 if ultra_narrow else 28)
		mobile_menu_button.add_theme_font_size_override("font_size", 12 if ultra_narrow else 13)
		var mpx := 7 if ultra_narrow else 9
		mobile_menu_button.add_theme_stylebox_override("normal", _box(CARD_BG, GOLD.darkened(0.2), 2, 7, mpx, 2))
		mobile_menu_button.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), GOLD, 2, 7, mpx, 2))
		mobile_menu_button.add_theme_stylebox_override("pressed", _box(GOLD.darkened(0.45), GOLD, 2, 7, mpx, 2))

	# Tighten Boss HUD Strip on Mobile (2 tight lines ~48px tall instead of 145px!)
	if boss_hud_panel != null:
		boss_hud_panel.add_theme_stylebox_override("panel", _box(Color("1c0b29", 0.94), RUBY.darkened(0.1), 2, 8 if narrow else 10, 8 if narrow else 12, 3 if narrow else 6))
	if boss_hud_phase != null:
		boss_hud_phase.visible = not narrow
	if boss_hud_meta_inline != null:
		boss_hud_meta_inline.visible = not narrow
	if boss_hud_meta_row != null:
		boss_hud_meta_row.visible = narrow
	if boss_hud_name != null:
		boss_hud_name.add_theme_font_size_override("font_size", 13 if narrow else 15)
		boss_hud_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_CENTER
		boss_hud_name.clip_text = narrow
		boss_hud_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if narrow else TextServer.OVERRUN_NO_TRIMMING
	if boss_hp_wrap != null:
		boss_hp_wrap.custom_minimum_size = Vector2(114, 18) if narrow else Vector2(180, 22)
	if boss_hud_hp_text != null:
		boss_hud_hp_text.add_theme_font_size_override("font_size", 11 if narrow else 12)

	# Tighten Mobile Bottom Bars (hide zoom hint, slim buttons & status strip, 34x34 relic dock!)
	if zoom_bar_panel != null:
		zoom_bar_panel.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.45), 1, 7 if narrow else 9, 4 if ultra_narrow else (6 if narrow else 8), 2 if narrow else 4))
	if zoom_controls_box != null:
		zoom_controls_box.add_theme_constant_override("separation", 4 if narrow else 6)
	if zoom_hint_label != null:
		zoom_hint_label.visible = not narrow
		zoom_hint_label.text = "Pinch or +/- to zoom • Hold tile or FLAG to flag • [R] Recall"
		zoom_hint_label.add_theme_font_size_override("font_size", 12)
	var btn_h := 30 if narrow else 36
	if mobile_flag_button != null:
		mobile_flag_button.custom_minimum_size = Vector2(94 if ultra_narrow else (106 if narrow else 122), btn_h)
		mobile_flag_button.add_theme_font_size_override("font_size", 12 if ultra_narrow else (13 if narrow else 14))
	if recall_flags_button != null:
		recall_flags_button.custom_minimum_size = Vector2(58 if narrow else 132, btn_h)
		recall_flags_button.add_theme_font_size_override("font_size", 12 if narrow else 13)
	if zoom_out_button != null:
		zoom_out_button.custom_minimum_size = Vector2(30 if narrow else 38, btn_h)
	if zoom_reset_button != null:
		zoom_reset_button.custom_minimum_size = Vector2(48 if ultra_narrow else (54 if narrow else 64), btn_h)
	if zoom_in_button != null:
		zoom_in_button.custom_minimum_size = Vector2(30 if narrow else 38, btn_h)
	if status_pill != null:
		status_pill.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.55), 1, 6 if narrow else 7, 8 if narrow else 10, 2 if narrow else 4))
	if message_label != null:
		message_label.add_theme_font_size_override("font_size", 12 if narrow else 13)
	if bottom_panel != null:
		bottom_panel.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.45), 2, 7 if narrow else 9, 6 if narrow else 10, 2 if narrow else 4))
	if relic_scroll != null:
		relic_scroll.custom_minimum_size = Vector2(0, 38 if narrow else 46)
	if relic_box != null:
		relic_box.add_theme_constant_override("separation", 4 if narrow else 6)
	if relics_title_label != null:
		relics_title_label.text = "RLC:" if narrow else "RELICS:"
		relics_title_label.add_theme_font_size_override("font_size", 11 if narrow else 12)

	# Keep toast & boss banner inside viewport on phones
	if trace_toast != null:
		var tw := minf(700.0, maxf(260.0, vw - 20.0))
		trace_toast.offset_left = -tw * 0.5
		trace_toast.offset_right = tw * 0.5
		trace_toast.offset_top = 42.0 if narrow else 60.0

	if boss_banner != null:
		var bw := minf(740.0, maxf(280.0, vw - 20.0))
		boss_banner.offset_left = -bw * 0.5
		boss_banner.offset_right = bw * 0.5
		boss_banner.offset_top = 56.0 if narrow else 78.0

	# Keep Codex, Inspector, Changelog & Mobile Menu modals bounded cleanly inside viewport
	if codex_panel != null:
		var cw := minf(840.0, maxf(280.0, vw - 20.0))
		var ch := minf(580.0, maxf(260.0, vh - 28.0))
		codex_panel.custom_minimum_size = Vector2(cw, ch)

	if inspector_panel != null:
		var iw := minf(700.0, maxf(280.0, vw - 24.0))
		var ih := minf(620.0, maxf(260.0, vh - 32.0))
		inspector_panel.custom_minimum_size = Vector2(iw, ih)

	if changelog_panel != null:
		var lw := minf(760.0, maxf(280.0, vw - 24.0))
		var lh := minf(560.0, maxf(280.0, vh - 36.0))
		changelog_panel.custom_minimum_size = Vector2(lw, lh)

	if mobile_menu_panel != null:
		var mw := minf(360.0, maxf(270.0, vw - 28.0))
		var mh := minf(440.0, maxf(240.0, vh - 48.0))
		mobile_menu_panel.custom_minimum_size = Vector2(mw, mh)

	_fit_overlay_panel()
	_update_codex_buttons()
	_update_flag_buttons()

	if narrow != _last_narrow:
		_last_narrow = narrow
		if not narrow and mobile_menu_overlay != null:
			mobile_menu_overlay.visible = false
		_rebuild_abilities()
		_rebuild_relics()
		_update_boss_hud()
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


func _open_mobile_menu() -> void:
	if mobile_menu_overlay == null:
		return
	_hide_hover_popover()
	audio.play_ui_click()
	_rebuild_mobile_menu()
	mobile_menu_overlay.visible = true


func _close_mobile_menu() -> void:
	if mobile_menu_overlay != null and mobile_menu_overlay.visible:
		audio.play_ui_click()
		mobile_menu_overlay.visible = false


func _rebuild_mobile_menu() -> void:
	if mobile_menu_box == null:
		return
	for ch in mobile_menu_box.get_children():
		ch.queue_free()

	mobile_menu_box.add_child(_label("QUICK MENU", 18, GOLD, true))
	var fl_info := "Floor %d/%d — %s" % [run.floor_index + 1, run.floor_count(), run.floor_name()]
	var fl_lbl := _label(fl_info, 13, ACCENT.lightened(0.2), true)
	fl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mobile_menu_box.add_child(fl_lbl)
	var gold_info := "Gold: %dg  •  Next Interest: +%dg" % [run.gold, run.interest_preview()]
	mobile_menu_box.add_child(_label(gold_info, 12, GOLD, true))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mobile_menu_box.add_child(grid)

	var b_j := _button("Journal (%d)" % run.discovered_traces.size(), GOLD, 13)
	b_j.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_j.pressed.connect(func() -> void:
		mobile_menu_overlay.visible = false
		_open_codex("journal")
	)
	grid.add_child(b_j)

	var b_b := _button("Almanac (%d)" % _bestiary_stats.size(), EMERALD, 13)
	b_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_b.pressed.connect(func() -> void:
		mobile_menu_overlay.visible = false
		_open_codex("bestiary")
	)
	grid.add_child(b_b)

	var b_i := _button("Items (%d)" % _item_stats.size(), CYAN, 13)
	b_i.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_i.pressed.connect(func() -> void:
		mobile_menu_overlay.visible = false
		_open_codex("items")
	)
	grid.add_child(b_i)

	var b_save := _button("Save Run", EMERALD, 13)
	b_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_save.pressed.connect(func() -> void:
		_autosave_if_active(true)
		b_save.text = "Saved!"
	)
	grid.add_child(b_save)

	var b_eco := _button("ECO 30" if eco_mode else "60 FPS", EMERALD if eco_mode else GOLD, 13)
	b_eco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_eco.pressed.connect(func() -> void:
		_toggle_eco_mode()
		_rebuild_mobile_menu()
	)
	grid.add_child(b_eco)

	var bgm_on := music_button != null and not music_button.button_pressed
	var b_bgm := _button("BGM: ON" if bgm_on else "BGM: OFF", ACCENT, 13)
	b_bgm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_bgm.pressed.connect(func() -> void:
		_toggle_music()
		_rebuild_mobile_menu()
	)
	grid.add_child(b_bgm)

	var b_crt := _button("CRT: ON" if crt_enabled else "CRT: OFF", CYAN, 13)
	b_crt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_crt.pressed.connect(func() -> void:
		_toggle_crt()
		_rebuild_mobile_menu()
	)
	grid.add_child(b_crt)

	var b_cl := _button("v%s Notes" % ChangelogScript.CURRENT_VERSION, CYAN, 13)
	b_cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cl.pressed.connect(func() -> void:
		mobile_menu_overlay.visible = false
		_show_changelog()
	)
	grid.add_child(b_cl)

	var close_btn := _button("Close Menu", RUBY, 14)
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.pressed.connect(_close_mobile_menu)
	mobile_menu_box.add_child(close_btn)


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
	var placed := run.board.flags_placed() if in_run else 0
	var narrow := _is_narrow()
	var py := 3 if narrow else 6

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
		var mpx := 7 if narrow else 10
		if is_flag:
			mobile_flag_button.text = "FLAG" + suffix
			mobile_flag_button.add_theme_color_override("font_color", Color("fff2b2"))
			mobile_flag_button.add_theme_stylebox_override("normal", _box(Color("4c3515"), GOLD, 2, 8, mpx, py))
			mobile_flag_button.add_theme_stylebox_override("hover", _box(Color("5d421b"), GOLD.lightened(0.15), 2, 8, mpx, py))
			mobile_flag_button.add_theme_stylebox_override("pressed", _box(Color("4c3515"), GOLD, 2, 8, mpx, py))
		else:
			mobile_flag_button.text = "DIG" + suffix
			var dcol := RUBY if (in_run and rem == 0) else TEXT
			mobile_flag_button.add_theme_color_override("font_color", dcol)
			mobile_flag_button.add_theme_stylebox_override("normal", _box(CARD_BG, ACCENT.darkened(0.25), 2, 8, mpx, py))
			mobile_flag_button.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), ACCENT, 2, 8, mpx, py))
			mobile_flag_button.add_theme_stylebox_override("pressed", _box(Color("4c3515"), GOLD, 2, 8, mpx, py))
		if in_run:
			mobile_flag_button.tooltip_text = "Tap mode: %s • Quiver: %d/%d flags left" % ["FLAG (tap to flag tiles)" if is_flag else "DIG (tap to reveal tiles)", rem, cap]

	if recall_flags_button != null:
		var can_recall := in_run and run.state == RunController.State.PLAYING and placed > 0
		var rpx := 7 if narrow else 10
		recall_flags_button.text = "Recall" if narrow else "Recall Flags [R]"
		recall_flags_button.disabled = not can_recall
		if can_recall:
			recall_flags_button.add_theme_color_override("font_color", Color("fff0b3"))
			recall_flags_button.add_theme_stylebox_override("normal", _box(Color("3a2b14"), GOLD, 2, 8, rpx, py))
			recall_flags_button.add_theme_stylebox_override("hover", _box(Color("4d391a"), GOLD.lightened(0.18), 2, 8, rpx, py))
			recall_flags_button.add_theme_stylebox_override("pressed", _box(Color("2e220f"), GOLD, 2, 8, rpx, py))
			recall_flags_button.tooltip_text = "Retrieve all %d placed flag%s back to your Quiver [R]" % [placed, "" if placed == 1 else "s"]
		else:
			recall_flags_button.add_theme_color_override("font_color", MUTED.darkened(0.25))
			recall_flags_button.add_theme_stylebox_override("normal", _box(CARD_BG.darkened(0.25), Color("362e45"), 1, 8, rpx, py))
			recall_flags_button.add_theme_stylebox_override("disabled", _box(CARD_BG.darkened(0.32), Color("2d263b"), 1, 8, rpx, py))
			recall_flags_button.tooltip_text = "No flags placed on the board to recall [R]"


func _on_recall_flags() -> void:
	if run == null or run.board == null or run.state != RunController.State.PLAYING:
		return
	if run.board.flags_placed() <= 0:
		return
	if audio != null:
		audio.play_ui_click()
	if run.has_method("recall_all_flags"):
		run.call("recall_all_flags")
	else:
		var count := 0
		for p in run.board.all_positions():
			var c := run.board.get_cell(p)
			if c.flagged or c.cleared_flagged:
				c.flagged = false
				c.cleared_flagged = false
				count += 1
		if count > 0:
			_set_message("Recalled %d flag%s back to your Quiver." % [count, "" if count == 1 else "s"], GOLD)
	_refresh()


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
				save_button.text = "Saved!"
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
	if (intro != null and intro.visible) or (outro != null and outro.visible) or _execution_playing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if mobile_menu_overlay != null and mobile_menu_overlay.visible:
				_close_mobile_menu()
				return
			if inspector_overlay != null and inspector_overlay.visible:
				_close_inspector()
				return
			if changelog_overlay != null and changelog_overlay.visible:
				_dismiss_changelog()
				return
			if codex_overlay.visible:
				_close_codex()
				return
			selected_ability = ""
			_refresh()
			return
		if (inspector_overlay != null and inspector_overlay.visible) or (changelog_overlay != null and changelog_overlay.visible) or (mobile_menu_overlay != null and mobile_menu_overlay.visible):
			return
		match event.keycode:
			KEY_F:
				_set_flag_mode(not board_view.flag_mode, true)
			KEY_R:
				if run.state == RunController.State.PLAYING and not codex_overlay.visible and (overlay == null or not overlay.visible):
					_on_recall_flags()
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


# --- Intro / Outro Cutscenes & Execution Flow --------------------------------

func _begin_with_intro(force_intro: bool = false) -> void:
	_hide_changelog()
	_hide_hover_popover()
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
		elif run.is_boss_floor():
			audio.play_boss_music(run.board.boss_id)
		else:
			audio.play_floor_bgm(run.floor_index)
		overlay.visible = run.state != RunController.State.PLAYING


func _on_execution_finished() -> void:
	_execution_playing = false
	if _outro_queued:
		_outro_queued = false
		overlay.visible = false
		if outro != null:
			outro.play(audio)
		else:
			_show_end(true)
	elif run.state == RunController.State.VICTORY:
		_show_end(true)


func _on_outro_finished() -> void:
	if run.state == RunController.State.VICTORY:
		if audio != null:
			audio.play_ending_music()
		_show_end(true)
	else:
		overlay.visible = run.state != RunController.State.PLAYING


# --- Input from the board ----------------------------------------------------

func _on_cell_pressed(p: Vector2i, button: int) -> void:
	if codex_overlay.visible or _execution_playing:
		return
	if mobile_menu_overlay != null and mobile_menu_overlay.visible:
		return
	if inspector_overlay != null and inspector_overlay.visible:
		return
	if changelog_overlay != null and changelog_overlay.visible:
		return
	_hide_hover_popover()
	match button:
		MOUSE_BUTTON_LEFT:
			if selected_ability != "":
				var id := selected_ability
				selected_ability = ""
				run.use_ability(id, p)
			else:
				var c := run.board.get_cell(p)
				if c.revealed and c.trace_id != "" and c.adjacent == 0 and not c.cleared_flagged:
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
	var b := run.board
	var c := b.get_cell(p)
	if c.is_boss():
		match b.boss_id:
			"vaelkor":
				var sh_txt := "SHIELDED (%d Anchors)" % b.boss_shields if b.boss_shields > 0 else "UNCHAINED — vulnerable!"
				_set_message("%s [%d/%d HP • %s • Breath %dt]" % [b.boss_name, b.boss_hp, b.boss_max_hp, sh_txt, b.breath_timer], ACCENT)
			"kragmora":
				_set_message("%s [%d/%d HP • Unstoppable Maw %dt • Armored Hide]" % [b.boss_name, b.boss_hp, b.boss_max_hp, b.boss_timer], GOLD)
			"sovereign":
				if b.boss_executable:
					_set_message("!! %s BROKEN — CLICK TO EXECUTE! !!" % b.boss_name.to_upper(), GOLD)
				else:
					_set_message("%s [Phase %d/3 • %d/%d HP • Wrath %dt]" % [b.boss_name, b.boss_phase, b.boss_hp, b.boss_max_hp, b.boss_timer], ACCENT.lightened(0.2))
	elif c.is_boss_anchor():
		_set_message("Dwarven Anchor Pylon — bound to Vaelkor by violet chains.", ACCENT)
	elif c.is_soul_vault():
		var payload_txt := "Sealed Relic (%s)" % String(Relics.DEFS[c.vault_relic_id]["name"]) if (c.vault_relic_id != "" and Relics.DEFS.has(c.vault_relic_id)) else "+%d Flag Cache" % maxi(1, c.vault_flags)
		_set_message("Violet Soul-Vault — holds %s! Click to unseal." % payload_txt, ACCENT.lightened(0.25))
	elif c.is_special_enemy():
		match c.enemy_kind:
			"shardling":
				if c.enemy_locked:
					_set_message("Pyrite Shardling [LOCKED] — immobilized by 4 surrounding flags!", CYAN)
				else:
					_set_message("Pyrite Shardling [%d/%d HP • %dt • 1 DMG • Melee-Only]" % [c.enemy_hp, c.enemy_max_hp, c.enemy_timer], GOLD)
			"eclipse_marshal":
				_set_message("Eclipse Marshal [%d/%d HP • %dt • %d DMG] — leads the Sovereign's wave!" % [c.enemy_hp, c.enemy_max_hp, c.enemy_timer, c.enemy_damage], ACCENT)
			"mega":
				var arm_txt := " • Armor %d" % c.mega_armor if c.mega_armor > 0 else ""
				var ov_txt := " • OVERDRIVE!" if c.mega_overdrive else ""
				_set_message("M.E.G.A. Automaton [%d/%d HP • %dt • %d DMG%s%s]" % [c.enemy_hp, c.enemy_max_hp, c.enemy_timer, c.enemy_damage, arm_txt, ov_txt], RUBY if c.mega_overdrive else Color("ff9e42"))
			"mini_mega":
				var arm_txt := " • Armor %d" % c.mega_armor if c.mega_armor > 0 else ""
				_set_message("Proto-M.E.G.A. [%d/%d HP • %dt • %d DMG%s]" % [c.enemy_hp, c.enemy_max_hp, c.enemy_timer, c.enemy_damage, arm_txt], Color("f0a04b"))
			"echo_bren":
				_set_message("Corrupted Echo: Bren Ironbeard [%d/%d HP • %dt] — bound in eclipse mist..." % [c.enemy_hp, c.enemy_max_hp, c.enemy_timer], ACCENT.lightened(0.2))
			"echo_mira":
				_set_message("Corrupted Echo: Archmage Mira [%d/%d HP • %dt] — bound in eclipse mist..." % [c.enemy_hp, c.enemy_max_hp, c.enemy_timer], ACCENT.lightened(0.2))
			"echo_veyra":
				_set_message("Corrupted Echo: Captain Veyra [%d/%d HP • %dt] — bound in eclipse mist..." % [c.enemy_hp, c.enemy_max_hp, c.enemy_timer], ACCENT.lightened(0.2))
	elif c.is_slime():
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
	elif b.is_tile_spored(p):
		_set_message("Spore Cloud — obscured by a Venom Slime! Slay or corner it to reveal the number.", ACCENT)
	elif c.revealed and c.shrouded:
		_set_message("Eclipse Shroud — shadow mist hides this number until the spell fades.", ACCENT)
	elif c.revealed and c.mirror_kind == "mirage":
		_set_message("Umbral Mirage (+1) — displayed number reads +1 higher than reality!", CYAN)
	elif c.revealed and c.mirror_kind == "parity":
		_set_message("Fractured Parity — displays ODD or EVEN instead of the exact digit!", GOLD)
	elif c.revealed and c.cleared_flagged:
		_set_message("Tactical Marker Flag — right-click to pick up and reclaim to your Quiver.", CYAN)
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
	music_button.text = "BGM [M]" if on else "MUTE [M]"
	music_button.button_pressed = not on
	audio.play_ui_click()


func _toggle_crt() -> void:
	crt_enabled = not crt_enabled
	_sync_crt_visuals()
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
	_hide_hover_popover()
	_hide_changelog()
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

		var back := _button("< Back to Item Vault", MUTED, 14)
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
			var forged_txt := "Masterwork +1 Forged: %s" % ("YES (+1)" if int(st.get("forged", 0)) > 0 else "Not yet")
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
			var up_title := _label("[ANVIL] MERCHANT'S ANVIL — MASTERWORK +1 (%dg base)" % Relics.anvil_base_cost(_expanded_item_id), 11, GOLD)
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
			vb.add_child(_label("%s  •  %dg%s" % [tag, Relics.base_cost(iid), "  •  [+1]" if forged else ""], 11, GOLD if forged else col))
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

		var back := _button("< Back to Field Notes", MUTED, 14)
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
			row.add_child(_label("Read >", 13, GOLD))
		codex_content.add_child(btn)


func _build_bestiary_view() -> void:
	var narrow := _is_narrow()
	var sub := _label("Monster Almanac — creatures & bosses encountered across your delves. Undefeated Bosses keep their tactical weaknesses sealed until felled!", 13, MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_sub_bar.add_child(sub)

	if _expanded_bestiary_id != "" and Bestiary.ENTRIES.has(_expanded_bestiary_id):
		var req_boss := Bestiary.required_boss_id(_expanded_bestiary_id)
		var defeated := (req_boss == "") or SaveManager.is_boss_defeated(req_boss)
		var e: Dictionary = Bestiary.get_display_entry(_expanded_bestiary_id, defeated)
		var hidden_mech := bool(e.get("mechanics_hidden", false))
		var col := Bestiary.color_of(_expanded_bestiary_id)
		var st: Dictionary = _bestiary_stats.get(_expanded_bestiary_id, {})

		var back := _button("< Back to Almanac", MUTED, 14)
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
		var bstats := _label(String(e["stats"]), 13 if narrow else 14, MUTED if hidden_mech else GOLD)
		bstats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(bstats)

		right.add_child(_label("ECOLOGY & LORE", 12, MUTED))
		var lore_l := _label(String(e["lore"]), 14, TEXT)
		lore_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(lore_l)

		if hidden_mech:
			var lock_box := PanelContainer.new()
			lock_box.add_theme_stylebox_override("panel", _box(Color("1c102b"), ACCENT.darkened(0.15), 2, 10, 14, 12))
			var lv := VBoxContainer.new()
			lv.add_theme_constant_override("separation", 4)
			var lt := _label("[SEALED] Defeat this Boss to unlock tactical weaknesses", 15, GOLD)
			lt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lv.add_child(lt)
			var lsub := _label("Full stats, phase mechanics, and field notes are recorded in the Almanac once this Boss has fallen.", 13, MUTED)
			lsub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lv.add_child(lsub)
			lock_box.add_child(lv)
			right.add_child(lock_box)
		else:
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
		var req_boss := Bestiary.required_boss_id(bid)
		var defeated := (req_boss == "") or SaveManager.is_boss_defeated(req_boss)
		var e: Dictionary = Bestiary.get_display_entry(bid, defeated)
		var hidden_mech := bool(e.get("mechanics_hidden", false))
		var col := Bestiary.color_of(bid)
		var known := _bestiary_stats.has(bid) or (req_boss != "" and defeated)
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
			var lock_tag := "  •  [SEALED]" if hidden_mech else ("  •  Slain: %d" % int(st.get("slain", 0)))
			vb.add_child(_label("%s%s" % [String(e["category"]), lock_tag], 11, col))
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


# --- RunController signals & Boss Notifications ------------------------------

func _show_boss_banner(tag: String, title: String, subtitle: String, border_col: Color, duration: float = 3.4) -> void:
	if boss_banner == null:
		return
	boss_banner.add_theme_stylebox_override("panel", _box(Color("160922", 0.96), border_col, 3, 12, 22, 12))
	boss_banner_tag.text = tag
	boss_banner_tag.add_theme_color_override("font_color", border_col.lightened(0.15))
	boss_banner_title.text = title
	boss_banner_title.add_theme_color_override("font_color", GOLD if border_col == GOLD else Color("fff0e0"))
	boss_banner_sub.text = subtitle
	boss_banner_sub.visible = subtitle != ""
	boss_banner.visible = true
	boss_banner.modulate.a = 0.0
	_boss_banner_timer = duration
	var tw := create_tween()
	tw.tween_property(boss_banner, "modulate:a", 1.0, 0.22)


func _on_boss_floor_entered(boss_id: String, boss_name: String, subtitle: String) -> void:
	# Strictly ominous Boss Entry splash — ZERO strategy or how-to-beat text!
	var floor_num := run.floor_index + 1
	_show_boss_banner(
		"!!  BOSS FLOOR  •  FLOOR %d  !!" % floor_num,
		boss_name.to_upper(),
		subtitle,
		RUBY,
		4.0
	)
	_react_bg(RUBY, 0.95, 1.0, -0.90)
	if audio != null:
		audio.play_sfx("boss_alert")
		audio.play_boss_music(boss_id)


func _on_boss_spell_cast(spell_name: String, subtitle: String, accent: Color) -> void:
	_show_boss_banner("--  BOSS ABILITY  --", spell_name.to_upper(), subtitle, accent, 3.2)
	_react_bg(accent, 0.85, 0.92, -0.75)


func _on_boss_defeated(_boss_id: String, boss_name: String) -> void:
	_show_boss_banner("--  BOSS FELLED  --", boss_name.to_upper() + " DEFEATED!", "Almanac records unlocked!", GOLD, 3.8)
	_react_bg(GOLD, 1.0, 1.0, 1.0)
	if audio != null:
		audio.play_sfx("boss_defeat")


func _on_boss_execution_triggered(boss_name: String) -> void:
	_execution_playing = true
	_hide_hover_popover()
	if boss_banner != null:
		boss_banner.visible = false
	if board_view != null:
		board_view.play_execution_sequence(boss_name)


func _on_boss_sfx_requested(sfx_name: String) -> void:
	if audio == null:
		return
	match sfx_name:
		"boss_alert", "boss_spell", "boss_defeat", "boss_execute", "mega_adapt", "mega_leap", "flag_cleared_place", "flag_cleared_remove":
			audio.play_sfx(sfx_name)
		"chain_break", "harmonic_shatter":
			audio.play_sfx("sfx_bone_crack", 0.85, 0.0)
			audio.play_sfx("sfx_boss_spell", 1.15, -2.0)
		"boss_phase", "boss_broken":
			audio.play_sfx("sfx_boss_alert", 1.10, 0.0)
		"boss_attack", "sovereign_punish":
			audio.play_sfx("sfx_mine_boom", 0.86, 0.0)
		"boss_hit":
			audio.play_sfx("sfx_slime_hit", 0.82, 0.0)
		"kragmora_clang", "shield_block":
			audio.play_sfx("sfx_shield_block", 0.90, 0.0)
		"shardling_lock":
			audio.play_sfx("sfx_defuse", 1.15, -1.0)
		"boss_enrage":
			audio.play_sfx("sfx_trap_alarm", 0.92, -1.0)
		"echo_freed":
			audio.play_sfx("sfx_treasure", 1.05, -0.5)
		"echo_cursed":
			audio.play_sfx("sfx_boss_spell", 0.78, -0.5)


func _on_game_outro_requested() -> void:
	_outro_queued = true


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
		"chain_break", "harmonic_shatter":
			_react_bg(GOLD, 0.95, 1.0, 0.90)
		"boss_spell", "mega_adapt", "mega_leap":
			_react_bg(ACCENT, 0.88, 0.94, -0.80)
		"boss_execute":
			_react_bg(RUBY, 1.0, 1.0, 1.0)
		"floor_clear", "victory":
			_react_bg(GOLD, 0.95, 1.0, 0.90)


func _on_relic_triggered(id: String) -> void:
	audio.play_relic_pop()
	if _relic_chips.has(id) and is_instance_valid(_relic_chips[id]):
		var chip: Control = _relic_chips[id]
		chip.pivot_offset = chip.size * 0.5
		var tw := create_tween()
		tw.tween_property(chip, "scale", Vector2(1.22, 1.22), 0.09).set_ease(Tween.EASE_OUT)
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
	_hide_hover_popover()
	if state != RunController.State.TITLE:
		_hide_changelog()
	match state:
		RunController.State.PICK_START:
			_execution_playing = false
			_outro_queued = false
			_apply_palette(FLOOR_PALETTES[0], false)
			audio.play_floor_bgm(0)
			_show_pick("Choose a Starting Relic", "Your company is missing. Claim one relic before clearing Floor 1.", false)
		RunController.State.PLAYING:
			overlay.visible = false
			board_view.clear_effects()
			board_view.reset_view()
			var pal: Array = FLOOR_PALETTES[clampi(run.floor_index, 0, FLOOR_PALETTES.size() - 1)]
			_apply_palette(pal, false)
			if run.is_boss_floor():
				audio.play_boss_music(run.board.boss_id)
			else:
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
			if _execution_playing:
				# Execution FX -> Outro Cutscene -> Run Victory Summary
				pass
			elif _outro_queued:
				_outro_queued = false
				overlay.visible = false
				if outro != null:
					outro.play(audio)
				else:
					_show_end(true)
			else:
				await get_tree().create_timer(0.75).timeout
				if run.state == RunController.State.VICTORY and (outro == null or not outro.visible) and not _execution_playing:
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
	var narrow := _is_narrow()
	hearts.set_values(run.hp, run.max_hp)
	if compact_hp_label != null:
		compact_hp_label.text = "%d/%d" % [run.hp, run.max_hp]
	barrier_badge.visible = run.aegis_barrier
	var in_run := run.board != null
	if narrow:
		floor_label.text = "F%d/%d" % [run.floor_index + 1, run.floor_count()]
	else:
		floor_label.text = "F%d/%d %s" % [run.floor_index + 1, run.floor_count(), run.floor_name()]
	if mobile_floor_name_label != null:
		mobile_floor_name_label.text = run.floor_name()
	mines_label.text = "%d" % (run.board.dangers_left() if in_run else 0)
	keys_label.text = "%d" % run.keys
	_update_flag_buttons()
	_update_boss_hud()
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


func _update_boss_hud() -> void:
	if boss_hud_panel == null:
		return
	var show_hud := run.is_boss_floor() and run.state == RunController.State.PLAYING
	boss_hud_panel.visible = show_hud
	if not show_hud:
		return
	var info := run.get_boss_hud_info()
	if info.is_empty():
		boss_hud_panel.visible = false
		return

	var narrow := _is_narrow()
	var bid := String(info.get("boss_id", ""))
	var bname := String(info.get("name", "BOSS"))
	var hp := int(info.get("hp", 0))
	var max_hp := maxi(1, int(info.get("max_hp", 1)))
	var phase := int(info.get("phase", 1))
	var executable := bool(info.get("executable", false))

	var short_boss := bname.split(",")[0].to_upper()
	boss_hud_name.text = short_boss if narrow else bname.to_upper()
	boss_hud_name.add_theme_color_override("font_color", GOLD if executable else Color("ffe6f0"))
	boss_hud_hp_bar.max_value = float(max_hp)
	boss_hud_hp_bar.value = float(hp)
	boss_hud_hp_text.text = ("EXECUTE!" if narrow else "EXECUTION READY!") if executable else ("HP %d/%d" % [hp, max_hp] if narrow else "HP  %d / %d" % [hp, max_hp])

	if bid == "sovereign":
		boss_hud_phase.text = "PHASE %d/3" % phase
		boss_hud_phase.add_theme_color_override("font_color", GOLD if executable else ACCENT.lightened(0.2))
	elif bid == "vaelkor":
		boss_hud_phase.text = "FLOOR 4 BOSS"
		boss_hud_phase.add_theme_color_override("font_color", ACCENT.lightened(0.2))
	else:
		boss_hud_phase.text = "FLOOR 8 BOSS"
		boss_hud_phase.add_theme_color_override("font_color", GOLD)

	for ch in boss_hud_meta_inline.get_children():
		ch.queue_free()
	for ch in boss_hud_meta_row.get_children():
		ch.queue_free()

	var target_meta: HBoxContainer = boss_hud_meta_row if narrow else boss_hud_meta_inline

	if executable:
		target_meta.add_child(_boss_badge("CLICK BOSS TO EXECUTE!", Color("4d0b1a"), GOLD, Color("fff3a8"), narrow))
		return

	match bid:
		"vaelkor":
			var sh := int(info.get("shields", 0))
			if sh > 0:
				target_meta.add_child(_boss_badge(("Chains %d/3" if narrow else "Chains: %d/3") % sh, PILL_BG, ACCENT, Color("e2c2ff"), narrow))
			else:
				target_meta.add_child(_boss_badge("UNCHAINED!", Color("362208"), GOLD, Color("fff0a6"), narrow))
			var bt := int(info.get("breath_timer", 0))
			target_meta.add_child(_boss_badge(("Breath %dt" if narrow else "Breath: %dt") % bt, Color("380c1e") if bt <= 2 else PILL_BG, RUBY if bt <= 2 else ACCENT, RUBY.lightened(0.2) if bt <= 2 else TEXT, narrow))
		"kragmora":
			var kt := int(info.get("timer", 0))
			target_meta.add_child(_boss_badge(("Maw %dt" if narrow else "Maw: %dt (Unstoppable)") % kt, Color("380c1e") if kt <= 2 else PILL_BG, RUBY if kt <= 2 else GOLD, RUBY.lightened(0.2) if kt <= 2 else Color("ffe699"), narrow))
			var hf := int(info.get("harmonic_flags", 0))
			target_meta.add_child(_boss_badge(("Zone %d/3" if narrow else "Harmonic Zone: %d/3") % hf, PILL_BG, GOLD, GOLD, narrow))
		"sovereign":
			if narrow:
				target_meta.add_child(_boss_badge("P%d/3" % phase, PILL_BG, ACCENT, ACCENT.lightened(0.25), true))
			var st := int(info.get("timer", 0))
			target_meta.add_child(_boss_badge(("Wrath %dt" if narrow else "Wrath: %dt") % st, Color("380c1e") if st <= 2 else PILL_BG, RUBY if st <= 2 else ACCENT, RUBY.lightened(0.2) if st <= 2 else TEXT, narrow))
			var mega := int(info.get("mega_remaining", 0))
			if mega > 0:
				target_meta.add_child(_boss_badge(("MEGA %d" if narrow else "M.E.G.A.: %d") % mega, Color("381a0a"), Color("ff9e42"), Color("ffd166"), narrow))
			else:
				var pct := int(info.get("clear_pct", 0))
				target_meta.add_child(_boss_badge(("Clr %d%%" if narrow else "Clear: %d%%") % pct, PILL_BG, CYAN, Color("aef4ff"), narrow))
			var sv := int(info.get("sealed_vaults", 0))
			if sv > 0:
				target_meta.add_child(_boss_badge(("Vlt %d" if narrow else "Soul-Vaults: %d") % sv, PILL_BG, ACCENT, Color("e2c2ff"), narrow))
			var mr := int(info.get("marshal_respawn_timer", 0))
			if mr > 0 and not narrow:
				target_meta.add_child(_boss_badge("Marshal: %dt" % mr, PILL_BG, ACCENT, Color("d8b4fe"), false))
			var curses: Array = info.get("curses", [])
			if not curses.is_empty():
				target_meta.add_child(_boss_badge(("Curse %d" if narrow else "Guilt Curses: %d") % curses.size(), Color("3a0b14"), RUBY, RUBY.lightened(0.2), narrow))


func _boss_badge(text: String, bg: Color, border: Color, text_col: Color, compact: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(bg, border.darkened(0.15), 1 if compact else 2, 5 if compact else 7, 5 if compact else 8, 1 if compact else 2))
	p.add_child(_label(text, 11 if compact else 13, text_col))
	return p


func _mobile_active_label(id: String) -> String:
	if MOBILE_ACTIVE_LABELS.has(id):
		return String(MOBILE_ACTIVE_LABELS[id])
	var raw := String(Relics.DEFS[id]["name"]).split(" ")[0]
	raw = raw.trim_suffix("'s")
	return raw.substr(0, 6) if raw.length() > 6 else raw


func _rebuild_abilities() -> void:
	for ch in ability_box.get_children():
		ch.queue_free()
	if mobile_ability_box != null:
		for ch in mobile_ability_box.get_children():
			ch.queue_free()
	var active_count := 0
	for id in run.relics:
		if not Relics.is_active(id):
			continue
		active_count += 1
		var n := int(run.charges.get(id, 0))
		var short_name := String(Relics.DEFS[id]["name"]).split(" ")[0]
		var plus := " +1" if run.is_upgraded(id) else ""
		var col := Relics.color_of(id)

		var b := _button("%s%s (%d)" % [short_name, plus, n], col, 13)
		b.toggle_mode = not Relics.is_self_cast(id)
		b.button_pressed = selected_ability == id
		b.disabled = n <= 0 or run.state != RunController.State.PLAYING
		b.pressed.connect(_on_ability_pressed.bind(id))
		b.mouse_entered.connect(func() -> void: _show_hover_popover(id, false, run.is_upgraded(id), -1, false))
		b.mouse_exited.connect(_hide_hover_popover)
		ability_box.add_child(b)

		if mobile_ability_box != null:
			var mob_name := _mobile_active_label(id)
			var mb := _button("%s (%d)" % [mob_name, n], col, 11)
			mb.custom_minimum_size = Vector2(0, 26)
			mb.add_theme_stylebox_override("normal", _box(CARD_BG, col.darkened(0.3), 2, 6, 6, 2))
			mb.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), col, 2, 6, 6, 2))
			mb.add_theme_stylebox_override("pressed", _box(col.darkened(0.45), col, 2, 6, 6, 2))
			mb.add_theme_stylebox_override("disabled", _box(CARD_BG.darkened(0.32), CARD_BG, 2, 6, 6, 2))
			mb.toggle_mode = not Relics.is_self_cast(id)
			mb.button_pressed = selected_ability == id
			mb.disabled = n <= 0 or run.state != RunController.State.PLAYING
			mb.pressed.connect(_on_ability_pressed.bind(id))
			mobile_ability_box.add_child(mb)

	if mobile_floor_name_label != null and mobile_ability_scroll != null:
		mobile_floor_name_label.visible = active_count == 0
		mobile_ability_scroll.visible = active_count > 0


# --- UI-3: Compact 40x40 (34x34 mobile) Framed Pixel-Icon Relic Dock ---------

func _rebuild_relics() -> void:
	_relic_chips.clear()
	for ch in relic_box.get_children():
		ch.queue_free()

	# Also collect any relics currently sealed inside Sovereign Violet Soul-Vaults!
	var sealed_items: Array[Dictionary] = []
	if run.board != null and run.board.is_boss_floor():
		for vp: Vector2i in run.board.soul_vaults():
			var vc := run.board.get_cell(vp)
			if vc.vault_relic_id != "" and Relics.DEFS.has(vc.vault_relic_id):
				sealed_items.append({"id": vc.vault_relic_id, "upgraded": vc.vault_relic_upgraded})

	var narrow := _is_narrow()
	var slot_sz := 34 if narrow else 40
	var icon_sz := 24 if narrow else 28
	var half_ic := icon_sz / 2

	if run.relics.is_empty() and sealed_items.is_empty():
		relic_box.add_child(_label("none yet — tap relics to inspect!" if narrow else "none yet — hover or right-click relics to inspect!", 12 if narrow else 13, MUTED))
		return

	var in_shop := run.state == RunController.State.SHOP
	for id in run.relics:
		var up := run.is_upgraded(id)
		var col := GOLD if up else Relics.color_of(id)
		var is_act := Relics.is_active(id)
		var chg := int(run.charges.get(id, 0)) if is_act else 0
		var sell_val := Relics.sell_value(id, up)

		var slot := Button.new()
		slot.focus_mode = Control.FOCUS_NONE
		slot.custom_minimum_size = Vector2(slot_sz, slot_sz)
		var border := GOLD if (in_shop or up) else col
		var bg := Color("2d1e42") if (is_act and selected_ability == id) else CARD_BG
		slot.add_theme_stylebox_override("normal", _box(bg, border.darkened(0.10), 2, 7 if narrow else 8, 2, 2))
		slot.add_theme_stylebox_override("hover", _box(bg.lightened(0.14), GOLD if (in_shop or up) else col.lightened(0.25), 2, 7 if narrow else 8, 2, 2))
		slot.add_theme_stylebox_override("pressed", _box(bg.darkened(0.10), GOLD, 2, 7 if narrow else 8, 2, 2))

		var icon := _sprite_rect("relic_" + id + ".png", icon_sz)
		if icon != null:
			icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			icon.offset_left = -half_ic
			icon.offset_right = half_ic
			icon.offset_top = -half_ic
			icon.offset_bottom = half_ic
			slot.add_child(icon)

		# Gold +1 Masterwork corner badge
		if up:
			var plus_lbl := _label("+1", 9 if narrow else 10, GOLD)
			plus_lbl.anchor_left = 1.0
			plus_lbl.anchor_right = 1.0
			plus_lbl.offset_left = -18
			plus_lbl.offset_right = -2
			plus_lbl.offset_top = 0
			plus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			plus_lbl.add_theme_constant_override("outline_size", 4)
			plus_lbl.add_theme_color_override("font_outline_color", Color("0d0914"))
			slot.add_child(plus_lbl)

		# Cyan Active Charge pip
		if is_act:
			var c_lbl := _label(str(chg), 10 if narrow else 11, CYAN if chg > 0 else MUTED)
			c_lbl.anchor_left = 1.0
			c_lbl.anchor_right = 1.0
			c_lbl.anchor_top = 1.0
			c_lbl.anchor_bottom = 1.0
			c_lbl.offset_left = -14
			c_lbl.offset_right = -2
			c_lbl.offset_top = -14
			c_lbl.offset_bottom = -1
			c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			c_lbl.add_theme_constant_override("outline_size", 4)
			c_lbl.add_theme_color_override("font_outline_color", Color("0d0914"))
			slot.add_child(c_lbl)

		# Shop sell indicator badge
		if in_shop:
			var s_lbl := _label("$", 10 if narrow else 11, GOLD)
			s_lbl.offset_left = 3
			s_lbl.offset_top = 19 if narrow else 24
			s_lbl.add_theme_constant_override("outline_size", 4)
			s_lbl.add_theme_color_override("font_outline_color", Color("0d0914"))
			slot.add_child(s_lbl)

		var hint_line := "Left-click: Sell for +%dg  •  Right-click: Inspect" % sell_val if in_shop else ("Left-click: Activate (%d left)  •  Right-click: Inspect" % chg if is_act else "Click or Right-click: Full Stats & Lore")
		slot.mouse_entered.connect(func() -> void:
			audio.play_ui_hover()
			_show_hover_popover(id, false, up, -1, false, hint_line)
		)
		slot.mouse_exited.connect(_hide_hover_popover)
		slot.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				_open_inspector(id, false, up, false)
				slot.accept_event()
		)
		slot.pressed.connect(func() -> void:
			_hide_hover_popover()
			if in_shop:
				run.sell_relic(id)
			elif is_act and run.state == RunController.State.PLAYING and int(run.charges.get(id, 0)) > 0:
				_on_ability_pressed(id)
			else:
				_open_inspector(id, false, up, false)
		)
		relic_box.add_child(slot)
		_relic_chips[id] = slot

	# Render sealed relics trapped in Sovereign Soul-Vaults (dimmed + purple LOCK badge!)
	for si: Dictionary in sealed_items:
		var sid := String(si["id"])
		var sup := bool(si["upgraded"])
		var sslot := Button.new()
		sslot.focus_mode = Control.FOCUS_NONE
		sslot.custom_minimum_size = Vector2(slot_sz, slot_sz)
		sslot.add_theme_stylebox_override("normal", _box(Color("1f0d33"), ACCENT, 2, 7 if narrow else 8, 2, 2))
		sslot.add_theme_stylebox_override("hover", _box(Color("2b1347"), ACCENT.lightened(0.2), 2, 7 if narrow else 8, 2, 2))
		sslot.add_theme_stylebox_override("pressed", _box(Color("1f0d33"), ACCENT, 2, 7 if narrow else 8, 2, 2))

		var icon := _sprite_rect("relic_" + sid + ".png", icon_sz)
		if icon != null:
			icon.modulate = Color(0.55, 0.42, 0.72, 0.65)
			icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			icon.offset_left = -half_ic
			icon.offset_right = half_ic
			icon.offset_top = -half_ic
			icon.offset_bottom = half_ic
			sslot.add_child(icon)
		var lock_l := _label("LOCK", 8 if narrow else 9, Color("f0dcff"))
		lock_l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		lock_l.offset_left = -16
		lock_l.offset_right = 16
		lock_l.offset_top = -7
		lock_l.offset_bottom = 7
		lock_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_l.add_theme_constant_override("outline_size", 4)
		lock_l.add_theme_color_override("font_outline_color", Color("0d051a"))
		sslot.add_child(lock_l)
		sslot.mouse_entered.connect(func() -> void:
			audio.play_ui_hover()
			_show_hover_popover(sid, false, sup, -1, true, "[SEALED] Trapped in a Violet Soul-Vault on the board! Open the vault to recover it.")
		)
		sslot.mouse_exited.connect(_hide_hover_popover)
		sslot.pressed.connect(func() -> void:
			_hide_hover_popover()
			_open_inspector(sid, false, sup, true)
		)
		relic_box.add_child(sslot)


func _set_message(text: String, color: Color) -> void:
	message_label.text = text
	message_label.add_theme_color_override("font_color", color)


# --- UI-2: Floating Hover Popover + Auto Keyword Box + Expanded Inspector ----

func _show_hover_popover(id: String, is_supply: bool, upgraded: bool = false, price: int = -1, sealed: bool = false, footer_hint: String = "") -> void:
	if hover_popover == null or hover_popover_box == null:
		return
	var has_def := Relics.SUPPLIES.has(id) if is_supply else Relics.DEFS.has(id)
	if not has_def:
		return
	var def: Dictionary = Relics.SUPPLIES[id] if is_supply else Relics.DEFS[id]
	var col := ACCENT if sealed else (GOLD if upgraded else Relics.color_of(id))

	for ch in hover_popover_box.get_children():
		ch.queue_free()

	hover_popover.add_theme_stylebox_override("panel", _box(Color("140e21", 0.98), col, 2, 12, 14, 12))

	# Header: Icon + Name + Rarity/Price
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sname := ("supply_" if is_supply else "relic_") + id + ".png"
	var ic := _sprite_rect(sname, 36)
	if ic != null:
		if sealed:
			ic.modulate = Color(0.68, 0.52, 0.88, 0.85)
		head.add_child(ic)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hv.add_theme_constant_override("separation", 1)
	var title_txt := ("[SEALED] " if sealed else ("[+1] " if upgraded else "")) + String(def["name"]) + (" +1" if upgraded else "")
	hv.add_child(_label(title_txt, 16, col))
	var tag := "SEALED IN SOUL-VAULT" if sealed else ("SUPPLY" if is_supply else String(def.get("rarity", "Relic")).to_upper())
	if price >= 0:
		tag += "  •  %dg" % price
	hv.add_child(_label(tag, 12, MUTED))
	head.add_child(hv)
	hover_popover_box.add_child(head)

	# Full description (14px floor!)
	var desc_txt := String(def["up_desc"]) if (upgraded and def.has("up_desc")) else String(def["desc"])
	var dl := _label(desc_txt, 14, TEXT)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hover_popover_box.add_child(dl)

	# Masterwork +1 preview when not yet upgraded
	if not upgraded and def.has("up_desc"):
		var upl := _label("[ANVIL] Masterwork +1: " + String(def["up_desc"]), 13, Color("ffe399"))
		upl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hover_popover_box.add_child(upl)

	# Auto-attached Keyword Definition Box (UI-2!)
	var kws := Relics.get_keywords(id)
	if not kws.is_empty():
		var kw_panel := PanelContainer.new()
		kw_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kw_panel.add_theme_stylebox_override("panel", _box(Color("1e1630", 0.96), ACCENT.darkened(0.25), 1, 8, 10, 8))
		var kw_box := VBoxContainer.new()
		kw_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kw_box.add_theme_constant_override("separation", 4)
		for kw: String in kws:
			var kdesc := Relics.get_keyword_desc(kw)
			if kdesc == "":
				continue
			var kl := _label("%s: %s" % [kw, kdesc], 13, Color("ded4f2"))
			kl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			kw_box.add_child(kl)
		if kw_box.get_child_count() > 0:
			kw_panel.add_child(kw_box)
			hover_popover_box.add_child(kw_panel)

	var foot := footer_hint if footer_hint != "" else "Right-click (or tap [i]) for Full Comparison & Lore"
	var fl := _label(foot, 12, CYAN if sealed else MUTED)
	fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hover_popover_box.add_child(fl)

	_hover_active = true
	hover_popover.visible = true
	hover_popover.reset_size()
	_position_hover_popover()


func _hide_hover_popover() -> void:
	_hover_active = false
	if hover_popover != null:
		hover_popover.visible = false


func _position_hover_popover() -> void:
	if hover_popover == null or not hover_popover.visible:
		return
	var vp := get_viewport_rect().size
	var pop_w := minf(340.0, maxf(240.0, vp.x - 24.0))
	hover_popover.custom_minimum_size = Vector2(pop_w, 0.0)
	var pop_sz := hover_popover.get_combined_minimum_size()
	pop_sz.x = maxf(pop_sz.x, pop_w)
	var mouse := get_viewport().get_mouse_position()
	var px := mouse.x + 18.0
	var py := mouse.y + 18.0
	if px + pop_sz.x > vp.x - 10.0:
		px = mouse.x - pop_sz.x - 16.0
	if py + pop_sz.y > vp.y - 10.0:
		py = mouse.y - pop_sz.y - 16.0
	px = clampf(px, 10.0, maxf(10.0, vp.x - pop_sz.x - 10.0))
	py = clampf(py, 10.0, maxf(10.0, vp.y - pop_sz.y - 10.0))
	hover_popover.position = Vector2(px, py)
	hover_popover.size = pop_sz


func _open_inspector(id: String, is_supply: bool, upgraded: bool = false, sealed: bool = false) -> void:
	if inspector_overlay == null or inspector_box == null:
		return
	var has_def := Relics.SUPPLIES.has(id) if is_supply else Relics.DEFS.has(id)
	if not has_def:
		return
	_hide_hover_popover()
	audio.play_ui_click()
	var def: Dictionary = Relics.SUPPLIES[id] if is_supply else Relics.DEFS[id]
	var col := ACCENT if sealed else (GOLD if upgraded else Relics.color_of(id))
	var narrow := _is_narrow()

	for ch in inspector_box.get_children():
		ch.queue_free()

	inspector_panel.add_theme_stylebox_override("panel", _box(PANEL_BG, col, 3, 14, 18 if narrow else 24, 16 if narrow else 20))

	# Header Row
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 14)
	var icon_box := PanelContainer.new()
	icon_box.add_theme_stylebox_override("panel", _box(PILL_BG, col.darkened(0.2), 2, 12, 12, 12))
	var ic := _sprite_rect(("supply_" if is_supply else "relic_") + id + ".png", 56 if narrow else 68)
	if ic != null:
		icon_box.add_child(ic)
	hrow.add_child(icon_box)

	var htxt := VBoxContainer.new()
	htxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	htxt.add_theme_constant_override("separation", 4)
	var title_str := ("[SEALED] " if sealed else ("[+1] " if upgraded else "")) + String(def["name"]) + (" +1" if upgraded else "")
	var tl := _label(title_str, 20 if narrow else 24, col)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	htxt.add_child(tl)
	var rarity_str := "SUPPLY" if is_supply else String(def.get("rarity", "Relic")).to_upper()
	var meta_str := "%s  •  Base Cost: %dg" % [rarity_str, Relics.base_cost(id)]
	if not is_supply and not Relics.is_consumable(id):
		meta_str += "  •  Sell: %dg" % Relics.sell_value(id, upgraded)
	htxt.add_child(_label(meta_str, 13, GOLD))
	if sealed:
		htxt.add_child(_label("Currently sealed inside a Violet Soul-Vault on this floor!", 13, ACCENT.lightened(0.25)))
	hrow.add_child(htxt)
	inspector_box.add_child(hrow)

	# Base vs Masterwork +1 Stat Comparison!
	var cmp_box: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	cmp_box.add_theme_constant_override("separation", 10)
	inspector_box.add_child(cmp_box)

	var base_card := PanelContainer.new()
	base_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	base_card.add_theme_stylebox_override("panel", _box(PILL_BG, col.darkened(0.35), 2, 10, 12, 10))
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 5)
	bv.add_child(_label("BASE EFFECT", 12, col))
	for sline: String in Relics.get_short_lines(id, false):
		var sl := _label(sline, 14, GOLD if not upgraded else MUTED)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bv.add_child(sl)
	var bdesc := _label(String(def["desc"]), 14, TEXT)
	bdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(bdesc)
	base_card.add_child(bv)
	cmp_box.add_child(base_card)

	if def.has("up_desc"):
		var up_card := PanelContainer.new()
		up_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		up_card.add_theme_stylebox_override("panel", _box(Color("22182e"), GOLD if upgraded else GOLD.darkened(0.30), 2, 10, 12, 10))
		var uv := VBoxContainer.new()
		uv.add_theme_constant_override("separation", 5)
		uv.add_child(_label("[ANVIL] MASTERWORK +1  (%dg base)" % Relics.anvil_base_cost(id), 12, GOLD))
		for sline: String in Relics.get_short_lines(id, true):
			var sl := _label(sline, 14, GOLD)
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			uv.add_child(sl)
		var udesc := _label(String(def["up_desc"]), 14, Color("fff0c2"))
		udesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		uv.add_child(udesc)
		up_card.add_child(uv)
		cmp_box.add_child(up_card)

	# Keyword Glossary
	var kws := Relics.get_keywords(id)
	if not kws.is_empty():
		var kpanel := PanelContainer.new()
		kpanel.add_theme_stylebox_override("panel", _box(Color("1c142b"), ACCENT.darkened(0.25), 1, 10, 12, 10))
		var kv := VBoxContainer.new()
		kv.add_theme_constant_override("separation", 4)
		kv.add_child(_label("KEYWORDS", 12, ACCENT.lightened(0.2)))
		for kw: String in kws:
			var kd := Relics.get_keyword_desc(kw)
			if kd != "":
				var kl := _label("• %s — %s" % [kw, kd], 14, Color("e8dff8"))
				kl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				kv.add_child(kl)
		kpanel.add_child(kv)
		inspector_box.add_child(kpanel)

	# Item Lore
	var lpanel := PanelContainer.new()
	lpanel.add_theme_stylebox_override("panel", _box(PARCHMENT_BG, GOLD.darkened(0.45), 1, 10, 14, 10))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	lv.add_child(_label("CHRONICLE LORE", 12, MUTED))
	var lore_l := _label("\"%s\"" % String(def.get("lore", "Recovered from the forgotten depths.")), 14, Color("ebe1f7"))
	lore_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv.add_child(lore_l)
	lpanel.add_child(lv)
	inspector_box.add_child(lpanel)

	var close_btn := _button("Close Inspector [Esc]", GOLD, 15)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.custom_minimum_size = Vector2(210, 40)
	close_btn.pressed.connect(_close_inspector)
	inspector_box.add_child(close_btn)

	inspector_overlay.visible = true


func _close_inspector() -> void:
	if inspector_overlay != null and inspector_overlay.visible:
		audio.play_ui_click()
		inspector_overlay.visible = false


# --- "What's New" Versioned Changelog Modal ----------------------------------

func _show_changelog() -> void:
	if changelog_overlay == null:
		return
	_past_updates_expanded = false
	_rebuild_changelog_content()
	changelog_overlay.visible = true


func _hide_changelog() -> void:
	if changelog_overlay != null:
		changelog_overlay.visible = false


func _dismiss_changelog() -> void:
	SaveManager.mark_changelog_seen(ChangelogScript.CURRENT_VERSION)
	if audio != null:
		audio.play_ui_click()
	_hide_changelog()


func _rebuild_changelog_content() -> void:
	if changelog_box == null:
		return
	for ch in changelog_box.get_children():
		ch.queue_free()
	var narrow := _is_narrow()
	var latest: Dictionary = ChangelogScript.latest()
	if latest.is_empty():
		return

	var ver := String(latest.get("version", ChangelogScript.CURRENT_VERSION))
	var head := _label("WHAT'S NEW IN DELVESWEEPER v%s" % ver, 20 if narrow else 26, GOLD, true)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	changelog_box.add_child(head)

	var sub := _label("%s  •  v%s (%s)" % [String(latest.get("title", "")), ver, String(latest.get("date", ""))], 14 if narrow else 16, ACCENT.lightened(0.25), true)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	changelog_box.add_child(sub)

	var hi_panel := PanelContainer.new()
	hi_panel.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.30), 2, 10, 14, 12))
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 7)
	for h in latest.get("highlights", []):
		var hl := _label("•  " + String(h), 14, TEXT)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hv.add_child(hl)
	hi_panel.add_child(hv)
	changelog_box.add_child(hi_panel)

	# Past Updates Accordion!
	if ChangelogScript.ENTRIES.size() > 1:
		var acc_btn := _button(("v Hide Past Updates (%d)" if _past_updates_expanded else "> Past Updates (%d earlier releases)") % (ChangelogScript.ENTRIES.size() - 1), ACCENT, 14)
		acc_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		acc_btn.pressed.connect(func() -> void:
			audio.play_ui_click()
			_past_updates_expanded = not _past_updates_expanded
			_rebuild_changelog_content()
		)
		changelog_box.add_child(acc_btn)

		if _past_updates_expanded:
			for i in range(1, ChangelogScript.ENTRIES.size()):
				var entry: Dictionary = ChangelogScript.ENTRIES[i]
				var ep := PanelContainer.new()
				ep.add_theme_stylebox_override("panel", _box(CARD_BG, ACCENT.darkened(0.40), 1, 9, 12, 10))
				var ev := VBoxContainer.new()
				ev.add_theme_constant_override("separation", 4)
				var et := _label("v%s — %s (%s)" % [String(entry["version"]), String(entry["title"]), String(entry["date"])], 14, GOLD)
				et.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				ev.add_child(et)
				for line in entry.get("highlights", []):
					var el := _label("•  " + String(line), 13, MUTED)
					el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					ev.add_child(el)
				ep.add_child(ev)
				changelog_box.add_child(ep)

	var ok_btn := _button("Awesome — Let's Delve! [Esc]", EMERALD, 16)
	ok_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_btn.custom_minimum_size = Vector2(240, 44)
	ok_btn.pressed.connect(_dismiss_changelog)
	changelog_box.add_child(_spacer(4))
	changelog_box.add_child(ok_btn)


# --- Overlay screens ---------------------------------------------------------

func _show_title() -> void:
	_clear_overlay()
	_overlay_mode = "title"
	var narrow := _is_narrow()
	var crest := HBoxContainer.new()
	crest.alignment = BoxContainer.ALIGNMENT_CENTER
	crest.add_theme_constant_override("separation", 8 if narrow else 14)
	var i1 := _sprite_rect("mine.png", 30 if narrow else 44)
	var i2 := _sprite_rect("boss_sovereign.png", 34 if narrow else 48)
	if i2 == null:
		i2 = _sprite_rect("goblin_raider.png", 30 if narrow else 44)
	if i1 != null:
		crest.add_child(i1)
	crest.add_child(_label("DELVESWEEPER", 30 if narrow else 52, GOLD, true))
	if i2 != null:
		crest.add_child(i2)
	overlay_box.add_child(crest)
	var sub := _label("a medieval dungeon roguelike minesweeper  •  12 floors  •  3 Boss Arenas", 14 if narrow else 18, ACCENT.lightened(0.25), true)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(sub)
	overlay_box.add_child(_spacer(4))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.45), 2, 10, 12 if narrow else 18, 10 if narrow else 12))
	var rules := VBoxContainer.new()
	rules.add_theme_constant_override("separation", 5)
	for line: String in HOW_TO:
		var rl := _label("•  " + line, 13 if narrow else 14, TEXT)
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rules.add_child(rl)
	box.add_child(rules)
	overlay_box.add_child(box)
	overlay_box.add_child(_spacer(6))

	var save_sum := SaveManager.get_summary()
	if not save_sum.is_empty():
		var cont_txt := "> Continue — F%d • %d/%d HP • %dg" % [
			int(save_sum["floor_index"]) + 1,
			int(save_sum["hp"]),
			int(save_sum["max_hp"]),
			int(save_sum["gold"]),
		] if narrow else "> Continue Run — F%d (%s) • %d/%d HP • %dg" % [
			int(save_sum["floor_index"]) + 1,
			String(save_sum["floor_name"]),
			int(save_sum["hp"]),
			int(save_sum["max_hp"]),
			int(save_sum["gold"]),
		]
		var cont := _button(cont_txt, EMERALD, 15 if narrow else 18)
		cont.custom_minimum_size = Vector2(260 if narrow else 460, 46 if narrow else 52)
		cont.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_CENTER
		cont.pressed.connect(func() -> void:
			audio.play_ui_click()
			intro_played = true
			SaveManager.load_run(run)
		)
		overlay_box.add_child(cont)
		overlay_box.add_child(_spacer(4))

	var btn_row: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_theme_constant_override("separation", 10 if narrow else 12)

	var start := _button("New Delve" if not save_sum.is_empty() else "Descend Into the Crypt", GOLD, 17 if narrow else 20)
	start.custom_minimum_size = Vector2(210 if narrow else 256, 46 if narrow else 50)
	if narrow:
		start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func() -> void:
		audio.play_ui_click()
		SaveManager.clear_save()
		_begin_with_intro(false)
	)
	btn_row.add_child(start)
	var replay := _button("Watch Anime Intro", ACCENT, 15 if narrow else 16)
	replay.custom_minimum_size = Vector2(175 if narrow else 194, 44 if narrow else 50)
	if narrow:
		replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay.pressed.connect(func() -> void:
		audio.play_ui_click()
		_begin_with_intro(true)
	)
	btn_row.add_child(replay)

	var clog_btn := _button("v%s Changelog" % ChangelogScript.CURRENT_VERSION, CYAN, 14 if narrow else 15)
	clog_btn.custom_minimum_size = Vector2(150 if narrow else 174, 44 if narrow else 50)
	if narrow:
		clog_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clog_btn.pressed.connect(func() -> void:
		audio.play_ui_click()
		_show_changelog()
	)
	btn_row.add_child(clog_btn)
	overlay_box.add_child(btn_row)
	_fit_overlay_panel()
	call_deferred("_fit_overlay_panel")


func _show_pick(title: String, subtitle: String, show_cashout: bool) -> void:
	_clear_overlay()
	_overlay_mode = "pick"
	var narrow := _is_narrow()
	var vsz := _viewport_size()
	var vw := vsz.x
	var tl := _label(title, 22 if narrow else 32, GOLD if show_cashout else ACCENT.lightened(0.15), true)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(tl)
	var sl := _label(subtitle, 13 if narrow else 15, MUTED, true)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(sl)

	if show_cashout and not run.last_cashout.is_empty():
		var co := run.last_cashout
		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_CENTER
		pill.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.3), 2, 10, 10 if narrow else 18, 6 if narrow else 8))
		var hbox := HFlowContainer.new()
		hbox.alignment = FlowContainer.ALIGNMENT_CENTER
		hbox.add_theme_constant_override("h_separation", 12)
		hbox.add_theme_constant_override("v_separation", 4)
		hbox.add_child(_label("Floor Bonus: +%dg" % int(co["floor_bonus"]), 13 if narrow else 15, GOLD))
		hbox.add_child(_label("Interest: +%dg" % int(co["interest"]), 13 if narrow else 15, EMERALD if int(co["interest"]) > 0 else MUTED))
		if bool(co["flawless"]):
			hbox.add_child(_label("Flawless! +%dg" % int(co["flawless_bonus"]), 13 if narrow else 15, CYAN))
		hbox.add_child(_label("Total: +%dg" % int(co["total"]), 14 if narrow else 16, Color("fff3a8")))
		pill.add_child(hbox)
		overlay_box.add_child(pill)

	var card_count := maxi(1, run.reward_options.size())
	if narrow:
		var col_box := VBoxContainer.new()
		col_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_box.add_theme_constant_override("separation", 10)
		var card_w := maxf(220.0, vw - 64.0)
		for i in run.reward_options.size():
			var cbtn := _foil_card(run.reward_options[i], false, -1, false, func() -> void:
				_hide_hover_popover()
				audio.play_ui_click()
				run.choose_reward(i)
			, float(i) * 0.35, card_w, 174.0)
			cbtn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			col_box.add_child(cbtn)
		overlay_box.add_child(col_box)
	else:
		var panel_w := _overlay_target_width("pick", vw, false)
		var inner_w := maxf(320.0, panel_w - 48.0)
		var sep := 14.0
		var card_w := minf(240.0, floorf((inner_w - float(card_count - 1) * sep - 8.0) / float(card_count)))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", int(sep))
		for i in run.reward_options.size():
			row.add_child(_foil_card(run.reward_options[i], false, -1, false, func() -> void:
				_hide_hover_popover()
				audio.play_ui_click()
				run.choose_reward(i)
			, float(i) * 0.35, card_w, 240.0))
		overlay_box.add_child(row)

	if show_cashout:
		var skip := _button("Skip Spoils & Pocket +%dg  ->  Visit Shop" % RunController.SKIP_REWARD_GOLD, GOLD, 14 if narrow else 15)
		skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_CENTER
		skip.custom_minimum_size = Vector2(0, 42)
		skip.pressed.connect(func() -> void:
			_hide_hover_popover()
			audio.play_ui_click()
			run.skip_reward()
		)
		overlay_box.add_child(_spacer(2))
		overlay_box.add_child(skip)

	_fit_overlay_panel()
	call_deferred("_fit_overlay_panel")


func _show_shop() -> void:
	_clear_overlay()
	_overlay_mode = "shop"
	var narrow := _is_narrow()
	var vsz := _viewport_size()
	var vw := vsz.x
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	var icon := _sprite_rect("icon_gold.png", 24 if narrow else 30)
	if icon != null:
		head.add_child(icon)
	var title_txt := "THE PEDDLER'S BLACK MARKET" if not run.shop_legendary.is_empty() else "THE PEDDLER'S CAMP"
	head.add_child(_label(title_txt, 19 if narrow else 26, ACCENT.lightened(0.25) if not run.shop_legendary.is_empty() else GOLD, true))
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

	# Collect shop entries (2 Relics + 2 Supplies + optional Black Market Legendary!)
	var shop_specs: Array[Dictionary] = []
	for i in run.shop_relics.size():
		var item: Dictionary = run.shop_relics[i]
		var idx := i
		shop_specs.append({
			"id": String(item["id"]), "supply": false, "cost": int(item["cost"]), "sold": bool(item["sold"]),
			"phase": float(i) * 0.4,
			"cb": func() -> void:
				_hide_hover_popover()
				run.buy_shop_relic(idx)
		})
	for i in run.shop_supplies.size():
		var item: Dictionary = run.shop_supplies[i]
		var idx := i
		shop_specs.append({
			"id": String(item["id"]), "supply": true, "cost": int(item["cost"]), "sold": bool(item["sold"]),
			"phase": 0.8 + float(i) * 0.4,
			"cb": func() -> void:
				_hide_hover_popover()
				run.buy_shop_supply(idx)
		})
	if not run.shop_legendary.is_empty():
		var leg: Dictionary = run.shop_legendary
		shop_specs.append({
			"id": String(leg["id"]), "supply": false, "cost": int(leg["cost"]), "sold": bool(leg["sold"]),
			"phase": 1.8,
			"cb": func() -> void:
				_hide_hover_popover()
				run.buy_shop_legendary()
		})

	if narrow:
		var shelf_col := VBoxContainer.new()
		shelf_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shelf_col.add_theme_constant_override("separation", 10)
		var card_w := maxf(220.0, vw - 64.0)
		for spec: Dictionary in shop_specs:
			var card := _foil_card(String(spec["id"]), bool(spec["supply"]), int(spec["cost"]), bool(spec["sold"]), spec["cb"], float(spec["phase"]), card_w, 186.0)
			card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			shelf_col.add_child(card)
		overlay_box.add_child(shelf_col)
	else:
		var panel_w := _overlay_target_width("shop", vw, false)
		var inner_w := maxf(320.0, panel_w - 48.0)
		var count := maxi(1, shop_specs.size())
		var single_row_w := floorf((inner_w - float(count - 1) * 10.0 - 8.0) / float(count))
		if count <= 5 and single_row_w >= 170.0:
			var card_w := minf(208.0, single_row_w)
			var shelf_row := HBoxContainer.new()
			shelf_row.alignment = BoxContainer.ALIGNMENT_CENTER
			shelf_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			shelf_row.add_theme_constant_override("separation", 10)
			for spec: Dictionary in shop_specs:
				shelf_row.add_child(_foil_card(String(spec["id"]), bool(spec["supply"]), int(spec["cost"]), bool(spec["sold"]), spec["cb"], float(spec["phase"]), card_w, 226.0))
			overlay_box.add_child(shelf_row)
		else:
			var rows_box := VBoxContainer.new()
			rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rows_box.add_theme_constant_override("separation", 10)
			var per_row := 3
			var card_w := minf(226.0, floorf((inner_w - float(per_row - 1) * 12.0 - 8.0) / float(per_row)))
			var idx := 0
			while idx < shop_specs.size():
				var r := HBoxContainer.new()
				r.alignment = BoxContainer.ALIGNMENT_CENTER
				r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r.add_theme_constant_override("separation", 12)
				for _k in per_row:
					if idx >= shop_specs.size():
						break
					var spec: Dictionary = shop_specs[idx]
					r.add_child(_foil_card(String(spec["id"]), bool(spec["supply"]), int(spec["cost"]), bool(spec["sold"]), spec["cb"], float(spec["phase"]), card_w, 218.0))
					idx += 1
				rows_box.add_child(r)
			overlay_box.add_child(rows_box)

	# MERCHANT'S ANVIL — Forge any owned Relic into a +1 Masterwork!
	var upg_list := run.upgradeable_relics()
	if not upg_list.is_empty():
		var anvil_panel := PanelContainer.new()
		anvil_panel.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.28), 2, 10, 12, 8))
		var av := VBoxContainer.new()
		av.add_theme_constant_override("separation", 6)
		anvil_panel.add_child(av)
		var albl := _label("[ANVIL] MERCHANT'S ANVIL — Forge Owned Relics to Masterwork +1", 13 if narrow else 14, GOLD, true)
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
			btn.mouse_entered.connect(func() -> void:
				if can_pay:
					audio.play_ui_hover()
				_show_hover_popover(rid, false, true, cost, false, "Click to Forge Masterwork +1 for %dg  •  Right-click: Compare" % cost)
			)
			btn.mouse_exited.connect(_hide_hover_popover)
			btn.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
					_open_inspector(rid, false, false, false)
					btn.accept_event()
			)
			if can_pay:
				btn.pressed.connect(func() -> void:
					_hide_hover_popover()
					run.forge_relic(rid)
				)
			var brow := HBoxContainer.new()
			brow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			brow.add_theme_constant_override("separation", 6)
			var ric := _sprite_rect("relic_" + rid + ".png", 20)
			if ric != null:
				brow.add_child(ric)
			var ftxt := "FORGE %s +1 (%dg)" % [Relics.DEFS[rid]["name"], cost]
			brow.add_child(_label(ftxt, 13, GOLD if can_pay else MUTED))
			btn.add_child(brow)
			btn.custom_minimum_size = Vector2(maxf(196.0, ftxt.length() * 8.0 + 44.0), 38.0)
			brow.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			a_row.add_child(btn)
		overlay_box.add_child(anvil_panel)

	var actions: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation", 8 if narrow else 12)
	var rcost := run.reroll_cost()
	var reroll_txt := "Reroll Wares (FREE!)" if rcost == 0 else "Reroll Wares (%dg)" % rcost
	var reroll := _button(reroll_txt, CYAN, 14 if narrow else 15)
	reroll.disabled = run.gold < rcost
	reroll.custom_minimum_size = Vector2(180 if narrow else 205, 40)
	if narrow:
		reroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reroll.pressed.connect(func() -> void:
		_hide_hover_popover()
		run.reroll_shop()
	)
	actions.add_child(reroll)

	var next_idx := run.floor_index + 1
	var next_name: String = RunController.FLOOR_NAMES[clampi(next_idx, 0, RunController.FLOOR_NAMES.size() - 1)]
	var descend := _button("Descend to Floor %d: %s  ->" % [next_idx + 1, next_name], EMERALD, 14 if narrow else 16)
	descend.custom_minimum_size = Vector2(240 if narrow else 325, 40)
	if narrow:
		descend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	descend.pressed.connect(func() -> void:
		_hide_hover_popover()
		audio.play_ui_click()
		run.leave_shop()
	)
	actions.add_child(descend)
	overlay_box.add_child(actions)
	var tip_l := _label("Tip: Click any relic icon in the bottom dock to sell for 50% gold • Right-click any card for +1 & Lore!", 12 if narrow else 13, MUTED, true)
	tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(tip_l)
	_fit_overlay_panel()
	call_deferred("_fit_overlay_panel")


func _show_end(victory: bool) -> void:
	_clear_overlay()
	_overlay_mode = "end"
	var narrow := _is_narrow()
	var title := "THE HOLLOW SOVEREIGN IS VANQUISHED!" if victory else "FALLEN ON FLOOR %d (%s)" % [run.floor_index + 1, run.floor_name()]
	var tl := _label(title, 22 if narrow else 32, EMERALD if victory else RUBY, true)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_box.add_child(tl)
	var s := run.stats
	var names := PackedStringArray()
	for id in run.relics:
		names.append(Relics.DEFS[id]["name"] + (" +1" if run.is_upgraded(id) else ""))
	var lines := [
		"Gold Held: %dg   •   Total Earned: %dg   •   Interest: %dg   •   Stolen by Goblins: %dg" % [run.gold, int(s["gold_earned"]), int(s["interest_earned"]), int(s["gold_stolen"])],
		"Bosses Slain: %d   •   Enemies Slain: %d (Goblins: %d)   •   Vaults: %d   •   Traces: %d" % [int(s.get("bosses_slain", 0)), int(s["enemies_slain"]), int(s["goblins_slain"]), int(s["vaults_opened"]), int(s["traces_found"])],
		"Mines Hit: %d   •   Traps Sprung: %d   •   Shop Purchases: %d" % [int(s["mines_hit"]), int(s["traps_hit"]), int(s["items_bought"])],
		"Relics: %s" % (", ".join(names) if not names.is_empty() else "none"),
		"Run Seed: %d" % run.run_seed,
	]
	for line: String in lines:
		var ll := _label(line, 13 if narrow else 15, TEXT, true)
		ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		overlay_box.add_child(ll)
	var again := _button("Delve Again", GOLD, 18 if narrow else 21)
	again.custom_minimum_size = Vector2(220 if narrow else 240, 46 if narrow else 50)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	again.pressed.connect(func() -> void:
		audio.play_ui_click()
		run.start_run()
	)
	overlay_box.add_child(_spacer(6))
	overlay_box.add_child(again)
	_fit_overlay_panel()
	call_deferred("_fit_overlay_panel")


# --- UI-1: 14px Body Floor + Universal Icon Cards (+ UI-2 Popover/Inspector) -

func _foil_card(id: String, is_supply: bool, price: int, sold: bool, on_press: Callable, phase: float, forced_w: float = -1.0, forced_h: float = -1.0) -> Button:
	var def: Dictionary = Relics.SUPPLIES[id] if is_supply else Relics.DEFS[id]
	var is_leg := (not is_supply) and Relics.is_legendary(id)
	var col := Relics.color_of(id)
	var affordable := price < 0 or run.gold >= price
	var narrow := _is_narrow()
	var card_w := forced_w if forced_w > 0.0 else ((168.0 if narrow else 192.0) if price >= 0 else (180.0 if narrow else 240.0))
	var card_h := forced_h if forced_h > 0.0 else ((188.0 if narrow else 232.0) if price >= 0 else (178.0 if narrow else 240.0))

	var b := Button.new()
	b.custom_minimum_size = Vector2(card_w, card_h)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = sold
	b.pivot_offset = Vector2(card_w * 0.5, card_h * 0.5)

	var bg_col := Color("2b1840") if is_leg else CARD_BG
	var border_col := (GOLD if is_leg else col.darkened(0.15)) if affordable else RUBY.darkened(0.4)
	b.add_theme_stylebox_override("normal", _box(bg_col, border_col, 3 if is_leg else 2, 12))
	b.add_theme_stylebox_override("hover", _box(bg_col.lightened(0.10), GOLD if is_leg else col.lightened(0.15), 3, 12))
	b.add_theme_stylebox_override("pressed", _box(bg_col.darkened(0.08), col, 3, 12))
	b.add_theme_stylebox_override("disabled", _box(CARD_BG.darkened(0.42), Color("3a3344"), 2, 12))
	b.pressed.connect(on_press)

	var sheen := ColorRect.new()
	sheen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var smat: ShaderMaterial = null
	if _foil_shader != null and not sold:
		smat = ShaderMaterial.new()
		smat.shader = _foil_shader
		smat.set_shader_parameter("sheen_color", GOLD.lightened(0.3) if is_leg else col.lightened(0.4))
		smat.set_shader_parameter("phase_offset", phase)
		smat.set_shader_parameter("hover_boost", 0.35 if is_leg else 0.0)
		sheen.material = smat
	else:
		sheen.color = Color(0, 0, 0, 0)
	b.add_child(sheen)

	b.mouse_entered.connect(func() -> void:
		if not sold:
			audio.play_ui_hover()
			if smat != null:
				smat.set_shader_parameter("hover_boost", 1.0)
			var tw := create_tween()
			tw.tween_property(b, "scale", Vector2(1.04, 1.04), 0.11).set_ease(Tween.EASE_OUT)
		_show_hover_popover(id, is_supply, false, price, false)
	)
	b.mouse_exited.connect(func() -> void:
		if smat != null:
			smat.set_shader_parameter("hover_boost", 0.35 if is_leg else 0.0)
		var tw := create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_OUT)
		_hide_hover_popover()
	)
	b.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			_open_inspector(id, is_supply, false, false)
			b.accept_event()
	)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8 if narrow else 10)
	b.add_child(margin)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 3 if narrow else 5)
	margin.add_child(box)

	var tag_txt := "LEGENDARY" if is_leg else ("SUPPLY" if is_supply else ("ACTIVE RELIC" if Relics.is_active(id) else ("INSTANT" if Relics.is_consumable(id) else String(def.get("rarity", "RELIC")).to_upper())))
	box.add_child(_label(tag_txt, 11 if narrow else 12, GOLD if is_leg else MUTED, true))

	var sprite_name := ("supply_" if is_supply else "relic_") + id + ".png"
	var icon := _sprite_rect(sprite_name, 38 if narrow else 48)
	if icon != null:
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if sold:
			icon.modulate = Color(0.45, 0.45, 0.5, 0.55)
		box.add_child(icon)

	var nl := _label(String(def["name"]), 15 if narrow else 16, MUTED if sold else (GOLD if is_leg else col), true)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(nl)

	# UI-1: 14px crisp tag-coded stat lines (zero cramped 11px prose walls, zero tofu emojis!)
	var stats_box := VBoxContainer.new()
	stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_box.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_box.add_theme_constant_override("separation", 2)
	for sline: String in Relics.get_short_lines(id, false):
		var sl := _label(sline, 13 if narrow else 14, MUTED if sold else Color("f6f0ff"), true)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stats_box.add_child(sl)
	box.add_child(stats_box)

	if price >= 0:
		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var p_col := MUTED if sold else (GOLD if affordable else RUBY)
		badge.add_theme_stylebox_override("panel", _box(PILL_BG, p_col.darkened(0.25), 2, 7, 12, 2))
		badge.add_child(_label("SOLD" if sold else "%dg" % price, 14 if narrow else 15, p_col, true))
		box.add_child(badge)

	if not narrow:
		var foot := _label("Hover / RMB: +1 & Lore", 11, MUTED.darkened(0.1), true)
		box.add_child(foot)

	# Mobile-friendly corner [i] inspect icon button!
	var info_btn := Button.new()
	info_btn.text = "i"
	info_btn.focus_mode = Control.FOCUS_NONE
	info_btn.custom_minimum_size = Vector2(24, 24)
	info_btn.anchor_left = 1.0
	info_btn.anchor_right = 1.0
	info_btn.offset_left = -28
	info_btn.offset_right = -4
	info_btn.offset_top = 4
	info_btn.offset_bottom = 28
	info_btn.add_theme_font_size_override("font_size", 13)
	info_btn.add_theme_color_override("font_color", CYAN)
	info_btn.add_theme_stylebox_override("normal", _box(PILL_BG, CYAN.darkened(0.35), 1, 10, 2, 0))
	info_btn.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), CYAN, 1, 10, 2, 0))
	info_btn.add_theme_stylebox_override("pressed", _box(PILL_BG, GOLD, 1, 10, 2, 0))
	info_btn.pressed.connect(func() -> void: _open_inspector(id, is_supply, false, false))
	b.add_child(info_btn)

	return b


func _clear_overlay() -> void:
	_hide_hover_popover()
	if overlay_scroll != null:
		overlay_scroll.scroll_vertical = 0
	for ch in overlay_box.get_children():
		overlay_box.remove_child(ch)
		ch.queue_free()
	overlay.visible = true


# --- UI construction (Responsive + Thermal Eco + Boss HUD + UI-1/2/3!) -------

func _build_ui() -> void:
	swirl_rect = ColorRect.new()
	swirl_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	swirl_rect.color = Color("181224")
	if ResourceLoader.exists("res://shaders/dungeon_swirl.gdshader"):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/dungeon_swirl.gdshader")
		mat.set_shader_parameter("eco_mode", 1.0 if eco_mode else 0.0)
		swirl_rect.material = mat
	add_child(swirl_rect)

	root_margin = MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.clip_contents = true
	for side: String in ["left", "right", "top", "bottom"]:
		root_margin.add_theme_constant_override("margin_" + side, 12)
	add_child(root_margin)

	root_vbox = VBoxContainer.new()
	root_vbox.clip_contents = true
	root_vbox.add_theme_constant_override("separation", 6)
	root_margin.add_child(root_vbox)
	var root := root_vbox

	# Top HUD bar: full rich HFlowContainer on Desktop; compact 2-row HUD on narrow phones!
	top_flow = HFlowContainer.new()
	top_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_flow.add_theme_constant_override("h_separation", 6)
	top_flow.add_theme_constant_override("v_separation", 5)
	root.add_child(top_flow)
	var top := top_flow

	hp_pill = PanelContainer.new()
	hp_pill.add_theme_stylebox_override("panel", _box(PILL_BG, RUBY.darkened(0.35), 2, 9, 8, 4))
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 5)
	hearts = HeartsBar.new()
	hearts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(hearts)
	compact_hp_row = HBoxContainer.new()
	compact_hp_row.visible = false
	compact_hp_row.add_theme_constant_override("separation", 4)
	var ch_icon := _sprite_rect("heart_full.png", 16)
	if ch_icon != null:
		compact_hp_row.add_child(ch_icon)
	compact_hp_label = _label("3/3", 13, RUBY.lightened(0.15))
	compact_hp_row.add_child(compact_hp_label)
	hp_row.add_child(compact_hp_row)
	barrier_badge = _label("AEGIS", 11, GOLD)
	barrier_badge.visible = false
	hp_row.add_child(barrier_badge)
	hp_pill.add_child(hp_row)
	top.add_child(hp_pill)

	floor_label = _label("", 14, TEXT)
	floor_pill = _stat_pill("icon_stairs.png", floor_label, ACCENT)
	top.add_child(floor_pill)

	mines_label = _label("", 15, RUBY.lightened(0.15))
	mine_pill = _stat_pill("icon_mine.png", mines_label, RUBY)
	mine_pill.tooltip_text = "Unflagged mines & traps remaining"
	top.add_child(mine_pill)

	keys_label = _label("", 15, GOLD)
	key_pill = _stat_pill("icon_key.png", keys_label, GOLD)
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

	eco_button = _button("ECO 30", EMERALD, 13)
	eco_button.toggle_mode = true
	eco_button.button_pressed = eco_mode
	eco_button.pressed.connect(_toggle_eco_mode)
	top.add_child(eco_button)

	music_button = _button("BGM [M]", ACCENT, 13)
	music_button.toggle_mode = true
	music_button.pressed.connect(_toggle_music)
	top.add_child(music_button)

	crt_button = _button("CRT [C]", CYAN, 13)
	crt_button.toggle_mode = true
	crt_button.button_pressed = crt_enabled
	crt_button.pressed.connect(_toggle_crt)
	top.add_child(crt_button)

	# Mobile Row 2 (visible ONLY on narrow phones): Active Relic Abilities + Floor Name + Menu Button!
	mobile_row2 = HBoxContainer.new()
	mobile_row2.visible = false
	mobile_row2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mobile_row2.add_theme_constant_override("separation", 6)
	root.add_child(mobile_row2)

	mobile_floor_name_label = _label("", 12, MUTED)
	mobile_floor_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mobile_floor_name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mobile_floor_name_label.clip_text = true
	mobile_floor_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mobile_row2.add_child(mobile_floor_name_label)

	mobile_ability_scroll = ScrollContainer.new()
	mobile_ability_scroll.visible = false
	mobile_ability_scroll.clip_contents = true
	mobile_ability_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mobile_ability_scroll.custom_minimum_size = Vector2(0, 28)
	mobile_ability_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	mobile_ability_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mobile_row2.add_child(mobile_ability_scroll)

	mobile_ability_box = HBoxContainer.new()
	mobile_ability_box.add_theme_constant_override("separation", 4)
	mobile_ability_scroll.add_child(mobile_ability_box)

	mobile_menu_button = _button("Menu", GOLD, 12)
	mobile_menu_button.custom_minimum_size = Vector2(58, 26)
	mobile_menu_button.add_theme_stylebox_override("normal", _box(CARD_BG, GOLD.darkened(0.2), 2, 7, 8, 2))
	mobile_menu_button.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), GOLD, 2, 7, 8, 2))
	mobile_menu_button.add_theme_stylebox_override("pressed", _box(GOLD.darkened(0.45), GOLD, 2, 7, 8, 2))
	mobile_menu_button.pressed.connect(_open_mobile_menu)
	mobile_row2.add_child(mobile_menu_button)

	# Boss HUD Strip (visible ONLY on Boss Floors 4, 8, and 12 — 1 row on Desktop, 2 tight lines on Mobile!)
	boss_hud_panel = PanelContainer.new()
	boss_hud_panel.visible = false
	boss_hud_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_hud_panel.add_theme_stylebox_override("panel", _box(Color("1c0b29", 0.94), RUBY.darkened(0.1), 2, 10, 12, 6))
	root.add_child(boss_hud_panel)

	var bh_vbox := VBoxContainer.new()
	bh_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh_vbox.add_theme_constant_override("separation", 3)
	boss_hud_panel.add_child(bh_vbox)

	boss_hud_top_row = HBoxContainer.new()
	boss_hud_top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_hud_top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	boss_hud_top_row.add_theme_constant_override("separation", 10)
	bh_vbox.add_child(boss_hud_top_row)

	boss_hud_name = _label("BOSS", 15, Color("ffe6f0"))
	boss_hud_top_row.add_child(boss_hud_name)

	boss_hud_phase = _label("PHASE 1/3", 12, ACCENT)
	boss_hud_top_row.add_child(boss_hud_phase)

	boss_hp_wrap = Control.new()
	boss_hp_wrap.custom_minimum_size = Vector2(180, 22)
	boss_hud_hp_bar = ProgressBar.new()
	boss_hud_hp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_hud_hp_bar.show_percentage = false
	boss_hud_hp_bar.add_theme_stylebox_override("background", _box(Color("0e0617"), GOLD.darkened(0.35), 1, 6))
	boss_hud_hp_bar.add_theme_stylebox_override("fill", _box(Color("d62849"), Color("ff6b8a"), 1, 5))
	boss_hp_wrap.add_child(boss_hud_hp_bar)
	boss_hud_hp_text = _label("HP 0/0", 12, Color.WHITE, true)
	boss_hud_hp_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_hud_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_hud_hp_text.add_theme_constant_override("outline_size", 4)
	boss_hud_hp_text.add_theme_color_override("font_outline_color", Color("0d0514"))
	boss_hp_wrap.add_child(boss_hud_hp_text)
	boss_hud_top_row.add_child(boss_hp_wrap)

	boss_hud_meta_inline = HBoxContainer.new()
	boss_hud_meta_inline.alignment = BoxContainer.ALIGNMENT_CENTER
	boss_hud_meta_inline.add_theme_constant_override("separation", 6)
	boss_hud_top_row.add_child(boss_hud_meta_inline)

	boss_hud_meta_row = HBoxContainer.new()
	boss_hud_meta_row.visible = false
	boss_hud_meta_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_hud_meta_row.alignment = BoxContainer.ALIGNMENT_CENTER
	boss_hud_meta_row.add_theme_constant_override("separation", 5)
	bh_vbox.add_child(boss_hud_meta_row)

	# Center board (ALWAYS centered inside full width, clips zoomed board cleanly!)
	board_view = BoardView.new()
	board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_view.clip_contents = true
	root.add_child(board_view)

	# Compact Mobile & Desktop Zoom + Flag Mode + Recall Toolbar right below the board!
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

	zoom_controls_box = HBoxContainer.new()
	zoom_controls_box.alignment = BoxContainer.ALIGNMENT_CENTER
	zoom_controls_box.add_theme_constant_override("separation", 6)
	zflow.add_child(zoom_controls_box)

	mobile_flag_button = _button("DIG", ACCENT, 14)
	mobile_flag_button.toggle_mode = true
	mobile_flag_button.custom_minimum_size = Vector2(118, 36)
	mobile_flag_button.toggled.connect(func(pressed: bool) -> void: _set_flag_mode(pressed, true))
	zoom_controls_box.add_child(mobile_flag_button)

	recall_flags_button = _button("Recall Flags [R]", GOLD, 13)
	recall_flags_button.custom_minimum_size = Vector2(132, 36)
	recall_flags_button.disabled = true
	recall_flags_button.pressed.connect(_on_recall_flags)
	zoom_controls_box.add_child(recall_flags_button)

	zoom_out_button = _button("−", CYAN, 18)
	zoom_out_button.custom_minimum_size = Vector2(38, 36)
	zoom_out_button.tooltip_text = "Zoom out (−)"
	zoom_out_button.pressed.connect(func() -> void:
		audio.play_ui_click()
		board_view.zoom_out()
	)
	zoom_controls_box.add_child(zoom_out_button)

	zoom_reset_button = _button("100%", GOLD, 13)
	zoom_reset_button.custom_minimum_size = Vector2(64, 36)
	zoom_reset_button.tooltip_text = "Reset zoom & pan to 100% (0)"
	zoom_reset_button.pressed.connect(func() -> void:
		audio.play_ui_click()
		board_view.reset_view()
	)
	zoom_controls_box.add_child(zoom_reset_button)

	zoom_in_button = _button("+", CYAN, 18)
	zoom_in_button.custom_minimum_size = Vector2(38, 36)
	zoom_in_button.tooltip_text = "Zoom in (+)"
	zoom_in_button.pressed.connect(func() -> void:
		audio.play_ui_click()
		board_view.zoom_in()
	)
	zoom_controls_box.add_child(zoom_in_button)

	zoom_hint_label = _label("Pinch or +/- to zoom • Hold tile or FLAG to flag • [R] Recall", 12, MUTED, true)
	zoom_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	zoom_hint_label.tooltip_text = "Pinch with 2 fingers or tap +/- to zoom, drag to pan when zoomed, hold any tile or toggle FLAG mode to flag, or press [R] to recall all flags."
	zflow.add_child(zoom_hint_label)

	# Dedicated slim Status & Hover Inspector strip (clipped cleanly, NEVER widens root!)
	status_pill = PanelContainer.new()
	status_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_pill.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.55), 1, 7, 10, 4))
	message_label = _label("", 13, TEXT, true)
	message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_label.clip_text = true
	message_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status_pill.add_child(message_label)
	root.add_child(status_pill)

	# UI-3: Compact 40x40 (34x34 mobile) Framed Pixel-Icon Relic Dock!
	bottom_panel = PanelContainer.new()
	bottom_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_panel.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.45), 2, 9, 10, 4))
	root.add_child(bottom_panel)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 6)
	bottom_panel.add_child(bottom)
	relics_title_label = _label("RELICS:", 12, MUTED)
	bottom.add_child(relics_title_label)

	relic_scroll = ScrollContainer.new()
	relic_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relic_scroll.custom_minimum_size = Vector2(0, 46)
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

	# Dramatic Boss Entry / Spell Cast / Boss Defeat Banner (non-blocking top splash!)
	boss_banner = PanelContainer.new()
	boss_banner.visible = false
	boss_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_banner.anchor_left = 0.5
	boss_banner.anchor_right = 0.5
	boss_banner.anchor_top = 0.0
	boss_banner.offset_left = -360.0
	boss_banner.offset_right = 360.0
	boss_banner.offset_top = 78.0
	var bbv := VBoxContainer.new()
	bbv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bbv.add_theme_constant_override("separation", 2)
	boss_banner_tag = _label("", 12, RUBY, true)
	boss_banner_title = _label("", 22, GOLD, true)
	boss_banner_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_banner_sub = _label("", 14, TEXT, true)
	boss_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bbv.add_child(boss_banner_tag)
	bbv.add_child(boss_banner_title)
	bbv.add_child(boss_banner_sub)
	boss_banner.add_child(bbv)
	add_child(boss_banner)

	# Damage flash
	flash = ColorRect.new()
	flash.color = Color(0.95, 0.14, 0.18, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(flash)

	# Primary Overlay (Title, Spoils, Shop, End)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.offset_bottom = -62.0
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
	overlay_panel.add_theme_stylebox_override("panel", _box(PANEL_BG, GOLD.darkened(0.25), 3, 16, 22, 16))
	center.add_child(overlay_panel)
	overlay_scroll = ScrollContainer.new()
	overlay_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	overlay_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_panel.add_child(overlay_scroll)
	overlay_box = VBoxContainer.new()
	overlay_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_box.add_theme_constant_override("separation", 10)
	overlay_scroll.add_child(overlay_box)

	# Unified Illustrated Codex Overlay (Field Journal [J] + Monster Almanac [B] + Item Vault [I])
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

	# "What's New" Versioned Changelog Modal (mounted BELOW intro/outro cutscenes!)
	changelog_overlay = Control.new()
	changelog_overlay.visible = false
	changelog_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(changelog_overlay)
	var cl_dim := ColorRect.new()
	cl_dim.color = Color(0.02, 0.01, 0.05, 0.84)
	cl_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	changelog_overlay.add_child(cl_dim)
	var cl_center := CenterContainer.new()
	cl_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	changelog_overlay.add_child(cl_center)
	changelog_panel = PanelContainer.new()
	changelog_panel.custom_minimum_size = Vector2(740, 560)
	changelog_panel.add_theme_stylebox_override("panel", _box(PANEL_BG, GOLD, 3, 16, 22, 18))
	cl_center.add_child(changelog_panel)
	var cl_scroll := ScrollContainer.new()
	cl_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	changelog_panel.add_child(cl_scroll)
	changelog_box = VBoxContainer.new()
	changelog_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	changelog_box.add_theme_constant_override("separation", 10)
	cl_scroll.add_child(changelog_box)

	# Mobile Quick-Menu Modal (Codex, Save, Eco, Audio, CRT, Changelog on narrow phones!)
	mobile_menu_overlay = Control.new()
	mobile_menu_overlay.visible = false
	mobile_menu_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(mobile_menu_overlay)
	var mdim := ColorRect.new()
	mdim.color = Color(0.02, 0.01, 0.05, 0.80)
	mdim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mdim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_close_mobile_menu()
	)
	mobile_menu_overlay.add_child(mdim)
	var mcenter := CenterContainer.new()
	mcenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mcenter.mouse_filter = Control.MOUSE_FILTER_PASS
	mobile_menu_overlay.add_child(mcenter)
	mobile_menu_panel = PanelContainer.new()
	mobile_menu_panel.custom_minimum_size = Vector2(320, 380)
	mobile_menu_panel.add_theme_stylebox_override("panel", _box(PANEL_BG, GOLD, 3, 14, 16, 14))
	mcenter.add_child(mobile_menu_panel)
	var mscroll := ScrollContainer.new()
	mscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mobile_menu_panel.add_child(mscroll)
	mobile_menu_box = VBoxContainer.new()
	mobile_menu_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mobile_menu_box.add_theme_constant_override("separation", 8)
	mscroll.add_child(mobile_menu_box)

	# UI-2: Expanded Item Inspector Modal (Right-click or [i] button!)
	inspector_overlay = Control.new()
	inspector_overlay.visible = false
	inspector_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(inspector_overlay)
	var idim := ColorRect.new()
	idim.color = Color(0.02, 0.01, 0.05, 0.82)
	idim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	idim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_close_inspector()
	)
	inspector_overlay.add_child(idim)
	var icenter := CenterContainer.new()
	icenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icenter.mouse_filter = Control.MOUSE_FILTER_PASS
	inspector_overlay.add_child(icenter)
	inspector_panel = PanelContainer.new()
	inspector_panel.custom_minimum_size = Vector2(680, 520)
	inspector_panel.add_theme_stylebox_override("panel", _box(PANEL_BG, GOLD, 3, 14, 24, 20))
	icenter.add_child(inspector_panel)
	var iscroll := ScrollContainer.new()
	iscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inspector_panel.add_child(iscroll)
	inspector_box = VBoxContainer.new()
	inspector_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector_box.add_theme_constant_override("separation", 12)
	iscroll.add_child(inspector_box)

	# UI-2: Floating Hover Popover with Auto Keyword Definition Box (top-level non-blocking!)
	hover_popover = PanelContainer.new()
	hover_popover.visible = false
	hover_popover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_popover.z_index = 150
	hover_popover_box = VBoxContainer.new()
	hover_popover_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_popover_box.add_theme_constant_override("separation", 6)
	hover_popover.add_child(hover_popover_box)
	add_child(hover_popover)

	# Topmost CRT scanline & vignette overlay (hidden completely when OFF to save GPU pass!)
	crt_rect = ColorRect.new()
	crt_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crt_rect.color = Color(0, 0, 0, 0)
	crt_rect.visible = crt_enabled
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
