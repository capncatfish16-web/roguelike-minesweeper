extends SceneTree
## UI smoke test: boots the main scene, plays a few moves through the UI
## code paths and optionally saves screenshots (when not run headless).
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
		5:
			_shot("01_title")
			run.start_run(42)
		10:
			_shot("02_pick")
			run.choose_reward(0)
		14:
			var b := run.board
			main._on_cell_pressed(Vector2i(b.width / 2, b.height / 2), MOUSE_BUTTON_LEFT)
		16:
			# Flag a few hidden dangers and reveal some safe tiles via the UI.
			var b := run.board
			var flagged := 0
			var opened := 0
			for p in b.all_positions():
				var c := b.get_cell(p)
				if c.revealed or c.kind == Cell.Kind.ENEMY or c.kind == Cell.Kind.LOCKED:
					continue
				if c.is_danger() and flagged < 4:
					main._on_cell_pressed(p, MOUSE_BUTTON_RIGHT)
					flagged += 1
				elif c.is_clearable() and opened < 6:
					main._on_cell_pressed(p, MOUSE_BUTTON_LEFT)
					opened += 1
			for p in b.all_positions():
				if b.get_cell(p).kind == Cell.Kind.MINE and not b.get_cell(p).revealed and not b.get_cell(p).flagged:
					main._on_cell_pressed(p, MOUSE_BUTTON_LEFT)
					break
		24:
			_shot("03_floor")
		30:
			# Finish the floor to see the reward screen.
			var guard := 0
			while run.state == RunController.State.PLAYING and guard < 500:
				guard += 1
				var b := run.board
				for p in b.all_positions():
					var c := b.get_cell(p)
					if not c.revealed and c.is_clearable() and not c.flagged:
						main._on_cell_pressed(p, MOUSE_BUTTON_LEFT)
						break
		36:
			_shot("04_reward")
			run.choose_reward(0)
		40:
			main._on_cell_pressed(Vector2i(run.board.width / 2, run.board.height / 2), MOUSE_BUTTON_LEFT)
		44:
			_shot("05_floor2")
			run.bomb_suit_ready = false
			for p in run.board.all_positions():
				var c := run.board.get_cell(p)
				if run.state != RunController.State.PLAYING:
					break
				if c.kind == Cell.Kind.MINE and not c.revealed:
					c.flagged = false
					main._on_cell_pressed(p, MOUSE_BUTTON_LEFT)
		240:
			_shot("06_gameover")
			print("UI smoke OK, state=%d" % run.state)
			return true
	return false


func _shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
