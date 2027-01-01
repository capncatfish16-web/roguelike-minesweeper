extends SceneTree
## UI smoke test verifying:
## 1. Dark-Fantasy Anime Animated Intro Cutscene (Shot 3 Blazing Slash Impact + Shot 5 Hollow Sovereign Close-Up)
## 2. Title Screen with crash-proof Auto-Save "▶ Continue Run" button
## 3. Item Vault Codex [I] expanded Relic Lore + Masterwork +1 preview page
## Run: godot --path . -s res://tests/ui_smoke.gd -- <out_dir>

var main: Control
var frame := 0
var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	frame += 1
	var run: RunController = main.run
	match frame:
		4:
			# 1. Anime Intro Cutscene — Shot 3: Blazing Greatsword Sakuga Slash Impact!
			main.overlay.visible = false
			main.intro.play(main.audio)
			main.intro.jump_to_shot(2, 0.55)
		10:
			_shot("10_anime_intro_slash")
			# 2. Anime Intro Cutscene — Shot 5: Hollow Sovereign Close-Up + Lightning!
			main.intro.jump_to_shot(4, 1.0)
		16:
			_shot("11_anime_intro_sovereign")
			main.intro.stop_and_finish()
			# 3. Simulate a saved mid-run on Floor 6 and reload Title Screen to verify "▶ Continue Run"!
			run.start_run(77)
			run.choose_reward(0)
			run.floor_index = 5
			run.hp = 3
			run.max_hp = 4
			run.gold = 142
			run.relics = ["eclipse_crown", "wyrmfang_blade", "sharp_sword", "flagsmith_belt"]
			run.upgraded_relics["eclipse_crown"] = true
			run.start_floor()
			SaveManager.save_run(run)
			main._show_title()
		24:
			_shot("12_title_continue_save")
			# 4. Open Item Vault [I] and expand Legendary Eclipse Crown to verify Lore + Masterwork +1!
			main._item_stats["eclipse_crown"] = {"found": 1, "forged": 1}
			main._item_stats["wyrmfang_blade"] = {"found": 1, "forged": 0}
			main._item_stats["flagsmith_belt"] = {"found": 2, "forged": 1}
			main._codex_tab = "items"
			main._expanded_item_id = "eclipse_crown"
			main._open_codex("items")
		32:
			_shot("13_item_vault_codex")
			main._close_codex()
			SaveManager.clear_save()
			# 5. Mobile Portrait (430x844) on Floor 1 — verify responsive HUD, board & zoom/flag toolbar!
			run.start_run(77)
			run.choose_reward(0)
			run.primary_action(Vector2i(4, 4))
			main.trace_toast.visible = false
			# Place a flag on an unrevealed corner tile so flags are visible too
			for p in run.board.all_positions():
				var c := run.board.get_cell(p)
				if not c.revealed and not c.is_living_enemy() and c.kind != Cell.Kind.LOCKED:
					run.secondary_action(p)
					break
			root.min_size = Vector2i.ZERO
			root.size = Vector2i(430, 844)
			DisplayServer.window_set_size(Vector2i(430, 844))
		40:
			main._apply_responsive_layout()
			main._refresh()
		44:
			_shot("14_mobile_portrait")
			# 6. Mobile Zoomed (430x844, 2.0x zoom + pan) — verify crisp clipped grid & 200% indicator!
			main.board_view.set_zoom(2.0)
			main.board_view.set_pan_offset(Vector2(65.0, -55.0))
			main._set_flag_mode(true, false)
		50:
			_shot("15_mobile_zoomed")
			# Restore desktop 1280x720 cleanly
			main._set_flag_mode(false, false)
			main.board_view.reset_view()
			root.size = Vector2i(1280, 720)
			DisplayServer.window_set_size(Vector2i(1280, 720))
		56:
			SaveManager.clear_save()
			print("UI smoke (Anime Intro + Continue Auto-Save + Item Vault Codex + Mobile Portrait & Zoomed) OK")
			return true
	return false


func _shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
