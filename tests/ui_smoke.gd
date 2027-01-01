extends SceneTree
## UI smoke test verifying:
## 1. Real-time 2D animated intro cutscene (Act II Wyrm fight & Act III Shadow Ambush)
## 2. Narrow-window HUD stress test at 1059x662 (8 relics + 2 actives + long hover message)
## 3. Compact & Expanded Illustrated Field Journal [J]
## 4. Expanded Monster Almanac / Bestiary [B]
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
			# Launch the new real-time 2D animated intro cutscene directly at Act II (Wyrm Stand!)
			main.overlay.visible = false
			main.intro.play(main.audio)
			main.intro._start_act(1)
			main.intro._act_t = 2.55
			main.intro._shown_chars = 999.0
			main.intro._body_lbl.text = main.intro._full_text
			main.intro._stage.queue_redraw()
		10:
			_shot("01_anim_cutscene_boss")
			# Advance to Act III (Unknown Third Party — Violet Lightning + Hollow Sovereign!)
			main.intro._start_act(2)
			main.intro._act_t = 3.2
			main.intro._shown_chars = 999.0
			main.intro._body_lbl.text = main.intro._full_text
			main.intro._stage.queue_redraw()
		16:
			_shot("02_anim_cutscene_shadow")
			main.intro.stop_and_finish()
			# Start a live Floor 6 run and stress-test HUD at 1059x662 (exact user bug resolution!)
			DisplayServer.window_set_size(Vector2i(1059, 662))
			run.start_run(42)
			run.choose_reward(0)
			run.relics = [
				"sharp_sword", "bomb_suit", "golden_chalice", "goblin_snare",
				"frostbite_charm", "antidote_vial", "warhammer", "aegis_buckler",
				"scanner", "lantern_echoes",
			]
			run.charges["aegis_buckler"] = 1
			run.charges["scanner"] = 1
			run.floor_index = 5
			run.start_floor()
			var b := run.board
			main._on_cell_pressed(Vector2i(b.width / 2, b.height / 2), MOUSE_BUTTON_LEFT)
			var bone_p := Vector2i(-1, -1)
			for p in b.living_enemies():
				run._wake_enemy(p)
				var c := b.get_cell(p)
				if c.is_slime() and c.slime_type == "bone":
					bone_p = p
			main._react_bg(Color("f5c542"), 0.85, 0.90, 0.55)
			main._refresh()
			if bone_p.x >= 0:
				main._on_cell_hovered(bone_p)
		26:
			_shot("03_hud_stress_1059x662")
			# Return to 1280x800 and capture Illustrated Journal (compact + expanded) and Monster Almanac!
			DisplayServer.window_set_size(Vector2i(1280, 800))
			run.discovered_traces = [
				"company_veyra_ribbon", "search_torin_chalk",
				"shadow_shard_1", "ancient_alchemy_slimes",
			]
			for tid in run.discovered_traces:
				if not main._saved_traces.has(tid):
					main._saved_traces.append(tid)
			main._bestiary_stats["slime_cinder"] = {"seen": 4, "slain": 3, "cornered": 2, "stolen": 0}
			main._bestiary_stats["slime_frost"] = {"seen": 3, "slain": 2, "cornered": 1, "stolen": 0}
			main._bestiary_stats["slime_bone"] = {"seen": 2, "slain": 1, "cornered": 1, "stolen": 0}
			main._bestiary_stats["goblin_tamer"] = {"seen": 3, "slain": 2, "cornered": 1, "stolen": 18}
			main._bestiary_stats["goblin_exile"] = {"seen": 2, "slain": 2, "cornered": 1, "stolen": 6}
			main._journal_scope = "run"
			main._expanded_trace_id = ""
			main._open_codex("journal")
		34:
			_shot("04_journal_compact")
			main._expanded_trace_id = "company_veyra_ribbon"
			main._rebuild_codex()
		40:
			_shot("05_journal_expanded")
			main._codex_tab = "bestiary"
			main._expanded_bestiary_id = "slime_cinder"
			main._rebuild_codex()
		46:
			_shot("06_bestiary_expanded")
			print("UI smoke (animated intro + 1059x662 HUD stress + Journal + Bestiary) OK")
			return true
	return false


func _shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
