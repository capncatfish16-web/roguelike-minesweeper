class_name Cell
extends RefCounted
## A single tile on the board.

enum Kind { EMPTY, MINE, TRAP, TREASURE, ENEMY, GOBLIN, LOCKED, BOSS, BOSS_ANCHOR, SOUL_VAULT }

var kind: Kind = Kind.EMPTY
var revealed := false
var flagged := false
## Tactical marker flag placed on an already-revealed safe tile (counts against Quiver,
## locks Kragmora Shardlings, never interferes with mine-flagging or chording).
var cleared_flagged := false
## Number of dangers (mines, traps, living enemies) in the 8 neighbours.
var adjacent := 0
## A mine/trap that the player stepped on.
var exploded := false
## A mine/trap that was neutralised safely (Defuser Kit, Metal Detector, Harmonic Shatter).
var defused := false
## Refrozen by a Frost Slime's Permafrost Seal (hides number until re-opened).
var frosted := false

## Optional worldbuilding trace hidden on a safe tile (e.g. fallen note, shard).
var trace_id := ""
var trace_read := false

# Enemy / Goblin / Slime variant fields
var slime_type := "emerald"
var enemy_hp := 0
var enemy_max_hp := 0
var enemy_damage := 1
## Bone Slime visor shell: blocks corner-kill & absorbs 1st melee hit until cracked.
var armor_intact := false
## Venom Slime spore cloud: hides the number on this adjacent tile while awake.
var spore_target := Vector2i(-1, -1)
## Enemies sleep until a neighbouring tile is revealed (or a trap/pack alerts them).
var enemy_awake := false
## Turns until this enemy acts (only counts down while awake).
var enemy_timer := 0
var enemy_period := 0
## Goblin role: "exile", "raider", "tamer", "burrower" (B2), or "briber" (B3).
var goblin_role := ""
## Shared pack ID for goblin groups (-1 if solo/exile/special).
var pack_id := -1
## Symbiotic partner tile position (Goblin Tamer <-> Bonded Slime), or (-1, -1).
var bond_pos := Vector2i(-1, -1)
## Gold stolen by this goblin (recovered in full if slain or cornered).
var stolen_gold := 0
## Number of completed raids by this goblin (escalates Flat + % steal & triggers pilfer/burrow).
var goblin_raids := 0
## Optional pilfered relic ID carried in this goblin's sack (restored on slay/corner!).
var stolen_relic := ""
var stolen_relic_upgraded := false

# Boss / Boss Minion / Soul-Vault / Boss Zone fields
## Boss identifier occupying this tile ("", "vaelkor", "kragmora", "sovereign").
var boss_part := ""
## True on the origin/anchor tile of a boss (e.g. top-left of Vaelkor 2x2).
var boss_is_origin := false
## Special boss-floor entity kind: "", "boss_anchor", "shardling", "eclipse_marshal",
## "mega", "echo_bren", "echo_mira", "echo_veyra".
var enemy_kind := ""
## True if immune to Minesweeper corner-kills (e.g. Kragmora Shardlings).
var melee_only := false
## True when a Shardling is orthogonally surrounded by flags (permanently shut down!).
var enemy_locked := false
## M.E.G.A. Adaptive Override armor plating (reduces incoming damage).
var mega_armor := 0
## M.E.G.A. Overdrive state when its twin falls.
var mega_overdrive := false
## True if spawned as part of an Eclipse Marshal wave (instantly dies with Marshal).
var wave_spawned := false
## Violet Soul-Vault payload (Hollow Sovereign Tithe / Phase 3 sealed relic or flag cache).
var vault_relic_id := ""
var vault_relic_upgraded := false
var vault_flags := 0
## Synced from Board's active Eclipse Shrouds & Mirror Rings for clean rendering/logic.
var shrouded := false
## "", "mirage" (+1 displayed number), or "parity" (ODD / EVEN display).
var mirror_kind := ""


func is_danger() -> bool:
	return kind == Kind.MINE or kind == Kind.TRAP


func is_boss() -> bool:
	return kind == Kind.BOSS and boss_part != ""


func is_boss_anchor() -> bool:
	return kind == Kind.BOSS_ANCHOR and enemy_hp > 0


func is_soul_vault() -> bool:
	return kind == Kind.SOUL_VAULT


func is_special_enemy() -> bool:
	return kind == Kind.ENEMY and enemy_kind != "" and enemy_hp > 0


func is_slime() -> bool:
	return kind == Kind.ENEMY and enemy_kind == "" and enemy_hp > 0


func is_goblin() -> bool:
	return kind == Kind.GOBLIN and enemy_kind == "" and enemy_hp > 0


func is_living_enemy() -> bool:
	return (kind == Kind.ENEMY or kind == Kind.GOBLIN) and enemy_hp > 0


func counts_as_danger() -> bool:
	return is_danger() or is_living_enemy()


func is_clearable() -> bool:
	return kind == Kind.EMPTY or kind == Kind.TREASURE


func has_any_flag() -> bool:
	return flagged or cleared_flagged


func to_dict() -> Dictionary:
	return {
		"k": int(kind), "r": revealed, "f": flagged, "cf": cleared_flagged, "a": adjacent,
		"ex": exploded, "df": defused, "fr": frosted,
		"tid": trace_id, "tr": trace_read,
		"st": slime_type, "hp": enemy_hp, "mhp": enemy_max_hp, "dmg": enemy_damage,
		"arm": armor_intact, "sp": [spore_target.x, spore_target.y],
		"aw": enemy_awake, "tm": enemy_timer, "pr": enemy_period,
		"gr": goblin_role, "pk": pack_id, "bp": [bond_pos.x, bond_pos.y],
		"sg": stolen_gold, "rd": goblin_raids,
		"sr": stolen_relic, "sru": stolen_relic_upgraded,
		"bpt": boss_part, "bor": boss_is_origin, "ek": enemy_kind,
		"mo": melee_only, "el": enemy_locked, "ma": mega_armor, "mod": mega_overdrive,
		"ws": wave_spawned, "vr": vault_relic_id, "vru": vault_relic_upgraded,
		"vf": vault_flags, "sh": shrouded, "mk": mirror_kind,
	}


static func from_dict(d: Dictionary) -> Cell:
	var c := Cell.new()
	c.kind = int(d.get("k", 0)) as Kind
	c.revealed = bool(d.get("r", false))
	c.flagged = bool(d.get("f", false))
	c.cleared_flagged = bool(d.get("cf", false))
	c.adjacent = int(d.get("a", 0))
	c.exploded = bool(d.get("ex", false))
	c.defused = bool(d.get("df", false))
	c.frosted = bool(d.get("fr", false))
	c.trace_id = String(d.get("tid", ""))
	c.trace_read = bool(d.get("tr", false))
	c.slime_type = String(d.get("st", "emerald"))
	c.enemy_hp = int(d.get("hp", 0))
	c.enemy_max_hp = int(d.get("mhp", 0))
	c.enemy_damage = int(d.get("dmg", 1))
	c.armor_intact = bool(d.get("arm", false))
	var sp: Array = d.get("sp", [-1, -1])
	c.spore_target = Vector2i(int(sp[0]), int(sp[1]))
	c.enemy_awake = bool(d.get("aw", false))
	c.enemy_timer = int(d.get("tm", 0))
	c.enemy_period = int(d.get("pr", 0))
	c.goblin_role = String(d.get("gr", ""))
	c.pack_id = int(d.get("pk", -1))
	var bp: Array = d.get("bp", [-1, -1])
	c.bond_pos = Vector2i(int(bp[0]), int(bp[1]))
	c.stolen_gold = int(d.get("sg", 0))
	c.goblin_raids = int(d.get("rd", 0))
	c.stolen_relic = String(d.get("sr", ""))
	c.stolen_relic_upgraded = bool(d.get("sru", false))
	c.boss_part = String(d.get("bpt", ""))
	c.boss_is_origin = bool(d.get("bor", false))
	c.enemy_kind = String(d.get("ek", ""))
	c.melee_only = bool(d.get("mo", false))
	c.enemy_locked = bool(d.get("el", false))
	c.mega_armor = int(d.get("ma", 0))
	c.mega_overdrive = bool(d.get("mod", false))
	c.wave_spawned = bool(d.get("ws", false))
	c.vault_relic_id = String(d.get("vr", ""))
	c.vault_relic_upgraded = bool(d.get("vru", false))
	c.vault_flags = int(d.get("vf", 0))
	c.shrouded = bool(d.get("sh", false))
	c.mirror_kind = String(d.get("mk", ""))
	return c
