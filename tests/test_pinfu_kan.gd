extends SceneTree

const MahjongLogicScript = preload("res://autoload/MahjongLogic.gd")
var failures: Array[String] = []

func _init() -> void:
	var logic := MahjongLogicScript.new()
	var base_context := {
		"round_wind": 41,
		"player_wind": 42,
		"winning_tile_id": 35,
		"is_tsumo": false,
	}
	# 234p 345p 345s 678s 55p。5s は 34s の両面待ちで和了。
	var closed_hand := [22, 23, 24, 23, 24, 25, 33, 34, 35, 36, 37, 38, 25, 25]
	# 234p 345s 678s 55p。暗槓を含めて4面子1雀頭となる11枚の手牌部分。
	var kan_hand := [22, 23, 24, 33, 34, 35, 36, 37, 38, 25, 25]
	# 同一順子を含むため、暗槓が面前限定役（一盃口）を壊さないことも確認する。
	var ankan_menzen_hand := [22, 23, 24, 22, 23, 24, 33, 34, 35, 25, 25]

	_assert_has_pinfu(logic.check_yaku(closed_hand, base_context), "槓なしの門前両面待ち")

	var ankan_context := base_context.duplicate(true)
	ankan_context["open_melds"] = [{"type": "ankan", "tile_ids": [21, 21, 21, 21]}]
	var ankan_yaku: Array = logic.check_yaku(kan_hand, ankan_context)
	_assert_no_pinfu(ankan_yaku, "暗槓ありの両面待ち")
	_assert_has_yaku(logic.check_yaku(ankan_menzen_hand, ankan_context), "一盃口", "暗槓ありの門前限定役")

	var minkan_context := base_context.duplicate(true)
	minkan_context["open_melds"] = [{"type": "minkan", "tile_ids": [21, 21, 21, 21]}]
	_assert_no_pinfu(logic.check_yaku(kan_hand, minkan_context), "大明槓ありの両面待ち")

	if failures.is_empty():
		print("PASS test_pinfu_kan")
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		quit(1)

func _assert_has_pinfu(yaku: Array, label: String) -> void:
	if not _has_yaku(yaku, "平和"):
		failures.append(label + "で平和が検出されませんでした: " + str(yaku))

func _assert_no_pinfu(yaku: Array, label: String) -> void:
	if _has_yaku(yaku, "平和"):
		failures.append(label + "で平和が検出されました: " + str(yaku))

func _assert_has_yaku(yaku: Array, name: String, label: String) -> void:
	if not _has_yaku(yaku, name):
		failures.append(label + "で" + name + "が検出されませんでした: " + str(yaku))

func _has_yaku(yaku: Array, name: String) -> bool:
	for entry: Dictionary in yaku:
		if entry.get("name", "") == name:
			return true
	return false
