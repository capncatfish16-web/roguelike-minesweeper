extends SceneTree
## UI smoke test: boots the main scene, plays through title, starting relic,
## floor 1, spoils cashout, Merchant Shop, floor 2, and game over.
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
			run.start_run(42)
		12:
			_shot("02_pick")
			run.choose_reward(0)
		18:
			var b := run.board
			main._on_cell_pressed(Vector2i(b.width / 2, b.height / 2), MOUSE_BUTTON_LEFT)
		22:
			# Flag a few hidden dangers and open a few safe tiles + hit 1 mine for VFX!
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
		30:
			_shot("03_floor")
		36:
			# Finish floor 1 to see the Spoils + Cash-Out screen.
			var guard := 0
			while run.state == RunController.State.PLAYING and guard < 500:
				guard += 1
				var b := run.board
				for p in b.all_positions():
					var c := b.get_cell(p)
					if not c.revealed and c.is_clearable() and not c.flagged:
						main._on_cell_pressed(p, MOUSE_BUTTON_LEFT)
						break
		44:
			_shot("04_reward")
			run.choose_reward(0)
		52:
			# Now in the Merchant Shop! Give enough gold to show affordable & buyable state.
			_shot("05_shop")
			run.buy_shop_supply(0)
			run.leave_shop()
		58:
			main._on_cell_pressed(Vector2i(run.board.width / 2, run.board.height / 2), MOUSE_BUTTON_LEFT)
		64:
			_shot("06_floor2")
			run.bomb_suit_ready = false
			for p in run.board.all_positions():
				var c := run.board.get_cell(p)
				if run.state != RunController.State.PLAYING:
					break
				if c.kind == Cell.Kind.MINE and not c.revealed:
					c.flagged = false
					main._on_cell_pressed(p, MOUSE_BUTTON_LEFT)
		220:
			_shot("07_gameover")
			print("UI smoke OK, state=%d" % run.state)
			return true
	return false


func _shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
