extends SceneTree
## UI smoke test capturing the new Slime variants in live gameplay:
## Floor 5 (Cinder + Gilded Mimic + Pack Goblins) and Floor 6 (Armored Bone
## Slime + Frost Slime with Permafrost tiles + Symbiotic Venom Slime with '?'
## Spore Cloud + live Hover Enemy Inspector!).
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
			run.start_run(42)
			run.choose_reward(0)
			# Jump to Floor 5 (Cinder Forge): Cinder Slime + Gilded Mimic + Goblin Pack!
			run.floor_index = 4
			run.start_floor()
			var b := run.board
			main._on_cell_pressed(Vector2i(b.width / 2, b.height / 2), MOUSE_BUTTON_LEFT)
			for p in b.living_enemies():
				run._wake_enemy(p)
				var c := b.get_cell(p)
				if c.is_slime() and c.slime_type == "cinder":
					main._on_cell_hovered(p)
			main._refresh()
		16:
			_shot("06_floor5_cinder_gilded")
		20:
			# Jump to Floor 6 (Sunken Ossuary): Bone Slime + Frost Slime (Permafrost!) + Symbiotic Venom (Spore Cloud!)
			run.floor_index = 5
			run.start_floor()
			var b := run.board
			main._on_cell_pressed(Vector2i(b.width / 2, b.height / 2), MOUSE_BUTTON_LEFT)
			var bone_p := Vector2i(-1, -1)
			for p in b.living_enemies():
				var c := b.get_cell(p)
				for q in b.neighbors(p):
					var nc := b.get_cell(q)
					if nc.is_clearable():
						nc.revealed = true
				run._wake_enemy(p)
				if c.is_slime() and c.slime_type == "frost":
					var frozen := b.freeze_nearby_tiles(p, 2)
					main.board_view.trigger_vfx("frost_freeze", p, {"frozen": frozen})
				elif c.is_slime() and c.slime_type == "bone":
					bone_p = p
			main._refresh()
			if bone_p.x >= 0:
				main._on_cell_hovered(bone_p)
		30:
			_shot("07_floor6_bone_frost_venom")
			print("UI smoke (6 slimes) OK, floors=%d" % run.floor_count())
			return true
	return false


func _shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
