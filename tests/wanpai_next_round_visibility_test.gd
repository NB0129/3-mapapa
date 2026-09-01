extends Node

const GAME_SCRIPT := preload("res://game.gd")

var _failed := false


func _ready() -> void:
	var game := GAME_SCRIPT.new() as Control
	add_child(game)
	await get_tree().process_frame
	_validate_wanpai(game, "initial round")

	game._prepare_win_result_panel({"match_will_end": false})
	_assert(not game._wanpai_box.visible, "和了リザルトではlive卓の王牌親を非表示にする")
	game._on_game_started()
	await get_tree().process_frame
	_validate_wanpai(game, "next round after win result")

	game._prepare_win_result_panel({"match_will_end": false})
	game._set_result_display_visible(false)
	_assert(game._wanpai_box.visible, "卓上を見るではlive卓の王牌を表示する")
	game._set_result_display_visible(true)
	_assert(not game._wanpai_box.visible, "リザルトへ戻るとlive卓の王牌を再び隠す")
	game._on_game_started()
	await get_tree().process_frame
	_validate_wanpai(game, "next round after table-view round trip")

	if _failed:
		get_tree().quit(1)
		return
	print("PASS wanpai_next_round_visibility parent1=1 rinshan4=1 dora_initial1=1 table_view_round_trip=1")
	get_tree().quit(0)


func _validate_wanpai(game: Control, context: String) -> void:
	_assert(game._wanpai_box.visible and game._wanpai_box.is_visible_in_tree(), context + ": 王牌親が表示される")
	_assert(game._wanpai_rinshan_rects.size() == 4, context + ": 嶺上表示は4つ")
	for rect in game._wanpai_rinshan_rects:
		_assert(is_instance_valid(rect) and rect.visible, context + ": 全嶺上表示が復元される")
	_assert(game._wanpai_dora_rects.size() == 5, context + ": ドラ表示枠は5つ")
	if game._wanpai_dora_rects.size() == 5:
		var first_dora := game._wanpai_dora_rects[0] as TextureRect
		_assert(first_dora.visible and first_dora.texture != null, context + ": 初期ドラ表示が復元される")
		for i in range(1, game._wanpai_dora_rects.size()):
			_assert(not (game._wanpai_dora_rects[i] as TextureRect).visible, context + ": 未公開ドラ枠は非表示")


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
