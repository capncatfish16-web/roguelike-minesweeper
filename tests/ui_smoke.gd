extends SceneTree
## UI smoke test verifying:
## 1. Dark-Fantasy Anime Animated Intro Cutscene (Shot 3 Blazing Slash Impact + Shot 5 Hollow Sovereign Close-Up)
## 2. Title Screen with crash-proof Auto-Save "▶ Continue Run" button
## 3. Item Vault Codex [I] expanded Relic Lore + Masterwork +1 preview page
## 4. Mobile Portrait (430x844) & Zoomed (2.0x) views
## 5. v2.0 "What's New" Changelog modal on Title screen
## 6. Boss 1 (Floor 4 Vaelkor), Boss 2 (Floor 8 Kragmora + Shardling + Cleared-Tile Flag), Boss 3 (Floor 12 Sovereign Phase 3)
## 7. UI-1 14px Icon Shop + UI-2 Right-Click Expanded Inspector modal
## 8. Brand-new Cel-Shaded Anime Victory Outro Cutscene
## Run: godot --path . -s res://tests/ui_smoke.gd -- <out_dir>

var main: Control
var frame := 0
var out_dir := ""
var _meta_backup := {"existed": false, "content": ""}


func _initialize() -> void:
	if FileAccess.file_exists(SaveManager.META_PATH):
		_meta_backup = {"existed": true, "content": FileAccess.get_file_as_string(SaveManager.META_PATH)}
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
		DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	frame += 1
	var run: RunController = main.run
	match frame:
		4:
			# 1. Anime Intro Cutscene — Shot 3: Blazing Greatsword Sakuga Slash Impact!
			main._hide_changelog()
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
			main._hide_changelog()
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
			# Restore desktop 1280x800 cleanly
			main._set_flag_mode(false, false)
			main.board_view.reset_view()
			root.size = Vector2i(1280, 800)
			DisplayServer.window_set_size(Vector2i(1280, 800))
			main._apply_eco_mode(false, false)
		56:
			main._apply_responsive_layout()
			# 7. v2.0 "What's New" Changelog popup on Title screen!
			main._show_title()
			main._show_changelog()
			main._refresh()
		62:
			_shot("16_changelog_modal")
			main._hide_changelog()
			# 8. Boss 1 (Floor 4): Vaelkor 2x2 + violet chains + 3-lane breath telegraph + Boss HUD + UI-3 40x40 Relic Dock!
			run.start_run(701)
			run.choose_reward(0)
			run.hp = 5
			run.max_hp = 5
			run.gold = 85
			run.relics = ["aegis_buckler", "sharp_sword", "flagsmith_belt", "warhammer", "scanner", "eclipse_crown"]
			run.upgraded_relics["aegis_buckler"] = true
			run.floor_index = 3
			run.start_floor()
			run.primary_action(Vector2i(0, 0))
			# Reveal a cluster of clearable tiles so numbers & chains pop visually
			var opened := 0
			for p in run.board.all_positions():
				var c := run.board.get_cell(p)
				if c.is_clearable() and not c.revealed and opened < 18:
					c.revealed = true
					opened += 1
			_clear_banners()
			main._refresh()
			main.board_view.queue_redraw()
		68:
			_shot("17_boss1_vaelkor")
			# 9. Boss 2 (Floor 8): Kragmora + 5x5 Harmonic Zone + Shardling + cleared-tile cyan flag!
			run.hp = 6
			run.max_hp = 6
			run.gold = 120
			run.floor_index = 7
			run.start_floor()
			run.primary_action(Vector2i(0, 0))
			# Flag 3 mines inside harmonic_zone to trigger Harmonic Shatter and spawn 2 Shardlings!
			var hz_mines: Array[Vector2i] = []
			for y in range(run.board.harmonic_zone.position.y, run.board.harmonic_zone.end.y):
				for x in range(run.board.harmonic_zone.position.x, run.board.harmonic_zone.end.x):
					var p := Vector2i(x, y)
					var c := run.board.get_cell(p)
					if c.is_danger() and not c.revealed:
						hz_mines.append(p)
			for i in mini(3, hz_mines.size()):
				run.secondary_action(hz_mines[i])
			# Flag 1 new mine inside reformed 5x5 zone + place cleared-tile cyan flags next to a Shardling!
			var placed_hz_flag := false
			for y in range(run.board.harmonic_zone.position.y, run.board.harmonic_zone.end.y):
				if placed_hz_flag:
					break
				for x in range(run.board.harmonic_zone.position.x, run.board.harmonic_zone.end.x):
					var p := Vector2i(x, y)
					var c := run.board.get_cell(p)
					if c.is_danger() and not c.revealed and not c.flagged:
						run.secondary_action(p)
						placed_hz_flag = true
						break
			var placed_cyan := 0
			for ep in run.board.living_enemies():
				if run.board.get_cell(ep).enemy_kind == "shardling":
					for q in run.board.ortho_neighbors(ep):
						var nc := run.board.get_cell(q)
						if nc.is_clearable():
							nc.revealed = true
							if not nc.cleared_flagged and placed_cyan < 2:
								run.secondary_action(q)
								placed_cyan += 1
					break
			_clear_banners()
			main._refresh()
			main.board_view.queue_redraw()
		74:
			_shot("18_boss2_kragmora")
			# 10. Boss 3 (Floor 12): Hollow Sovereign Phase 3 + Mirror Rings + M.E.G.A.s + Corrupted Echoes + Soul-Vaults!
			run.hp = 6
			run.max_hp = 6
			run.gold = 185
			run.relics = ["aegis_buckler", "sharp_sword", "wyrmfang_blade", "flagsmith_belt", "eclipse_crown"]
			run.floor_index = 11
			run.start_floor()
			run.primary_action(Vector2i(0, 0))
			run._enter_sovereign_phase_3()
			# Reveal clearable tiles inside both Mirror Rings so Mirage (+1) & Parity (ODD/EVEN) shine clearly!
			for m: Dictionary in run.board.boss_mirrors:
				var rect: Rect2i = m["rect"]
				for y in range(rect.position.y, rect.end.y):
					for x in range(rect.position.x, rect.end.x):
						var p := Vector2i(x, y)
						if run.board.in_bounds(p):
							var c := run.board.get_cell(p)
							if c.is_clearable() and not c.revealed:
								c.revealed = true
			_clear_banners()
			main._refresh()
			main.board_view.queue_redraw()
		80:
			_shot("19_boss3_sovereign_p3")
			# 11. UI-1 14px Icon Shop + UI-2 Right-Click Expanded Inspector modal!
			run.floor_index = 3
			run.gold = 240
			run.relics = ["aegis_buckler", "sharp_sword", "flagsmith_belt"]
			run._open_shop()
			main._show_shop()
			main._open_inspector("aegis_buckler", false, false, false)
			main._refresh()
		86:
			_shot("20_ui_shop_inspector")
			main._close_inspector()
			# 12. Brand-new cel-shaded Anime Outro Cutscene!
			main.overlay.visible = false
			main.outro.play(main.audio)
			main.outro.jump_to_shot(0, 0.55)
		92:
			_shot("21_outro_cutscene")
			main.outro.stop_and_finish()
			# 13. v2.0.1 Desktop Starting Relic horizontal 3-card row (1280x720)!
			root.size = Vector2i(1280, 720)
			main._apply_responsive_layout()
			run.start_run()
			main._refresh()
		98:
			_shot("22_desktop_pick_fixed")
			# 14. v2.0.1 Desktop Floor 1 Spoils on tighter 1280x680 browser height!
			root.size = Vector2i(1280, 680)
			main._apply_responsive_layout()
			run.relics = ["scanner"]
			run.floor_index = 0
			run.gold = 50
			run.last_cashout = {"floor_bonus": 10, "interest": 6, "flawless": false, "flawless_bonus": 0, "total": 16}
			run.reward_options.assign(["warhammer", "aegis_buckler", "bandage"])
			run._set_state(RunController.State.REWARD)
			main._refresh()
		104:
			_shot("23_desktop_spoils_fixed")
			# 15. v2.0.1 Mobile 360x780 Intro Cutscene (exact 16:9 uncropped + zero clipped text/Skip)!
			root.size = Vector2i(360, 780)
			DisplayServer.window_set_size(Vector2i(360, 780))
			main._apply_responsive_layout()
			main.overlay.visible = false
			main.intro.play(main.audio)
			main.intro.jump_to_shot(1, 0.55)
		110:
			_shot("24_mobile_intro_360x780")
			main.intro.stop_and_finish()
			# 16. v2.0.1 Mobile 360x780 Floor 4 Vaelkor Boss (compact 2-row HUD + compact Boss bar + spacious board)!
			run.relics = ["heart_locket", "scanner", "healing_herb", "merchant_ledger", "lantern_echoes", "bomb_suit", "aegis_buckler"]
			run.upgraded_relics["scanner"] = true
			run.gold = 26
			run.keys = 3
			run.floor_index = 3
			run.start_floor()
			run.primary_action(Vector2i(1, 1))
			_clear_banners()
			main._apply_responsive_layout()
			main._refresh()
			main.board_view.queue_redraw()
		116:
			_shot("25_mobile_boss_vaelkor_360x780")
			# 17. v2.0.2 Mobile 360x780 Floor 12 Sovereign Phase 2: 4 Active Relics + Shroud/Mirage/Parity + Active Recall!
			root.size = Vector2i(360, 780)
			DisplayServer.window_set_size(Vector2i(360, 780))
			run.hp = 12
			run.max_hp = 12
			run.gold = 11
			run.keys = 36
			run.relics = ["aegis_buckler", "scanner", "sovereign_hourglass", "defuser", "heart_locket", "flagsmith_belt"]
			run.floor_index = 11
			run.start_floor()
			run.primary_action(Vector2i(0, 0))
			run._enter_sovereign_phase_2()
			run.charges["aegis_buckler"] = 2
			run.charges["scanner"] = 2
			run.charges["sovereign_hourglass"] = 5
			run.charges["defuser"] = 3
			# Guarantee Shroud Mist, Umbral Mirage (+1), and Fractured Parity (ODD/EVN) are all visible simultaneously!
			run.board.boss_shrouds = [{"rect": Rect2i(1, 1, 3, 3), "turns": 6}]
			run.board.boss_mirrors = [
				{"rect": Rect2i(1, 6, 4, 4), "kind": "mirage", "turns": 99, "shattered": false},
				{"rect": Rect2i(10, 6, 4, 4), "kind": "parity", "turns": 99, "shattered": false},
			]
			run.board.sync_boss_zones()
			# Reveal clearable tiles across Shroud, Mirage, Parity, and the row right above Parity/Mirage!
			for rect: Rect2i in [Rect2i(1, 1, 3, 3), Rect2i(1, 5, 4, 5), Rect2i(10, 5, 4, 5)]:
				for y in range(rect.position.y, rect.end.y):
					for x in range(rect.position.x, rect.end.x):
						var p := Vector2i(x, y)
						if run.board.in_bounds(p):
							var c := run.board.get_cell(p)
							if c.is_clearable() and not c.revealed:
								c.revealed = true
			# Place 3 flags so the new Recall button shines active in the bottom toolbar!
			var placed := 0
			for p in run.board.all_positions():
				var c := run.board.get_cell(p)
				if not c.revealed and not c.flagged and c.is_danger():
					run.secondary_action(p)
					placed += 1
					if placed >= 3:
						break
			_clear_banners()
			main._apply_responsive_layout()
			main._refresh()
			main.board_view.queue_redraw()
		122:
			_shot("26_mobile_sovereign_spells_360x780")
			# Exercise Recall button to confirm 0 runtime errors and flags return to 0!
			main._on_recall_flags()
			assert(run.board.flags_placed() == 0, "Recall button should retrieve all placed flags")
			root.size = Vector2i(1280, 720)
			DisplayServer.window_set_size(Vector2i(1280, 720))
			SaveManager.clear_save()
			_restore_meta()
			print("UI smoke (v2.0.2 Sovereign Spells + Mobile Row2 + Recall + All Screens) OK")
			return true
	return false


func _clear_banners() -> void:
	if main.trace_toast != null:
		main.trace_toast.visible = false
	if main.boss_banner != null:
		main.boss_banner.visible = false
	if main.board_view != null:
		main.board_view.clear_effects()
	main._toast_timer = 0.0
	main._boss_banner_timer = 0.0


func _restore_meta() -> void:
	if bool(_meta_backup.get("existed", false)):
		var f := FileAccess.open(SaveManager.META_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(String(_meta_backup.get("content", "")))
			f.close()
	else:
		SaveManager.clear_save(SaveManager.META_PATH)


func _shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))

