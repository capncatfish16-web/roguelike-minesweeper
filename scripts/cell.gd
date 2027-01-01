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
