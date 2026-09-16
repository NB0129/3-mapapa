extends Node

# Run with a separate test user directory. This test does not call save_data.
var _failed := false
var _ui: Node
var _draws: Array = []
var _stale_callback := false

func _ready() -> void:
	# Exercise the actual UI handler without starting a game scene or audio.
	var source := FileAccess.get_file_as_string("res://game.gd")
	var start := source.find("func _skip_naki_opportunity()")
	var stop := source.find("\nfunc ", start + 1)
	if start < 0 or stop < 0:
		push_error("Cannot extract production auto-skip handler")
		get_tree().quit(1)
		return
	var script := GDScript.new()
	script.source_code = "extends Node\n" + source.substr(start, stop - start) + "\nfunc _clear_call_target_highlight(_reason):\n\tpass\nfunc _set_action_buttons_state(_a,_b,_c,_d,_e,_f,_g,_h):\n\tpass\n"
	if script.reload() != OK:
		get_tree().quit(1)
		return
	_ui = script.new()
	add_child(_ui)
	GameState.tile_drawn.connect(func(i): _draws.append(i))
	GameState.pon_opportunity.connect(func(_i, _from, _tile): _ui.call_deferred("_skip_naki_opportunity"))
	GameState.tile_discarded.connect(func(_i, _tile):
		if _stale_callback:
			_ui._skip_naki_opportunity()
			GameState.player_skip())
	call_deferred("_run")

func _tiles(ids: Array) -> Array:
	var result: Array = []
	for id in ids:
		result.append(MahjongLogic.make_tile(id))
	return result

func _setup() -> void:
	GameState.players = [
		GameState._make_player("human", false, MahjongLogic.EAST),
		GameState._make_player("caller", true, MahjongLogic.SOUTH, "kuma_hiyake"),
		GameState._make_player("discarder", true, MahjongLogic.WEST, "kuma_hokkyoku")]
	GameState.players[0].hand = _tiles([9,10,11,12,13,14,15,16,17,18,20,22,24])
	GameState.players[1].hand = _tiles([9,10,12,13,15,16,18,20,22,24,26,MahjongLogic.CHUN,MahjongLogic.CHUN])
	GameState.players[2].hand = _tiles([9,11,12,14,16,17,19,20,22,23,25,26,MahjongLogic.HAKU,MahjongLogic.CHUN])
	GameState.wall = _tiles([10,12,14,16,18,20,22,24,26])
	GameState.rinshan = _tiles([11,13,15,17])
	GameState.dora_indicators = _tiles([9])
	GameState.ura_dora_indicators = _tiles([10])
	GameState.current_player = 2
	GameState.phase = GameState.Phase.NPC_TURN
	GameState.action_is_ron = false
	GameState.action_pon_from = -1
	GameState.action_winner_idx = -1
	GameState.action_minkan_possible = false
	GameState.action_ron_candidates = []
	GameState._pending_npc_ron_after_skip = -1
	GameState._pending_kita_player = -1
	GameState._pending_ankan_player = -1
	GameState._pending_kakan_player = -1
	GameState._suukantsu_pending = -1
	GameState._recorder = null
	GameState.daburi_allowed = [false, false, false]
	GameState.first_round_win_allowed = [false, false, false]
	GameState.round_wind = MahjongLogic.EAST
	GameState.kyoku_has_meld = false
	_stale_callback = false
	_draws.clear()

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)

func _npc_case(mode: String) -> void:
	_setup()
	if mode == "stale_discard":
		GameState.action_pon_from = 2
		GameState.action_is_ron = true
		GameState.action_winner_idx = 0
		_stale_callback = true
	if mode == "npc_kan":
		GameState.players[1].hand[10] = MahjongLogic.make_tile(MahjongLogic.CHUN)
	GameState._do_discard_internal(2, 13)
	_check(GameState.phase == GameState.Phase.ACTION_WAIT and GameState.action_pon_from == -1, mode + " fixture reaches NPC call wait")
	_check(not GameState.can_player_skip_naki(), mode + " NPC wait not owned by human")
	if mode in ["ui_before", "npc_kan"]:
		_ui._skip_naki_opportunity()
	elif mode == "direct_before":
		GameState.player_skip()
	elif mode == "repeat":
		for i in range(20):
			_ui._skip_naki_opportunity()
			GameState.player_skip()
			_ui.call_deferred("_skip_naki_opportunity")
	_check(GameState.players[0].hand.size() == 13, mode + " no premature human draw")
	if mode == "ui_after":
		await get_tree().create_timer(0.09).timeout
		_check(GameState.current_player == 1 and GameState.phase == GameState.Phase.NPC_TURN, "NPC owns pon discard phase")
		_ui._skip_naki_opportunity()
		GameState.player_skip()
	await get_tree().create_timer(0.8).timeout
	_check(GameState.players[0].hand.size() == 14 and _draws.count(0) == 1, mode + " exactly one human draw")
	_check(GameState.current_player == 0 and GameState.phase == GameState.Phase.PLAYER_TURN, mode + " reaches playable human turn")
	_check(GameState.players[1].naki.size() == 1, mode + " NPC call still completes")
	if mode == "npc_kan":
		_check(GameState.players[1].naki[0].type == "minkan", "NPC minkan fixture")
	print("CASE ", mode, " human_hand=", GameState.players[0].hand.size(), " human_draws=", _draws.count(0))

func _human_cases() -> void:
	for minkan in [false, true]:
		_setup()
		GameState.last_discard_player = 2
		GameState.last_discarded_tile = MahjongLogic.make_tile(9)
		GameState.action_pon_from = 2
		GameState.action_minkan_possible = minkan
		GameState.phase = GameState.Phase.ACTION_WAIT
		_check(GameState.can_player_skip_naki(), "human pon/kan can skip")
		_ui._skip_naki_opportunity()
		GameState.player_skip()
		_check(_draws.count(0) == 1 and GameState.players[0].hand.size() == 14, "human skip advances once")
		_check(GameState.action_pon_from == -1, "human skip consumes opportunity")
	_setup()
	GameState.phase = GameState.Phase.ACTION_WAIT
	GameState.action_is_ron = true
	GameState.action_winner_idx = 0
	GameState.last_discard_player = 2
	GameState.players[0].is_riichi = true
	_ui._skip_naki_opportunity()
	_check(_draws.is_empty() and not GameState.players[0].is_doujun_furiten, "auto skip preserves human ron")
	GameState.player_skip()
	# The immediately following human draw clears temporary furiten, but not
	# the permanent riichi-pass flag.
	_check(not GameState.players[0].is_doujun_furiten and GameState.players[0].is_riichi_furiten, "manual ron skip preserves riichi furiten across draw")
	_check(_draws.count(0) == 1, "manual ron skip advances")
	_setup()
	GameState.phase = GameState.Phase.ACTION_WAIT
	GameState.action_is_ron = true
	GameState.action_winner_idx = 1
	GameState.player_skip()
	_check(_draws.is_empty() and not GameState.players[0].is_doujun_furiten, "cannot skip NPC ron")
	for pending in ["_pending_kita_player", "_pending_ankan_player", "_pending_kakan_player"]:
		_setup()
		GameState.phase = GameState.Phase.ACTION_WAIT
		GameState.action_is_ron = true
		GameState.action_winner_idx = 0
		GameState.last_discard_player = 1
		GameState.set(pending, 1)
		GameState.player_skip()
		_check(GameState.get(pending) == -1 and _draws == [1], pending + " resumes exactly one replacement draw")
		_check(GameState.players[0].is_doujun_furiten, pending + " manual pass sets temporary furiten")
		_check(GameState.phase == GameState.Phase.NPC_TURN and GameState.current_player == 1, pending + " resumes NPC")
		_check(GameState._drew_from_rinshan == (pending != "_pending_kita_player"), pending + " rinshan semantics")
		GameState.player_skip()
		_check(_draws == [1], pending + " duplicate skip ignored")
		await get_tree().create_timer(0.8).timeout

func _run() -> void:
	for iteration in range(5):
		print("ITERATION ", iteration + 1)
		for mode in ["control", "ui_before", "direct_before", "ui_after", "repeat", "stale_discard", "npc_kan"]:
			await _npc_case(mode)
	await _human_cases()
	print("PASS naki_skip_ownership" if not _failed else "FAIL naki_skip_ownership")
	get_tree().quit(1 if _failed else 0)
