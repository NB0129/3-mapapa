extends Node

var _failed := false


func _ready() -> void:
	GameState.players = [{
		"hand": [],
		"discards": [],
		"naki": [],
		"nukita": [],
		"is_npc": false,
		"is_riichi": false,
		"is_open_riichi": false,
		"is_daburi": false,
		"is_ippatsu": false,
		"is_menzen": true,
		"wind": MahjongLogic.EAST,
	}]
	GameState.first_round_win_allowed = [false]
	GameState.dealer = 0
	GameState.round_wind = MahjongLogic.EAST
	GameState.wall = [MahjongLogic.make_tile(11)]
	GameState.rinshan = [MahjongLogic.make_tile(12)]
	GameState._kita_tile = MahjongLogic.make_tile(MahjongLogic.NORTH)

	# A preceding kan may have left the flag true. Kita must clear it before the
	# replacement draw is evaluated.
	GameState._drew_from_rinshan = true
	GameState._finish_kita(0)
	_assert(GameState.players[0].hand.size() == 1, "北抜き後に補充牌が1枚追加される")
	_assert(not GameState._drew_from_rinshan, "北抜き後は嶺上開花フラグを明示的に解除する")
	var kita_context: Dictionary = GameState._build_context(0, true)
	_assert(not bool(kita_context.get("is_rinshan", true)), "北抜き補充ツモのcontextはis_rinshan=false")

	# The same scoring context must still recognize the flag used by actual kan
	# replacement draws.
	GameState._drew_from_rinshan = true
	var kan_context: Dictionary = GameState._build_context(0, true)
	_assert(bool(kan_context.get("is_rinshan", false)), "カン後の補充ツモはis_rinshan=trueを維持する")

	if _failed:
		get_tree().quit(1)
		return
	print("PASS north_replacement_no_rinshan kita_context0=1 stale_kan_cleared=1 kan_context1=1")
	get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
