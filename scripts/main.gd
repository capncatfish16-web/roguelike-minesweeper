extends Control
## Root UI: Balatro-inspired medieval HUD, animated swirl + CRT shaders,
## AudioManager, relic trigger pops, Spoils cash-out, and Merchant Shop.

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

## Floor palettes for the swirling dungeon shader: [color_1, color_2, color_3].
const FLOOR_PALETTES := [
	[Color("25163d"), Color("432261"), Color("0c0714")], # 1: Amethyst Crypt
	[Color("122c29"), Color("225243"), Color("081211")], # 2: Mossy Catacomb
	[Color("12223d"), Color("1f466e"), Color("070e1a")], # 3: Flooded Vaults
	[Color("3b161b"), Color("69271e"), Color("140709")], # 4: Cinder Forge
	[Color("211b2e"), Color("4a371f"), Color("0a0810")], # 5: Obsidian Keep
]
const SHOP_PALETTE := [Color("3a2214"), Color("633818"), Color("140b07")]

const HOW_TO := [
	"Left-click: reveal a tile, attack a slime, unlock a vault, or chord a number.",
	"Right-click: flag.   [F] flag mode   [M] music   [C] CRT   [Esc] cancel ability.",
	"Numbers count mines, traps AND living slimes. Your first click each floor is safe.",
	"Slimes sleep until you uncover a neighbour, then strike every 10 turns. Corner them to slay free!",
	"Earn gold from treasure, slimes & flawless floors — hold gold for +1g interest per 5g (max +10g).",
	"Spend or reroll at the Peddler's Shop between floors. Survive all 5 depths to win!",
]

var run := RunController.new()
var audio: AudioManager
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
var music_button: Button
var crt_button: Button
var ability_box: HBoxContainer
var relic_box: HBoxContainer
var flash: ColorRect
var overlay: Control
var overlay_box: VBoxContainer

var selected_ability := ""
var crt_enabled := true
var _displayed_gold := 0.0
var _gold_pop := 0.0
var _relic_chips: Dictionary = {}
var _foil_shader: Shader
var _tex_cache: Dictionary = {}


func _ready() -> void:
	if ResourceLoader.exists("res://shaders/foil_shimmer.gdshader"):
		_foil_shader = load("res://shaders/foil_shimmer.gdshader")
	audio = AudioManager.new()
	add_child(audio)
	_build_ui()
	board_view.run = run
	board_view.cell_pressed.connect(_on_cell_pressed)
	run.changed.connect(_refresh)
	run.notified.connect(_on_notified)
	run.damaged.connect(_on_damaged)
	run.state_changed.connect(_on_state_changed)
	run.sfx_event.connect(_on_sfx_event)
	run.relic_triggered.connect(_on_relic_triggered)
	_apply_palette(FLOOR_PALETTES[0], true)
	audio.play_bgm("dungeon")
	_show_title()
	_refresh()


func _process(delta: float) -> void:
	# Smooth Balatro-style rolling gold counter!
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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F:
				flag_button.button_pressed = not flag_button.button_pressed
				audio.play_ui_click()
			KEY_M:
				_toggle_music()
			KEY_C:
				_toggle_crt()
			KEY_ESCAPE:
				selected_ability = ""
				_refresh()


# --- Input from the board ----------------------------------------------------

func _on_cell_pressed(p: Vector2i, button: int) -> void:
	match button:
		MOUSE_BUTTON_LEFT:
			if selected_ability != "":
				var id := selected_ability
				selected_ability = ""
				run.use_ability(id, p)
			elif flag_button.button_pressed:
				run.secondary_action(p)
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


# --- RunController signals ---------------------------------------------------

func _on_notified(text: String, pos: Vector2i, color: Color) -> void:
	_set_message(text, color)
	if pos.x >= 0:
		board_view.add_float(text, pos, color)


func _on_sfx_event(kind: String, pos: Vector2i, meta: Dictionary) -> void:
	audio.handle_game_event(kind, meta)
	board_view.trigger_vfx(kind, pos, meta)
	if kind in ["coin", "treasure", "shop_buy", "shop_sell", "floor_clear"]:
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
			_show_pick("Choose a Starting Relic", "Every delve begins with one relic. Hover relics below anytime to re-read them.", false)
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
		var b := _button("%s (%d)" % [Relics.DEFS[id]["name"], n], Relics.color_of(id), 15)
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
		# Give the Button enough room for the inner HBoxContainer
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
	var i2 := _sprite_rect("relic_golden_chalice.png", 44)
	if i1 != null:
		crest.add_child(i1)
	crest.add_child(_label("DELVESWEEPER", 54, GOLD, true))
	if i2 != null:
		crest.add_child(i2)
	overlay_box.add_child(crest)
	overlay_box.add_child(_label("a medieval dungeon roguelike minesweeper", 19, ACCENT.lightened(0.25), true))
	overlay_box.add_child(_spacer(6))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _box(PILL_BG, ACCENT.darkened(0.45), 2, 10, 18, 12))
	var rules := VBoxContainer.new()
	rules.add_theme_constant_override("separation", 6)
	for line: String in HOW_TO:
		rules.add_child(_label("•  " + line, 15, TEXT))
	box.add_child(rules)
	overlay_box.add_child(box)
	overlay_box.add_child(_spacer(8))
	var start := _button("Descend Into the Crypt", GOLD, 24)
	start.custom_minimum_size = Vector2(310, 56)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(func() -> void:
		audio.play_ui_click()
		run.start_run()
	)
	overlay_box.add_child(start)


func _show_pick(title: String, subtitle: String, show_cashout: bool) -> void:
	_clear_overlay()
	overlay_box.add_child(_label(title, 36, GOLD if show_cashout else ACCENT.lightened(0.15), true))
	overlay_box.add_child(_label(subtitle, 16, MUTED, true))

	if show_cashout and not run.last_cashout.is_empty():
		var co := run.last_cashout
		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pill.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.3), 2, 10, 20, 10))
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 20)
		hbox.add_child(_label("Floor Bonus: +%dg" % int(co["floor_bonus"]), 16, GOLD))
		hbox.add_child(_label("Interest: +%dg" % int(co["interest"]), 16, EMERALD if int(co["interest"]) > 0 else MUTED))
		if bool(co["flawless"]):
			hbox.add_child(_label("Flawless! +%dg" % int(co["flawless_bonus"]), 16, CYAN))
		hbox.add_child(_label("Total: +%dg" % int(co["total"]), 17, Color("fff3a8")))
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
		var skip := _button("Skip Spoils & Pocket +%dg  →  Visit Shop" % RunController.SKIP_REWARD_GOLD, GOLD, 17)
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
	overlay_box.add_child(_label(info_line, 16, Color("ffe399"), true))

	# Wares row: 2 Relics + vertical divider + 2 Supplies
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
	var reroll := _button(reroll_txt, CYAN, 18)
	reroll.disabled = run.gold < rcost
	reroll.custom_minimum_size = Vector2(220, 48)
	reroll.pressed.connect(func() -> void: run.reroll_shop())
	actions.add_child(reroll)

	var next_idx := run.floor_index + 1
	var next_name: String = RunController.FLOOR_NAMES[clampi(next_idx, 0, RunController.FLOOR_NAMES.size() - 1)]
	var descend := _button("Descend to Floor %d: %s  →" % [next_idx + 1, next_name], EMERALD, 19)
	descend.custom_minimum_size = Vector2(320, 48)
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
	var title := "YOU CONQUERED THE DEPTHS!" if victory else "FALLEN ON FLOOR %d" % (run.floor_index + 1)
	overlay_box.add_child(_label(title, 40, EMERALD if victory else RUBY, true))
	var s := run.stats
	var names := PackedStringArray()
	for id in run.relics:
		names.append(Relics.DEFS[id]["name"])
	var lines := [
		"Gold Held: %dg   •   Total Earned: %dg   •   Interest Earned: %dg" % [run.gold, int(s["gold_earned"]), int(s["interest_earned"])],
		"Slimes Slain: %d   •   Vaults Opened: %d   •   Shop Purchases: %d" % [int(s["enemies_slain"]), int(s["vaults_opened"]), int(s["items_bought"])],
		"Mines Hit: %d   •   Traps Sprung: %d" % [int(s["mines_hit"]), int(s["traps_hit"])],
		"Relics: %s" % (", ".join(names) if not names.is_empty() else "none"),
		"Run Seed: %d" % run.run_seed,
	]
	for line: String in lines:
		overlay_box.add_child(_label(line, 17, TEXT, true))
	var again := _button("Start New Run", GOLD, 22)
	again.custom_minimum_size = Vector2(260, 54)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	again.pressed.connect(func() -> void:
		audio.play_ui_click()
		run.start_run()
	)
	overlay_box.add_child(_spacer(6))
	overlay_box.add_child(again)


## Balatro-inspired gilded/foil card for both free spoils and Merchant Shop items.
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

	# Foil shimmer overlay shader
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
	# Layer 0: Balatro-inspired animated swirling dungeon shader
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

	# Top HUD bar with color-coded Balatro-style stat pills
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	root.add_child(top)

	var hp_pill := PanelContainer.new()
	hp_pill.add_theme_stylebox_override("panel", _box(PILL_BG, RUBY.darkened(0.35), 2, 9, 10, 5))
	hearts = HeartsBar.new()
	hearts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_pill.add_child(hearts)
	top.add_child(hp_pill)

	floor_label = _label("", 16, TEXT)
	top.add_child(_stat_pill("icon_stairs.png", floor_label, ACCENT))

	mines_label = _label("", 17, RUBY.lightened(0.15))
	var mine_pill := _stat_pill("icon_mine.png", mines_label, RUBY)
	mine_pill.tooltip_text = "Unflagged mines & traps remaining"
	top.add_child(mine_pill)

	keys_label = _label("", 17, GOLD)
	var key_pill := _stat_pill("icon_key.png", keys_label, GOLD)
	key_pill.tooltip_text = "Keys for opening locked vaults"
	top.add_child(key_pill)

	gold_pill = PanelContainer.new()
	gold_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	gold_pill.add_theme_stylebox_override("panel", _box(PILL_BG, GOLD.darkened(0.2), 2, 9, 10, 5))
	var gbox := HBoxContainer.new()
	gbox.add_theme_constant_override("separation", 7)
	var gicon := _sprite_rect("icon_gold.png", 22)
	if gicon != null:
		gbox.add_child(gicon)
	gold_label = _label("0g", 18, GOLD)
	gbox.add_child(gold_label)
	interest_label = _label("+0g int", 13, EMERALD)
	gbox.add_child(interest_label)
	gold_pill.add_child(gbox)
	top.add_child(gold_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	ability_box = HBoxContainer.new()
	ability_box.add_theme_constant_override("separation", 8)
	top.add_child(ability_box)

	flag_button = _button("Flag [F]", RUBY, 15)
	flag_button.toggle_mode = true
	flag_button.pressed.connect(func() -> void: audio.play_ui_click())
	top.add_child(flag_button)

	music_button = _button("Music [M]", ACCENT, 14)
	music_button.toggle_mode = true
	music_button.pressed.connect(_toggle_music)
	top.add_child(music_button)

	crt_button = _button("CRT [C]", CYAN, 14)
	crt_button.toggle_mode = true
	crt_button.button_pressed = crt_enabled
	crt_button.pressed.connect(_toggle_crt)
	top.add_child(crt_button)

	# Center board
	board_view = BoardView.new()
	board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(board_view)

	# Bottom bar (Relics + Status log) — kept above overlay dim so players can sell relics in Shop!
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
	message_label = _label("", 15, TEXT)
	message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom.add_child(message_label)

	# Damage flash
	flash = ColorRect.new()
	flash.color = Color(0.95, 0.14, 0.18, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(flash)

	# Overlay (Title, Spoils, Merchant Shop, End) — leaves bottom relic bar clickable in Shop!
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

	# Topmost CRT scanline & vignette overlay (non-interactive)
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
	p.add_theme_stylebox_override("panel", _box(PILL_BG, accent.darkened(0.35), 2, 9, 10, 5))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	var ic := _sprite_rect(icon_name, 22)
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
	b.add_theme_stylebox_override("normal", _box(CARD_BG, accent.darkened(0.3), 2, 9, 14, 7))
	b.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.1), accent, 2, 9, 14, 7))
	b.add_theme_stylebox_override("pressed", _box(accent.darkened(0.45), accent, 2, 9, 14, 7))
	b.add_theme_stylebox_override("disabled", _box(CARD_BG.darkened(0.32), CARD_BG, 2, 9, 14, 7))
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
