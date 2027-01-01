class_name AudioManager
extends Node
## Manages 8 unique per-floor Zelda-inspired OGG themes, Shop waltz, Cutscene
## score, peaceful Journal/Bestiary solo harp theme, and pitch-escalating SFX.

const AUDIO_DIR := "res://assets/audio/"
const SFX_POOL_SIZE := 16

const DORIAN_PITCHES := [
	1.000, 1.122, 1.189, 1.335, 1.498, 1.682, 1.782, 2.000, 2.245, 2.378, 2.670,
]

var music_enabled := true
var sfx_enabled := true

var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _active_slot := 0
var _current_bgm := ""
var _paused_bgm := ""
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx := 0
var _streams: Dictionary = {}

var _reveal_streak := 0
var _reveal_cooldown := 0.0
var _relic_streak := 0
var _relic_cooldown := 0.0
var _cascade_queue: Array[Dictionary] = []


func _ready() -> void:
	_load_all()
	_bgm_a = AudioStreamPlayer.new()
	_bgm_b = AudioStreamPlayer.new()
	_bgm_a.volume_db = -80.0
	_bgm_b.volume_db = -80.0
	add_child(_bgm_a)
	add_child(_bgm_b)
	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)


func _process(delta: float) -> void:
	if _reveal_cooldown > 0.0:
		_reveal_cooldown -= delta
		if _reveal_cooldown <= 0.0:
			_reveal_streak = 0
	if _relic_cooldown > 0.0:
		_relic_cooldown -= delta
		if _relic_cooldown <= 0.0:
			_relic_streak = 0
	var i := _cascade_queue.size() - 1
	while i >= 0:
		var item := _cascade_queue[i]
		item["delay"] = float(item["delay"]) - delta
		if float(item["delay"]) <= 0.0:
			play_sfx(String(item["name"]), float(item["pitch"]), float(item["vol"]))
			_cascade_queue.remove_at(i)
		i -= 1


func _load_all() -> void:
	var bgms := [
		"bgm_floor_1", "bgm_floor_2", "bgm_floor_3", "bgm_floor_4",
		"bgm_floor_5", "bgm_floor_6", "bgm_floor_7", "bgm_floor_8",
		"bgm_shop", "bgm_journal", "bgm_cutscene",
	]
	for b: String in bgms:
		var ogg_p := AUDIO_DIR + b + ".ogg"
		if ResourceLoader.exists(ogg_p):
			var st: AudioStream = load(ogg_p)
			if st is AudioStreamOggVorbis:
				var ogg := st.duplicate() as AudioStreamOggVorbis
				ogg.loop = true
				_streams[b] = ogg
			else:
				_streams[b] = st

	var sfxs := [
		"sfx_tile_reveal", "sfx_cascade_pop", "sfx_flag_place", "sfx_flag_remove", "sfx_flag_empty",
		"sfx_coin", "sfx_treasure", "sfx_vault_open",
		"sfx_slime_wake", "sfx_slime_hit", "sfx_slime_die",
		"sfx_frost_freeze", "sfx_cinder_burst", "sfx_venom_spore", "sfx_bone_crack", "sfx_mimic_flee",
		"sfx_goblin_wake", "sfx_goblin_steal", "sfx_goblin_die",
		"sfx_goblin_burrow", "sfx_goblin_bribe", "sfx_relic_pilfer",
		"sfx_trace_found", "sfx_cutscene_ambush", "sfx_cutscene_heartbeat", "sfx_typewriter_tick",
		"sfx_mine_boom", "sfx_trap_alarm", "sfx_shield_block",
		"sfx_heal", "sfx_scan", "sfx_defuse",
		"sfx_shop_buy", "sfx_shop_sell", "sfx_reroll", "sfx_shop_nope",
		"sfx_anvil_forge", "sfx_legendary_buy",
		"sfx_relic_pop", "sfx_ui_hover", "sfx_ui_click",
		"sfx_floor_clear", "sfx_victory", "sfx_gameover",
	]
	for n: String in sfxs:
		var path := AUDIO_DIR + n + ".wav"
		if ResourceLoader.exists(path):
			_streams[n] = load(path)


func play_floor_bgm(floor_idx: int) -> void:
	play_bgm("floor_%d" % clampi(floor_idx + 1, 1, 8))


func play_bgm(which: String) -> void:
	var key := "bgm_" + which if not which.begins_with("bgm_") else which
	if key == "bgm_dungeon":
		key = "bgm_floor_1"
	if key == _current_bgm or not _streams.has(key):
		return
	_current_bgm = key
	if not music_enabled:
		return
	var incoming := _bgm_a if _active_slot == 1 else _bgm_b
	var outgoing := _bgm_b if _active_slot == 1 else _bgm_a
	_active_slot = 0 if incoming == _bgm_a else 1
	incoming.stream = _streams[key]
	incoming.volume_db = -42.0
	incoming.play()
	var target_vol := -8.5 if key == "bgm_journal" else -7.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(incoming, "volume_db", target_vol, 0.70)
	tw.tween_property(outgoing, "volume_db", -52.0, 0.65)
	tw.chain().tween_callback(func() -> void:
		if outgoing.volume_db <= -45.0:
			outgoing.stop()
	)


## Smoothly switches to the calm Journal/Bestiary harp music while reading.
func enter_codex_music() -> void:
	if _current_bgm != "bgm_journal":
		_paused_bgm = _current_bgm
	play_bgm("journal")


func exit_codex_music() -> void:
	if _paused_bgm != "":
		var restore := _paused_bgm
		_paused_bgm = ""
		play_bgm(restore)


func toggle_music() -> bool:
	music_enabled = not music_enabled
	if not music_enabled:
		_bgm_a.volume_db = -80.0
		_bgm_b.volume_db = -80.0
	else:
		var want := _current_bgm if _current_bgm != "" else "bgm_floor_1"
		_current_bgm = ""
		play_bgm(want)
	return music_enabled


func play_sfx(name: String, pitch: float = 1.0, vol_db: float = -2.0) -> void:
	if not sfx_enabled or not _streams.has(name):
		return
	var p := _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.stream = _streams[name]
	p.pitch_scale = clampf(pitch, 0.5, 2.8)
	p.volume_db = vol_db
	p.play()


func play_ui_hover() -> void:
	play_sfx("sfx_ui_hover", randf_range(0.96, 1.05), -8.0)


func play_ui_click() -> void:
	play_sfx("sfx_ui_click", randf_range(0.97, 1.04), -4.0)


func play_relic_pop() -> void:
	var idx := mini(_relic_streak, DORIAN_PITCHES.size() - 1)
	play_sfx("sfx_relic_pop", DORIAN_PITCHES[idx] * 0.92, -2.5)
	_relic_streak = mini(_relic_streak + 1, DORIAN_PITCHES.size() - 1)
	_relic_cooldown = 1.1


func handle_game_event(kind: String, meta: Dictionary) -> void:
	match kind:
		"reveal":
			var positions: Array = meta.get("positions", [])
			var pitch_idx := mini(_reveal_streak, DORIAN_PITCHES.size() - 1)
			var base_pitch: float = DORIAN_PITCHES[pitch_idx]
			play_sfx("sfx_tile_reveal", base_pitch * randf_range(0.98, 1.02), -2.5)
			_reveal_streak = mini(_reveal_streak + 1, DORIAN_PITCHES.size() - 1)
			_reveal_cooldown = 1.25
			if positions.size() >= 3:
				var notes := mini(9, positions.size() - 1)
				for i in notes:
					var p_i := mini(i, DORIAN_PITCHES.size() - 1)
					_cascade_queue.append({
						"name": "sfx_cascade_pop",
						"pitch": DORIAN_PITCHES[p_i],
						"vol": -5.5 - float(i) * 0.25,
						"delay": 0.032 * float(i + 1),
					})
		"flag_place":
			play_sfx("sfx_flag_place", randf_range(0.97, 1.04), -2.5)
		"flag_remove":
			play_sfx("sfx_flag_remove", randf_range(0.95, 1.03), -3.5)
		"flag_empty":
			play_sfx("sfx_flag_empty", randf_range(0.95, 1.05), -1.5)
		"mine":
			_reveal_streak = 0
			play_sfx("sfx_mine_boom", randf_range(0.94, 1.04), 0.0)
		"trap":
			_reveal_streak = 0
			play_sfx("sfx_trap_alarm", 1.0, -1.5)
		"shield_block":
			play_sfx("sfx_shield_block", randf_range(0.97, 1.04), -1.0)
		"treasure":
			play_sfx("sfx_treasure", 1.0, -1.5)
		"coin":
			play_sfx("sfx_coin", randf_range(0.97, 1.05), -2.5)
		"vault_open":
			play_sfx("sfx_vault_open", 1.0, -1.0)
		"heal":
			play_sfx("sfx_heal", 1.0, -2.0)
		"slime_wake":
			play_sfx("sfx_slime_wake", randf_range(0.93, 1.08), -2.5)
		"slime_hit":
			play_sfx("sfx_slime_hit", randf_range(0.94, 1.06), -1.0)
		"slime_die":
			play_sfx("sfx_slime_die", randf_range(0.95, 1.06), -1.0)
		"frost_freeze":
			play_sfx("sfx_frost_freeze", randf_range(0.96, 1.05), -1.5)
		"cinder_burst":
			play_sfx("sfx_cinder_burst", randf_range(0.94, 1.05), -0.5)
		"venom_spore":
			play_sfx("sfx_venom_spore", randf_range(0.95, 1.06), -2.5)
		"bone_crack":
			play_sfx("sfx_bone_crack", randf_range(0.96, 1.05), -1.0)
		"mimic_flee":
			play_sfx("sfx_mimic_flee", 1.0, -1.5)
		"goblin_wake":
			play_sfx("sfx_goblin_wake", randf_range(0.94, 1.08), -2.0)
		"goblin_steal":
			play_sfx("sfx_goblin_steal", randf_range(0.95, 1.06), -1.5)
		"goblin_die":
			play_sfx("sfx_goblin_die", randf_range(0.95, 1.05), -1.0)
		"goblin_burrow":
			play_sfx("sfx_goblin_burrow", 1.0, 0.0)
		"goblin_bribe":
			play_sfx("sfx_goblin_bribe", randf_range(0.97, 1.04), -0.5)
		"relic_pilfer":
			play_sfx("sfx_relic_pilfer", 1.0, -0.5)
		"anvil_forge":
			play_sfx("sfx_anvil_forge", randf_range(0.97, 1.03), 0.0)
		"legendary_buy":
			play_sfx("sfx_legendary_buy", 1.0, 0.0)
		"trace_found":
			play_sfx("sfx_trace_found", 1.0, -1.5)
		"scan":
			play_sfx("sfx_scan", 1.0, -1.5)
		"defuse":
			play_sfx("sfx_defuse", 1.0, -1.5)
		"exposed":
			play_sfx("sfx_defuse", 1.18, -4.0)
		"shop_buy":
			play_sfx("sfx_shop_buy", randf_range(0.98, 1.04), -1.5)
		"shop_sell":
			play_sfx("sfx_shop_sell", randf_range(0.98, 1.04), -2.0)
		"shop_reroll":
			play_sfx("sfx_reroll", randf_range(0.96, 1.05), -2.0)
		"shop_nope":
			play_sfx("sfx_shop_nope", 1.0, -3.5)
		"floor_clear":
			play_sfx("sfx_floor_clear", 1.0, -1.0)
		"victory":
			play_sfx("sfx_victory", 1.0, -0.5)
		"game_over":
			play_sfx("sfx_gameover", 1.0, -1.0)
