extends Control
## Root UI: HUD, board view and overlay screens (title, relic pick, end).
## All game rules live in RunController.

const BG := Color("17131f")
const PANEL_BG := Color("221c2d")
const CARD_BG := Color("2c2538")
const ACCENT := Color("9b7fe6")
const TEXT := Color("ece6f6")
const MUTED := Color("9c93ad")

const HOW_TO := [
	"Left-click: reveal a tile, attack a slime, open a vault, or chord a number.",
	"Right-click: flag.   [F] toggles flag mode.   [Esc] cancels an ability.",
	"Numbers count mines, traps AND living slimes.",
	"Mines cost 1 HP. Traps sound an alarm. Slimes sleep until you reveal a tile next to one,",
	"then strike every time their timer hits 0. Corner a slime by revealing every safe tile",
	"around it, or attack it directly (it hits back while it lives).",
	"Vaults need a key. Clear every safe tile to descend. Survive 5 floors to win.",
]

var run := RunController.new()
var board_view: BoardView
var hearts: HeartsBar
var floor_label: Label
var mines_label: Label
var keys_label: Label
var gold_label: Label
var message_label: Label
var flag_button: Button
var ability_box: HBoxContainer
var relic_box: HBoxContainer
var flash: ColorRect
var overlay: Control
var overlay_box: VBoxContainer
var selected_ability := ""


func _ready() -> void:
	_build_ui()
	board_view.run = run
	board_view.cell_pressed.connect(_on_cell_pressed)
	run.changed.connect(_refresh)
	run.notified.connect(_on_notified)
	run.damaged.connect(_on_damaged)
	run.state_changed.connect(_on_state_changed)
	_show_title()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F:
				flag_button.button_pressed = not flag_button.button_pressed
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
			else:
				run.secondary_action(p)
		MOUSE_BUTTON_MIDDLE:
			run.primary_action(p)
	_refresh()


func _on_ability_pressed(id: String) -> void:
	selected_ability = "" if selected_ability == id else id
	if selected_ability != "":
		_set_message("Choose a tile for %s (right-click to cancel)." % Relics.DEFS[id]["name"], Color("7fd6ff"))
	_refresh()


# --- RunController signals ---------------------------------------------------

func _on_notified(text: String, pos: Vector2i, color: Color) -> void:
	_set_message(text, color)
	if pos.x >= 0:
		board_view.add_float(text, pos, color)


func _on_damaged(amount: int) -> void:
	board_view.shake(6.0 + amount * 3.0)
	flash.color.a = 0.35
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.45)


func _on_state_changed(state: int) -> void:
	selected_ability = ""
	match state:
		RunController.State.PICK_START:
			_show_pick("Choose a starting relic", "Every run begins with one relic. Hover the HUD later to re-read it.")
		RunController.State.REWARD:
			_show_pick("Floor %d cleared!" % (run.floor_index + 1), "Choose a reward before descending.")
		RunController.State.PLAYING:
			overlay.visible = false
			board_view.clear_effects()
		RunController.State.GAME_OVER:
			# Let the explosion and revealed mines register before the screen.
			await get_tree().create_timer(1.0).timeout
			if run.state == RunController.State.GAME_OVER:
				_show_end(false)
		RunController.State.VICTORY:
			await get_tree().create_timer(0.6).timeout
			if run.state == RunController.State.VICTORY:
				_show_end(true)
	_refresh()


# --- HUD ---------------------------------------------------------------------

func _refresh() -> void:
	hearts.set_values(run.hp, run.max_hp)
	var in_run := run.board != null
	floor_label.text = "Floor %d / %d" % [run.floor_index + 1, run.floor_count()]
	mines_label.text = "Mines left: %d" % (run.board.dangers_left() if in_run else 0)
	keys_label.text = "Keys: %d" % run.keys
	gold_label.text = "Gold: %d" % run.gold
	_rebuild_abilities()
	_rebuild_relics()
	board_view.preview = selected_ability
	board_view.queue_redraw()


func _rebuild_abilities() -> void:
	for ch in ability_box.get_children():
		ch.queue_free()
	for id in run.relics:
		if not Relics.is_active(id):
			continue
		var n := int(run.charges.get(id, 0))
		var b := _button("%s (%d)" % [Relics.DEFS[id]["name"], n], Relics.color_of(id))
		b.toggle_mode = true
		b.button_pressed = selected_ability == id
		b.disabled = n <= 0 or run.state != RunController.State.PLAYING
		b.tooltip_text = Relics.DEFS[id]["desc"]
		b.pressed.connect(_on_ability_pressed.bind(id))
		ability_box.add_child(b)


func _rebuild_relics() -> void:
	for ch in relic_box.get_children():
		ch.queue_free()
	if run.relics.is_empty():
		relic_box.add_child(_label("none yet", 15, MUTED))
	for id in run.relics:
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.tooltip_text = Relics.DEFS[id]["desc"]
		var col := Relics.color_of(id)
		chip.add_theme_stylebox_override("panel", _box(CARD_BG, col.darkened(0.2), 2, 6, 8, 4))
		chip.add_child(_label(Relics.DEFS[id]["name"], 15, col))
		relic_box.add_child(chip)


func _set_message(text: String, color: Color) -> void:
	message_label.text = text
	message_label.add_theme_color_override("font_color", color)


# --- Overlay screens ---------------------------------------------------------

func _show_title() -> void:
	_clear_overlay()
	overlay_box.add_child(_label("DELVESWEEPER", 54, ACCENT, true))
	overlay_box.add_child(_label("a roguelike minesweeper", 20, MUTED, true))
	overlay_box.add_child(_spacer(8))
	for line: String in HOW_TO:
		overlay_box.add_child(_label("•  " + line, 17, TEXT))
	overlay_box.add_child(_spacer(8))
	var start := _button("Start Run", ACCENT, 24)
	start.custom_minimum_size = Vector2(240, 54)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(func() -> void: run.start_run())
	overlay_box.add_child(start)


func _show_pick(title: String, subtitle: String) -> void:
	_clear_overlay()
	overlay_box.add_child(_label(title, 36, ACCENT, true))
	overlay_box.add_child(_label(subtitle, 18, MUTED, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	for i in run.reward_options.size():
		row.add_child(_relic_card(run.reward_options[i], i))
	overlay_box.add_child(row)


func _show_end(victory: bool) -> void:
	_clear_overlay()
	var title := "You escaped the depths!" if victory else "You died on floor %d" % (run.floor_index + 1)
	overlay_box.add_child(_label(title, 40, Color("6ad38a") if victory else Color("ff6b6b"), true))
	var s := run.stats
	var names := PackedStringArray()
	for id in run.relics:
		names.append(Relics.DEFS[id]["name"])
	var lines := [
		"Gold: %d" % run.gold,
		"Slimes slain: %d    Vaults opened: %d" % [s["enemies_slain"], s["vaults_opened"]],
		"Mines hit: %d    Traps sprung: %d" % [s["mines_hit"], s["traps_hit"]],
		"Relics: %s" % (", ".join(names) if not names.is_empty() else "none"),
		"Seed: %d" % run.run_seed,
	]
	for line: String in lines:
		overlay_box.add_child(_label(line, 19, TEXT, true))
	var again := _button("New Run", ACCENT, 24)
	again.custom_minimum_size = Vector2(240, 54)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	again.pressed.connect(func() -> void: run.start_run())
	overlay_box.add_child(_spacer(6))
	overlay_box.add_child(again)


func _relic_card(id: String, index: int) -> Button:
	var col := Relics.color_of(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(250, 190)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _box(CARD_BG, col.darkened(0.35), 2, 12))
	b.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.07), col, 3, 12))
	b.add_theme_stylebox_override("pressed", _box(CARD_BG.darkened(0.1), col, 3, 12))
	b.pressed.connect(func() -> void: run.choose_reward(index))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	b.add_child(margin)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var tag := "ACTIVE" if Relics.is_active(id) else ("INSTANT" if Relics.is_consumable(id) else "PASSIVE")
	box.add_child(_label(tag, 13, MUTED))
	box.add_child(_label(Relics.DEFS[id]["name"], 24, col))
	var desc := _label(Relics.DEFS[id]["desc"], 16, TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(desc)
	return b


func _clear_overlay() -> void:
	for ch in overlay_box.get_children():
		overlay_box.remove_child(ch)
		ch.queue_free()
	overlay.visible = true


# --- UI construction ---------------------------------------------------------

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	root.add_child(top)
	hearts = HeartsBar.new()
	hearts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(hearts)
	floor_label = _label("", 20, TEXT)
	top.add_child(floor_label)
	mines_label = _label("", 20, Color("ff9f9f"))
	top.add_child(mines_label)
	keys_label = _label("", 20, Color("e3b341"))
	top.add_child(keys_label)
	gold_label = _label("", 20, Color("ffd166"))
	top.add_child(gold_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	ability_box = HBoxContainer.new()
	ability_box.add_theme_constant_override("separation", 8)
	top.add_child(ability_box)
	flag_button = _button("Flag mode [F]", Color("ff4d5e"))
	flag_button.toggle_mode = true
	top.add_child(flag_button)

	board_view = BoardView.new()
	board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(board_view)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	root.add_child(bottom)
	bottom.add_child(_label("Relics:", 15, MUTED))
	relic_box = HBoxContainer.new()
	relic_box.add_theme_constant_override("separation", 8)
	bottom.add_child(relic_box)
	message_label = _label("", 17, TEXT)
	message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom.add_child(message_label)

	flash = ColorRect.new()
	flash.color = Color(0.9, 0.1, 0.15, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(flash)

	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(PANEL_BG, ACCENT.darkened(0.3), 2, 16, 32, 28))
	center.add_child(panel)
	overlay_box = VBoxContainer.new()
	overlay_box.add_theme_constant_override("separation", 12)
	panel.add_child(overlay_box)


func _label(text: String, font_size: int, color: Color, centered: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(text: String, accent: Color, font_size: int = 17) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", MUTED.darkened(0.3))
	b.add_theme_stylebox_override("normal", _box(CARD_BG, accent.darkened(0.4), 2, 8, 14, 8))
	b.add_theme_stylebox_override("hover", _box(CARD_BG.lightened(0.08), accent, 2, 8, 14, 8))
	b.add_theme_stylebox_override("pressed", _box(accent.darkened(0.45), accent, 2, 8, 14, 8))
	b.add_theme_stylebox_override("disabled", _box(CARD_BG.darkened(0.25), CARD_BG, 2, 8, 14, 8))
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
