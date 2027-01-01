extends SceneTree
## UI smoke test: captures screenshots of the animated Intro Cutscene (ambush
## scene!), Title, Floor 2 Exiled Goblin + Lore Trace Toast, Floor 4 Symbiotic
## Tamer + Slime Tether, Peddler's Shop, and Dungeon Journal Codex.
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
		6:
			_shot("01_title")
			# Launch the animated intro cutscene and jump to Scene 3 (Shadowy Ambush!)
			main._begin_with_intro(true)
		14:
			main.intro._show_scene(2)
			main.intro._handle_continue()
		24:
			_shot("02_cutscene_shadow")
			main.intro.stop_and_finish()
		30:
			run.choose_reward(0)
			# Jump to Floor 2 to showcase Exiled Goblin + Lore Trace Toast!
			run.floor_index = 1
			run.start_floor()
			var b := run.board
			main._on_cell_pressed(Vector2i(b.width / 2, b.height / 2), MOUSE_BUTTON_LEFT)
			# Uncover one trace tile explicitly so the parchment toast appears!
			for p in b.all_positions():
				var c := b.get_cell(p)
				if c.trace_id != "" and not c.revealed:
					main._on_cell_pressed(p, MOUSE_BUTTON_LEFT)
					break
		42:
			_shot("03_floor2_exile_trace")
		46:
			# Jump to Floor 4 (Fungal Warren) to showcase Symbiotic Goblin Tamer + Bonded Slime tether!
			run.floor_index = 3
			run.start_floor()
			var b := run.board
			main._on_cell_pressed(Vector2i(b.width / 2, b.height / 2), MOUSE_BUTTON_LEFT)
			# Wake the tamer & reveal a few tiles
			for p in b.all_positions():
				var c := b.get_cell(p)
				if c.is_goblin():
					run._wake_enemy(p)
					c.stolen_gold = 8
					break
			main._refresh()
		56:
			_shot("04_floor4_symbiosis")
		60:
			# Open the Dungeon Journal Codex!
			main._toggle_journal()
		66:
			_shot("05_journal")
			main._toggle_journal()
			print("UI smoke OK, floors=%d, traces=%d" % [run.floor_count(), run.discovered_traces.size()])
			return true
	return false


func _shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
