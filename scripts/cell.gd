class_name Cell
extends RefCounted
## A single tile on the board.

enum Kind { EMPTY, MINE, TRAP, TREASURE, ENEMY, GOBLIN, LOCKED }

var kind: Kind = Kind.EMPTY
var revealed := false
var flagged := false
## Number of dangers (mines, traps, living enemies) in the 8 neighbours.
var adjacent := 0
## A mine/trap that the player stepped on.
var exploded := false
## A mine/trap that was neutralised safely (Defuser Kit, Metal Detector).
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


func is_danger() -> bool:
	return kind == Kind.MINE or kind == Kind.TRAP


func is_slime() -> bool:
	return kind == Kind.ENEMY and enemy_hp > 0


func is_goblin() -> bool:
	return kind == Kind.GOBLIN and enemy_hp > 0


func is_living_enemy() -> bool:
	return (kind == Kind.ENEMY or kind == Kind.GOBLIN) and enemy_hp > 0


func counts_as_danger() -> bool:
	return is_danger() or is_living_enemy()


func is_clearable() -> bool:
	return kind == Kind.EMPTY or kind == Kind.TREASURE


func to_dict() -> Dictionary:
	return {
		"k": int(kind), "r": revealed, "f": flagged, "a": adjacent,
		"ex": exploded, "df": defused, "fr": frosted,
		"tid": trace_id, "tr": trace_read,
		"st": slime_type, "hp": enemy_hp, "mhp": enemy_max_hp, "dmg": enemy_damage,
		"arm": armor_intact, "sp": [spore_target.x, spore_target.y],
		"aw": enemy_awake, "tm": enemy_timer, "pr": enemy_period,
		"gr": goblin_role, "pk": pack_id, "bp": [bond_pos.x, bond_pos.y],
		"sg": stolen_gold, "rd": goblin_raids,
		"sr": stolen_relic, "sru": stolen_relic_upgraded,
	}


static func from_dict(d: Dictionary) -> Cell:
	var c := Cell.new()
	c.kind = int(d.get("k", 0)) as Kind
	c.revealed = bool(d.get("r", false))
	c.flagged = bool(d.get("f", false))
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
	return c
