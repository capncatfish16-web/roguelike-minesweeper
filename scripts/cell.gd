class_name Cell
extends RefCounted
## A single tile on the board.

enum Kind { EMPTY, MINE, TRAP, TREASURE, ENEMY, LOCKED }

var kind: Kind = Kind.EMPTY
var revealed := false
var flagged := false
## Number of dangers (mines, traps, living enemies) in the 8 neighbours.
var adjacent := 0
## A mine/trap that the player stepped on.
var exploded := false
## A mine/trap that was neutralised safely (Defuser Kit, Metal Detector).
var defused := false

var enemy_hp := 0
var enemy_max_hp := 0
## Slimes sleep until a neighbouring tile is revealed (or a trap alarms them).
var enemy_awake := false
## Turns until this enemy attacks (only counts down while awake).
var enemy_timer := 0
var enemy_period := 0


## Hidden dangers that are placed after the first click.
func is_danger() -> bool:
	return kind == Kind.MINE or kind == Kind.TRAP


func is_living_enemy() -> bool:
	return kind == Kind.ENEMY and enemy_hp > 0


## Whether this tile contributes to neighbouring numbers.
func counts_as_danger() -> bool:
	return is_danger() or is_living_enemy()


## Safe tiles the player must reveal to clear the floor.
func is_clearable() -> bool:
	return kind == Kind.EMPTY or kind == Kind.TREASURE
