extends SceneTree
## UI smoke test capturing the newly approved mechanics:
## 1. Floor 7 with Flag Quiver (A1), Burrow Slink (B2, pulsing ESC! & pilfered relic),
##    Gilded Herald (B3), and live hover Flat+% heist readout!
## 2. Peddler's Black Market Shop (Floors 5-8) showing C2 Merchant's Anvil (+1 Forge),
##    C3 Black Market Legendary Pedestal, and Masterwork +1 relic chips!
## 3. Expanded Bestiary page for Burrow Slink!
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
			# 1. Floor 7: Burrow Slink (ESC! + pilfered relic) + Gilded Herald + Flag Quiver HUD!
			run.start_run(77)
			run.choose_reward(0)
			run.relics = ["sharp_sword", "bomb_suit", "flagsmith_belt", "aegis_buckler", "warhammer"]
			run.upgraded_relics["sharp_sword"] = true
			run.gold = 95
			run.floor_index = 6
			run.start_floor()
			var b := run.board
			main._on_cell_pressed(Vector2i(b.width / 2, b.height / 2), MOUSE_BUTTON_LEFT)
			var burrow_p := Vector2i(-1, -1)
			for p in b.living_enemies():
				run._wake_enemy(p)
				var c := b.get_cell(p)
				if c.is_goblin() and c.goblin_role == "burrower":
					burrow_p = p
					run._goblin_raid(p)
					run._goblin_raid(p) # Raid 2 -> pilfers a relic + pulsing ESC! warning!
				elif c.is_goblin() and c.goblin_role == "briber":
					run._goblin_raid(p)
			# Place 4 flags so Flag Quiver visibly updates!
			var placed := 0
			for p in b.all_positions():
				var c := b.get_cell(p)
				if not c.revealed and not c.is_living_enemy() and c.kind != Cell.Kind.LOCKED:
					run.secondary_action(p)
					placed += 1
					if placed >= 4:
						break
			main._refresh()
			if burrow_p.x >= 0:
				main._on_cell_hovered(burrow_p)
		16:
			_shot("07_special_goblins_quiver")
			# 2. Black Market Shop (entering Floor 5) with Merchant's Anvil +1 & Legendary Pedestal!
			run.floor_index = 3
			run.gold = 185
			run.relics = ["sharp_sword", "bomb_suit", "golden_chalice", "goblin_snare", "flagsmith_belt"]
			run.upgraded_relics["sharp_sword"] = true
			run._open_shop()
			main._refresh()
		24:
			_shot("08_black_market_anvil_shop")
			# 3. Bestiary Almanac — Burrow Slink expanded page!
			main._bestiary_stats["goblin_burrower"] = {"seen": 3, "slain": 2, "cornered": 1, "stolen": 49}
			main._bestiary_stats["goblin_briber"] = {"seen": 2, "slain": 1, "cornered": 1, "stolen": 22}
			main._codex_tab = "bestiary"
			main._expanded_bestiary_id = "goblin_burrower"
			main._open_codex("bestiary")
		32:
			_shot("09_bestiary_burrow_slink")
			print("UI smoke (Flag Quiver + Special Goblins + Black Market Anvil + Bestiary) OK")
			return true
	return false


func _shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
