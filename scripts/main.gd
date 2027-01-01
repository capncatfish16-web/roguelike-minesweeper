extends Control
## Root UI: Animated Intro Cutscene, 8-floor Balatro-inspired medieval HUD,
## swirl + CRT + foil shaders, AudioManager, Dungeon Journal Codex ([J]),
## floating Lore Trace parchment toast, Spoils cash-out, and Merchant Shop.

const PANEL_BG := Color("1a1426", 0.95)
const PILL_BG := Color("140f1e", 0.88)
const CARD_BG := Color("251e34")
const ACCENT := Color("a675f5")
const GOLD := Color("f5c542")
const RUBY := Color("fe5f55")
const EMERALD := Color("50d890")
const CYAN := Color("38b6ff")
const TEXT := Color("f3edf9")
const MUTED := Color("a59bb8")

const JOURNAL_PATH := "user://delvesweeper_journal.json"

## 8 bespoke dungeon biome palettes for the swirling backdrop shader.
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
	"Right-click: flag.   [F] flag mode   [J] journal   [M] music   [C] CRT   [Esc] cancel.",
	"Slimes deal HP damage; Goblins steal your gold (slay/corner them to recover 100% + bounty!).",
	"Goblin packs wake & ambush together — corner them cleanly, or isolate the last panicked one.",
	"Symbiotic Tamers share a green Slime Shield — corner the bonded Slime first or sever the tether!",
	"Hold gold for +1g interest per 5g (max +8g). Uncover fallen notes & survive all 8 floors!",
]

var run := RunController.new()
var audio: AudioManager
var intro: IntroCutscene
var swirl_rect: ColorRect
var crt_rect: ColorRect
var board_view: BoardView
var hearts: HeartsBar
var floor_label: Label
var mines_label: Label
var keys_label: Label
var gold_label: Label
var interest_label: Label
var gold_pill: PanelContainer
var message_label: Label
var flag_button: Button
var journal_button: Button
var music_button: Button
var crt_button: Button
var ability_box: HBoxContainer
var relic_box: HBoxContainer
var flash: ColorRect
var overlay: Control
var overlay_box: VBoxContainer
var trace_toast: PanelContainer
var trace_toast_title: Label
var trace_toast_body: Label
var journal_overlay: Control
var journal_list: VBoxContainer

var selected_ability := ""
var crt_enabled := true
var intro_played := false
var _displayed_gold := 0.0
var _gold_pop := 0.0
var _toast_timer := 0.0
var _last_trace_id := ""
var _relic_chips: Dictionary = {}
var _foil_shader: Shader
var _tex_cache: Dictionary = {}
var _saved_traces: Array[String] = []


func _ready() -> void:
	if ResourceLoader.exists("res://shaders/foil_shimmer.gdshader"):
		_foil_shader = load("res://shaders/foil_shimmer.gdshader")
	_load_journal()
	audio = AudioManager.new()
	add_child(audio)
	_build_ui()
	intro = IntroCutscene.new()
	intro.finished.connect(_on_intro_finished)
	# Place IntroCutscene below CRT so scanlines subtly unify the cutscene too!
	add_child(intro)
	move_child(intro, crt_rect.get_index())

	board_view.run = run
	board_view.cell_pressed.connect(_on_cell_pressed)
	board_view.cell_hovered.connect(_on_cell_hovered)
	run.changed.connect(_refresh)
	run.notified.connect(_on_notified)
	run.damaged.connect(_on_damaged)
	run.state_changed.connect(_on_state_changed)
	run.sfx_event.connect(_on_sfx_event)
	run.relic_triggered.connect(_on_relic_triggered)
	run.trace_discovered.connect(_on_trace_discovered)
	_apply_palette(FLOOR_PALETTES[0], true)
	audio.play_bgm("dungeon")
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


func _unhandled_input(event: InputEvent) -> void:
	if intro != null and intro.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F:
				flag_button.button_pressed = not flag_button.button_pressed
				audio.play_ui_click()
			KEY_J:
				_toggle_journal()
			KEY_M:
				_toggle_music()
			KEY_C:
				_toggle_crt()
			KEY_ESCAPE:
				if journal_overlay.visible:
					journal_overlay.visible = false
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
		audio.play_bgm("shop" if run.state == RunController.State.SHOP else "dungeon")
		overlay.visible = run.state != RunController.State.PLAYING


# --- Input from the board ----------------------------------------------------

func _on_cell_pressed(p: Vector2i, button: int) -> void:
	if journal_overlay.visible:
		return
	match button:
		MOUSE_BUTTON_LEFT:
			if selected_ability != "":
				var id := selected_ability
				selected_ability = ""
				run.use_ability(id, p)
			elif flag_button.button_pressed:
				run.secondary_action(p)
			else:
				# Clicking an already-revealed 0-tile with a lore trace re-shows the trace!
				var c := run.board.get_cell(p)
				if c.revealed and c.trace_id != "" and c.adjacent == 0:
					_show_trace_toast(c.trace_id)
					audio.play_sfx("sfx_trace_found", 1.05, -4.0)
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
		var role_name := "Exiled Goblin" if c.goblin_role == "exile" else ("Goblin Tamer" if c.goblin_role == "tamer" else "Goblin Raider")
		var extra := ""
		if c.goblin_role == "tamer" and run.board.has_living_bond(p):
			extra = " • SLIME SHIELD (corner Slime first!)"
		elif not run.board.living_packmates(p).is_empty():
			extra = " • PACK COURAGE (corner to avoid ambush!)"
		elif c.goblin_role == "raider":
			extra = " • PANICKED (no counter!)"
		if c.stolen_gold > 0:
			extra += " • Carrying %dg!" % c.stolen_gold
		var t_str := "%dt" % c.enemy_timer if c.enemy_awake else "sleeping"
		_set_message("%s [%d/%d HP • %s%s]" % [role_name, c.enemy_hp, c.enemy_max_hp, t_str, extra], GOLD)
	elif c.frosted and not c.revealed:
		_set_message("Permafrost Tile — refrozen by a Frost Slime. Click to crack it back open!", CYAN)
	elif run.board.is_tile_spored(p):
		_set_message("Spore Cloud — obscured by a Venom Slime! Slay or corner it to reveal the number.", ACCENT)


func _on_ability_pressed(id: String) -> void:
	audio.play_ui_click()
	selected_ability = "" if selected_ability == id else id
	if selected_ability != "":
		_set_message("Aim %s on any tile (right-click or Esc to cancel)." % Relics.DEFS[id]["name"], CYAN)
	_refresh()


func _toggle_music() -> void:
	var on := audio.toggle_music()
	music_button.text = "Music [M]" if on else "Muted [M]"
	music_button.button_pressed = not on
	audio.play_ui_click()


func _toggle_crt() -> void:
	crt_enabled = not crt_enabled
	crt_button.button_pressed = crt_enabled
	var mat := crt_rect.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("enabled", 1.0 if crt_enabled else 0.0)
	audio.play_ui_click()


# --- Lore Journal & Persistent Codex -----------------------------------------

func _load_journal() -> void:
	if not FileAccess.file_exists(JOURNAL_PATH):
		return
	var txt := FileAccess.get_file_as_string(JOURNAL_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Array:
		for raw in parsed:
			var id := String(raw)
			if Lore.TRACES.has(id) and not _saved_traces.has(id):
				_saved_traces.append(id)


func _save_journal() -> void:
	var f := FileAccess.open(JOURNAL_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_saved_traces))


func _on_trace_discovered(trace_id: String, _pos: Vector2i) -> void:
	if not _saved_traces.has(trace_id):
		_saved_traces.append(trace_id)
		_save_journal()
	_show_trace_toast(trace_id)
	_update_journal_button()


func _show_trace_toast(trace_id: String) -> void:
	if not Lore.TRACES.has(trace_id):
		return
	_last_trace_id = trace_id
	var t: Dictionary = Lore.TRACES[trace_id]
	var f: Dictionary = Lore.FACTIONS[String(t["faction"])]
	var col := Color.html(String(f["color"]))
	trace_toast.add_theme_stylebox_override("panel", _box(Color("1b1526", 0.96), col, 2, 10, 18, 12))
	trace_toast_title.text = "%s  —  %s  (%s)" % [String(f["label"]), String(t["title"]), String(t["author"])]
	trace_toast_title.add_theme_color_override("font_color", col)
	trace_toast_body.text = "\"%s\"   [Press J for Journal]" % String(t["text"])
	trace_toast.visible = true
	trace_toast.modulate.a = 0.0
	_toast_timer = 7.5
	var tw := create_tween()
	tw.tween_property(trace_toast, "modulate:a", 1.0, 0.25)


func _toggle_journal() -> void:
	audio.play_ui_click()
	if journal_overlay.visible:
		journal_overlay.visible = false
		return
	_rebuild_journal()
	journal_overlay.visible = true


func _update_journal_button() -> void:
	if journal_button != null:
		journal_button.text = "Journal (%d/%d) [J]" % [_saved_traces.size(), Lore.TRACES.size()]


func _rebuild_journal() -> void:
	for ch in journal_list.get_children():
		ch.queue_free()
	for faction_key: String in ["company", "search", "ancient", "shadow"]:
		var f: Dictionary = Lore.FACTIONS[faction_key]
		var col := Color.html(String(f["color"]))
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		var ic := _sprite_rect(String(f["icon"]), 22)
		if ic != null:
			head.add_child(ic)
		head.add_child(_label(String(f["label"]), 16, col))
		journal_list.add_child(head)

		for tid in Lore.TRACES.keys():
			var t: Dictionary = Lore.TRACES[tid]
			if String(t["faction"]) != faction_key:
				continue
			var unlocked := _saved_traces.has(tid) or run.discovered_traces.has(tid)
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", _box(CARD_BG if unlocked else PILL_BG, col.darkened(0.35) if unlocked else Color("2b2538"), 2, 8, 14, 10))
			var vb := VBoxContainer.new()
			vb.add_theme_constant_override("separation", 4)
			card.add_child(vb)
			if unlocked:
				vb.add_child(_label("%s  •  %s" % [String(t["title"]), String(t["author"])], 14, col))
				var body := _label("\"%s\"" % String(t["text"]), 14, TEXT)
				body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				vb.add_child(body)
			else:
				vb.add_child(_label("??? — Undiscovered Trace (Floors %d–%d)" % [int(t["min_floor"]) + 1, int(t["max_floor"]) + 1], 13, MUTED))
			journal_list.add_child(card)
		journal_list.add_child(_spacer(6))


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
	flash.color.a = 0.38
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.45)


func _on_state_changed(state: int) -> void:
	selected_ability = ""
	match state:
		RunController.State.PICK_START:
			_apply_palette(FLOOR_PALETTES[0], false)
			audio.play_bgm("dungeon")
			_show_pick("Choose a Starting Relic", "Your company is missing. Claim one relic before clearing Floor 1.", false)
		RunController.State.PLAYING:
			overlay.visible = false
			board_view.clear_effects()
			var pal: Array = FLOOR_PALETTES[clampi(run.floor_index, 0, FLOOR_PALETTES.size() - 1)]
			_apply_palette(pal, false)
			audio.play_bgm("dungeon")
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
	var in_run := run.board != null
	floor_label.text = "F%d/%d %s" % [run.floor_index + 1, run.floor_count(), run.floor_name()]
	mines_label.text = "%d" % (run.board.dangers_left() if in_run else 0)
	keys_label.text = "%d" % run.keys
	var nxt_int := run.interest_preview()
	interest_label.text = "+%dg int" % nxt_int
	gold_pill.tooltip_text = "Gold: %dg\nInterest at floor clear: +1g per %dg held (max +%dg).\nCurrent payout: +%dg." % [
		run.gold, run.interest_step(), run.interest_cap(), nxt_int,
	]
	_update_journal_button()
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
		var b := _button("%s (%d)" % [Relics.DEFS[id]["name"], n], Relics.color_of(id), 14)
		b.toggle_mode = true
		b.button_pressed = selected_ability == id
		b.disabled = n <= 0 or run.state != RunController.State.PLAYING
		b.tooltip_text = Relics.DEFS[id]["desc"]
		b.pressed.connect(_on_ability_pressed.bind(id))
		ability_box.add_child(b)


func _rebuild_relics() -> void:
	_relic_chips.clear()
	for ch in relic_box.get_children():
		ch.queue_free()
	if run.relics.is_empty():
		relic_box.add_child(_label("none yet", 14, MUTED))
		return
	var in_shop := run.state == RunController.State.SHOP
	for id in run.relics:
		var col := Relics.color_of(id)
		var sell_val := Relics.sell_value(id)
		var chip := Button.new()
		chip.focus_mode = Control.FOCUS_NONE
		chip.disabled = not in_shop
		var border := GOLD if in_shop else col.darkened(0.2)
		chip.add_theme_stylebox_override("normal", _box(CARD_BG, border, 2, 7, 8, 4))
		chip.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), GOLD, 2, 7, 8, 4))
		chip.add_theme_stylebox_override("pressed", _box(CARD_BG.darkened(0.1), GOLD, 2, 7, 8, 4))
		chip.add_theme_stylebox_override("disabled", _box(CARD_BG, col.darkened(0.25), 2, 7, 8, 4))
		chip.tooltip_text = Relics.DEFS[id]["desc"] + ("\n\nClick to sell for +%dg!" % sell_val if in_shop else "")
		if in_shop:
			chip.mouse_entered.connect(func() -> void: audio.play_ui_hover())
			chip.pressed.connect(func() -> void: run.sell_relic(id))

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		var icon := _sprite_rect("relic_" + id + ".png", 20)
		if icon != null:
			row.add_child(icon)
		var txt := "%s (+%dg)" % [Relics.DEFS[id]["name"], sell_val] if in_shop else String(Relics.DEFS[id]["name"])
		row.add_child(_label(txt, 14, GOLD if in_shop else col))
		chip.add_child(row)
		chip.custom_minimum_size = Vector2(maxf(110.0, txt.length() * 8.2 + 34.0), 30.0)
		row.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		relic_box.add_child(chip)
		_relic_chips[id] = chip


func _set_message(text: String, color: Color) -> void:
	message_label.text = text
	message_label.add_theme_color_override("font_color", color)


# --- Overlay screens ---------------------------------------------------------

func _show_title() -> void:
	_clear_overlay()
	var crest := HBoxContainer.new()
	crest.alignment = BoxContainer.ALIGNMENT_CENTER
	crest.add_theme_constant_override("separation", 14)
	var i1 := _sprite_rect("mine.png", 44)
	var i2 := _sprite_rect("goblin_raider.png", 44)
	if i1 != null:
		crest.add_child(i1)
	crest.add_child(_label("DELVESWEEPER", 52, GOLD, true))
	if i2 != null:
		crest.add_child(i2)
	overlay_box.add_child(crest)
	overlay_box.add_child(_label("a medieval dungeon roguelike minesweeper  •  8 floors", 18, ACCENT.lightened(0.25), true))
	overlay_box.add_child(_spacer(4))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.45), 2, 10, 18, 12))
	var rules := VBoxContainer.new()
	rules.add_theme_constant_override("separation", 5)
	for line: String in HOW_TO:
		rules.add_child(_label("•  " + line, 14, TEXT))
	box.add_child(rules)
	overlay_box.add_child(box)
	overlay_box.add_child(_spacer(6))
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	var start := _button("Descend Into the Crypt", GOLD, 22)
	start.custom_minimum_size = Vector2(290, 54)
	start.pressed.connect(func() -> void:
		audio.play_ui_click()
		_begin_with_intro(false)
	)
	btn_row.add_child(start)
	var replay := _button("Watch Story Intro", ACCENT, 17)
	replay.custom_minimum_size = Vector2(190, 54)
	replay.pressed.connect(func() -> void:
		audio.play_ui_click()
		_begin_with_intro(true)
	)
	btn_row.add_child(replay)
	overlay_box.add_child(btn_row)


func _show_pick(title: String, subtitle: String, show_cashout: bool) -> void:
	_clear_overlay()
	overlay_box.add_child(_label(title, 36, GOLD if show_cashout else ACCENT.lightened(0.15), true))
	overlay_box.add_child(_label(subtitle, 15, MUTED, true))

	if show_cashout and not run.last_cashout.is_empty():
		var co := run.last_cashout
		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pill.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.3), 2, 10, 20, 9))
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 20)
		hbox.add_child(_label("Floor Bonus: +%dg" % int(co["floor_bonus"]), 15, GOLD))
		hbox.add_child(_label("Interest: +%dg" % int(co["interest"]), 15, EMERALD if int(co["interest"]) > 0 else MUTED))
		if bool(co["flawless"]):
			hbox.add_child(_label("Flawless! +%dg" % int(co["flawless_bonus"]), 15, CYAN))
		hbox.add_child(_label("Total: +%dg" % int(co["total"]), 16, Color("fff3a8")))
		pill.add_child(hbox)
		overlay_box.add_child(pill)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	for i in run.reward_options.size():
		row.add_child(_foil_card(run.reward_options[i], false, -1, false, func() -> void:
			audio.play_ui_click()
			run.choose_reward(i)
		, float(i) * 0.35))
	overlay_box.add_child(row)

	if show_cashout:
		var skip := _button("Skip Spoils & Pocket +%dg  →  Visit Shop" % RunController.SKIP_REWARD_GOLD, GOLD, 16)
		skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		skip.pressed.connect(func() -> void:
			audio.play_ui_click()
			run.skip_reward()
		)
		overlay_box.add_child(_spacer(2))
		overlay_box.add_child(skip)


func _show_shop() -> void:
	_clear_overlay()
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 14)
	var icon := _sprite_rect("icon_gold.png", 36)
	if icon != null:
		head.add_child(icon)
	head.add_child(_label("THE PEDDLER'S CAMP", 34, GOLD, true))
	overlay_box.add_child(head)

	var info_line := "Gold: %dg   •   Next Floor Interest: +%dg (max +%dg at %dg)" % [
		run.gold, run.interest_preview(), run.interest_cap(), run.interest_cap() * run.interest_step(),
	]
	if run.has_relic("merchant_ledger"):
		info_line += "   •   Ledger: 25% OFF!"
	overlay_box.add_child(_label(info_line, 15, Color("ffe399"), true))

	var shelf := HBoxContainer.new()
	shelf.alignment = BoxContainer.ALIGNMENT_CENTER
	shelf.add_theme_constant_override("separation", 14)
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
	overlay_box.add_child(shelf)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 18)
	var rcost := run.reroll_cost()
	var reroll_txt := "Reroll Wares (FREE!)" if rcost == 0 else "Reroll Wares (%dg)" % rcost
	var reroll := _button(reroll_txt, CYAN, 17)
	reroll.disabled = run.gold < rcost
	reroll.custom_minimum_size = Vector2(220, 48)
	reroll.pressed.connect(func() -> void: run.reroll_shop())
	actions.add_child(reroll)

	var next_idx := run.floor_index + 1
	var next_name: String = RunController.FLOOR_NAMES[clampi(next_idx, 0, RunController.FLOOR_NAMES.size() - 1)]
	var descend := _button("Descend to Floor %d: %s  →" % [next_idx + 1, next_name], EMERALD, 18)
	descend.custom_minimum_size = Vector2(330, 48)
	descend.pressed.connect(func() -> void:
		audio.play_ui_click()
		run.leave_shop()
	)
	actions.add_child(descend)
	overlay_box.add_child(_spacer(4))
	overlay_box.add_child(actions)
	overlay_box.add_child(_label("Tip: Click any relic you own in the bottom bar to sell it for gold!", 14, MUTED, true))


func _show_end(victory: bool) -> void:
	_clear_overlay()
	var title := "THE HOLLOW SANCTUM IS CLEARED!" if victory else "FALLEN ON FLOOR %d (%s)" % [run.floor_index + 1, run.floor_name()]
	overlay_box.add_child(_label(title, 36, EMERALD if victory else RUBY, true))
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
		overlay_box.add_child(_label(line, 16, TEXT, true))
	var again := _button("Delve Again", GOLD, 22)
	again.custom_minimum_size = Vector2(260, 52)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	again.pressed.connect(func() -> void:
		audio.play_ui_click()
		run.start_run()
	)
	overlay_box.add_child(_spacer(6))
	overlay_box.add_child(again)


func _foil_card(id: String, is_supply: bool, price: int, sold: bool, on_press: Callable, phase: float) -> Button:
	var def: Dictionary = Relics.SUPPLIES[id] if is_supply else Relics.DEFS[id]
	var col := Relics.color_of(id)
	var affordable := price < 0 or run.gold >= price
	var card_w := 215.0 if price >= 0 else 248.0
	var card_h := 248.0 if price >= 0 else 230.0

	var b := Button.new()
	b.custom_minimum_size = Vector2(card_w, card_h)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = sold
	b.pivot_offset = Vector2(card_w * 0.5, card_h * 0.5)

	var border_col := col.darkened(0.2) if affordable else RUBY.darkened(0.4)
	b.add_theme_stylebox_override("normal", _box(CARD_BG, border_col, 2, 12))
	b.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.09), col.lightened(0.15), 3, 12))
	b.add_theme_stylebox_override("pressed", _box(CARD_BG.darkened(0.08), col, 3, 12))
	b.add_theme_stylebox_override("disabled", _box(CARD_BG.darkened(0.42), Color("3a3344"), 2, 12))
	b.pressed.connect(on_press)

	var sheen := ColorRect.new()
	sheen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _foil_shader != null and not sold:
		var smat := ShaderMaterial.new()
		smat.shader = _foil_shader
		smat.set_shader_parameter("sheen_color", col.lightened(0.4))
		smat.set_shader_parameter("phase_offset", phase)
		smat.set_shader_parameter("hover_boost", 0.0)
		sheen.material = smat
		b.mouse_entered.connect(func() -> void:
			audio.play_ui_hover()
			smat.set_shader_parameter("hover_boost", 1.0)
			var tw := create_tween()
			tw.tween_property(b, "scale", Vector2(1.04, 1.04), 0.11).set_ease(Tween.EASE_OUT)
		)
		b.mouse_exited.connect(func() -> void:
			smat.set_shader_parameter("hover_boost", 0.0)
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
		margin.add_theme_constant_override("margin_" + side, 14)
	b.add_child(margin)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 7)
	margin.add_child(box)

	var tag_txt := "SUPPLY" if is_supply else ("ACTIVE RELIC" if Relics.is_active(id) else ("INSTANT" if Relics.is_consumable(id) else String(def.get("rarity", "RELIC")).to_upper()))
	box.add_child(_label(tag_txt, 11, MUTED, true))

	var sprite_name := ("supply_" if is_supply else "relic_") + id + ".png"
	var icon := _sprite_rect(sprite_name, 56)
	if icon != null:
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if sold:
			icon.modulate = Color(0.45, 0.45, 0.5, 0.55)
		box.add_child(icon)

	box.add_child(_label(String(def["name"]), 19, MUTED if sold else col, true))
	var desc := _label(String(def["desc"]), 13, MUTED if sold else TEXT, true)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(desc)

	if price >= 0:
		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var p_col := MUTED if sold else (GOLD if affordable else RUBY)
		badge.add_theme_stylebox_override("panel", _box(PILL_BG, p_col.darkened(0.25), 2, 7, 14, 3))
		badge.add_child(_label("SOLD" if sold else "%dg" % price, 16, p_col, true))
		box.add_child(badge)

	return b


func _clear_overlay() -> void:
	for ch in overlay_box.get_children():
		overlay_box.remove_child(ch)
		ch.queue_free()
	overlay.visible = true


# --- UI construction ---------------------------------------------------------

func _build_ui() -> void:
	swirl_rect = ColorRect.new()
	swirl_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	swirl_rect.color = Color("181224")
	if ResourceLoader.exists("res://shaders/dungeon_swirl.gdshader"):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/dungeon_swirl.gdshader")
		swirl_rect.material = mat
	add_child(swirl_rect)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	# Top HUD bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	root.add_child(top)

	var hp_pill := PanelContainer.new()
	hp_pill.add_theme_stylebox_override("panel", _box(PILL_BG, RUBY.darkened(0.35), 2, 9, 10, 5))
	hearts = HeartsBar.new()
	hearts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_pill.add_child(hearts)
	top.add_child(hp_pill)

	floor_label = _label("", 15, TEXT)
	top.add_child(_stat_pill("icon_stairs.png", floor_label, ACCENT))

	mines_label = _label("", 16, RUBY.lightened(0.15))
	var mine_pill := _stat_pill("icon_mine.png", mines_label, RUBY)
	mine_pill.tooltip_text = "Unflagged mines & traps remaining"
	top.add_child(mine_pill)

	keys_label = _label("", 16, GOLD)
	var key_pill := _stat_pill("icon_key.png", keys_label, GOLD)
	key_pill.tooltip_text = "Keys for opening locked vaults"
	top.add_child(key_pill)

	gold_pill = PanelContainer.new()
	gold_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	gold_pill.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.2), 2, 9, 10, 5))
	var gbox := HBoxContainer.new()
	gbox.add_theme_constant_override("separation", 6)
	var gicon := _sprite_rect("icon_gold.png", 20)
	if gicon != null:
		gbox.add_child(gicon)
	gold_label = _label("0g", 17, GOLD)
	gbox.add_child(gold_label)
	interest_label = _label("+0g int", 12, EMERALD)
	gbox.add_child(interest_label)
	gold_pill.add_child(gbox)
	top.add_child(gold_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	ability_box = HBoxContainer.new()
	ability_box.add_theme_constant_override("separation", 6)
	top.add_child(ability_box)

	flag_button = _button("Flag [F]", RUBY, 14)
	flag_button.toggle_mode = true
	flag_button.pressed.connect(func() -> void: audio.play_ui_click())
	top.add_child(flag_button)

	journal_button = _button("Journal (0/16) [J]", GOLD, 13)
	journal_button.pressed.connect(_toggle_journal)
	top.add_child(journal_button)

	music_button = _button("Music [M]", ACCENT, 13)
	music_button.toggle_mode = true
	music_button.pressed.connect(_toggle_music)
	top.add_child(music_button)

	crt_button = _button("CRT [C]", CYAN, 13)
	crt_button.toggle_mode = true
	crt_button.button_pressed = crt_enabled
	crt_button.pressed.connect(_toggle_crt)
	top.add_child(crt_button)

	# Center board
	board_view = BoardView.new()
	board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(board_view)

	# Bottom Relic & Message bar
	var bottom_panel := PanelContainer.new()
	bottom_panel.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.5), 2, 9, 12, 6))
	root.add_child(bottom_panel)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	bottom_panel.add_child(bottom)
	bottom.add_child(_label("RELICS:", 13, MUTED))
	relic_box = HBoxContainer.new()
	relic_box.add_theme_constant_override("separation", 8)
	bottom.add_child(relic_box)
	message_label = _label("", 14, TEXT)
	message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom.add_child(message_label)

	# Floating Lore Trace Parchment Toast (non-blocking at top-center!)
	trace_toast = PanelContainer.new()
	trace_toast.visible = false
	trace_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trace_toast.anchor_left = 0.5
	trace_toast.anchor_right = 0.5
	trace_toast.anchor_top = 0.0
	trace_toast.offset_left = -360.0
	trace_toast.offset_right = 360.0
	trace_toast.offset_top = 64.0
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trace_toast_title = _label("", 13, GOLD)
	trace_toast_body = _label("", 14, TEXT)
	trace_toast_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(trace_toast_title)
	tv.add_child(trace_toast_body)
	trace_toast.add_child(tv)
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
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(PANEL_BG, GOLD.darkened(0.25), 3, 16, 28, 22))
	center.add_child(panel)
	overlay_box = VBoxContainer.new()
	overlay_box.add_theme_constant_override("separation", 10)
	panel.add_child(overlay_box)

	# Dungeon Journal Codex Overlay ([J])
	journal_overlay = Control.new()
	journal_overlay.visible = false
	journal_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(journal_overlay)
	var jdim := ColorRect.new()
	jdim.color = Color(0.02, 0.01, 0.05, 0.82)
	jdim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	journal_overlay.add_child(jdim)
	var jcenter := CenterContainer.new()
	jcenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	journal_overlay.add_child(jcenter)
	var jpanel := PanelContainer.new()
	jpanel.custom_minimum_size = Vector2(780, 560)
	jpanel.add_theme_stylebox_override("panel", _box(PANEL_BG, GOLD.darkened(0.2), 3, 16, 24, 20))
	jcenter.add_child(jpanel)
	var jroot := VBoxContainer.new()
	jroot.add_theme_constant_override("separation", 10)
	jpanel.add_child(jroot)
	var jhead := HBoxContainer.new()
	var jtitle := _label("DUNGEON JOURNAL — FALLEN TRACES & LORE", 22, GOLD)
	jtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jhead.add_child(jtitle)
	var jclose := _button("Close [J]", RUBY, 14)
	jclose.pressed.connect(func() -> void: journal_overlay.visible = false)
	jhead.add_child(jclose)
	jroot.add_child(jhead)
	var jscroll := ScrollContainer.new()
	jscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	jscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	jroot.add_child(jscroll)
	journal_list = VBoxContainer.new()
	journal_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal_list.add_theme_constant_override("separation", 8)
	jscroll.add_child(journal_list)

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
	p.add_theme_stylebox_override("panel", _box(PILL_BG, accent.darkened(0.35), 2, 9, 9, 5))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	var ic := _sprite_rect(icon_name, 20)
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


func _button(text: String, accent: Color, font_size: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", MUTED.darkened(0.35))
	b.add_theme_stylebox_override("normal", _box(CARD_BG, accent.darkened(0.3), 2, 9, 12, 7))
	b.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), accent, 2, 9, 12, 7))
	b.add_theme_stylebox_override("pressed", _box(accent.darkened(0.45), accent, 2, 9, 12, 7))
	b.add_theme_stylebox_override("disabled", _box(CARD_BG.darkened(0.32), CARD_BG, 2, 9, 12, 7))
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
