extends Node

const GAME_SCRIPT := preload("res://game.gd")

var _failed := false
var _observed_draw_game_ended := 0


func _ready() -> void:
	var game := GAME_SCRIPT.new() as Control
	add_child(game)
	await get_tree().process_frame
	_assert(GameState.players.size() == 3, "test game initializes all three players")
	if GameState.players.size() != 3:
		_finish()
		return

	var observer := Callable(self, "_on_game_ended_observed")
	GameState.game_ended.connect(observer)
	_reset_result_visibility(game)
	GameState.game_ended.emit(_make_draw_result({}))
	await get_tree().process_frame
	_assert(_observed_draw_game_ended == 1, "draw=true game_ended signal is emitted exactly once")
	_validate_result_visible(game, "empty tenpai_info game_ended path")
	_validate_draw_geometry(game, "empty tenpai_info game_ended path")
	GameState.game_ended.disconnect(observer)

	_reset_result_visibility(game)
	await get_tree().process_frame
	await game._show_result_sequence(_make_draw_result({"tenpai": [], "noten": [], "payment": 0}), false)
	_validate_result_visible(game, "no-tenpai sequence")
	_validate_draw_geometry(game, "no-tenpai sequence")

	_reset_result_visibility(game)
	await get_tree().process_frame
	game._show_result_sequence(_make_draw_result({"tenpai": [0], "noten": [1, 2], "payment": 3000}), false)
	await get_tree().process_frame
	_assert(not game._win_overlay.visible and not game._msg_panel.visible and not game._msg_ok.visible, "tenpai hand reveal completes before the result becomes visible")
	await get_tree().create_timer(3.2).timeout
	await get_tree().process_frame
	_validate_result_visible(game, "tenpai async completion")
	_validate_draw_geometry(game, "tenpai async completion")
	_finish()


func _make_draw_result(tenpai_info: Dictionary) -> Dictionary:
	var scores: Array = []
	var winds: Array = []
	for player: Dictionary in GameState.players:
		scores.append(int(player.get("score", 0)))
		winds.append(int(player.get("wind", MahjongLogic.EAST)))
	return {
		"draw": true,
		"tenpai_info": tenpai_info,
		"score_before": scores.duplicate(),
		"score_after": scores.duplicate(),
		"player_winds": winds,
		"match_will_end": false,
		"oorasu_choice_required": false,
	}


func _reset_result_visibility(game: Control) -> void:
	game._clear_result_dynamic_nodes()
	game._win_overlay.visible = false
	game._msg_panel.visible = false
	game._msg_ok.visible = false
	game._btn_table_view.visible = false


func _validate_result_visible(game: Control, context: String) -> void:
	_assert(game._win_overlay.visible and game._win_overlay.is_visible_in_tree(), context + ": overlay visible")
	_assert(game._msg_panel.visible and game._msg_panel.is_visible_in_tree(), context + ": panel visible")
	_assert(game._msg_ok.visible and game._msg_ok.is_visible_in_tree(), context + ": next button visible")
	_assert(game._btn_table_view.visible, context + ": table-view button remains visible")
	_assert(game._msg_panel.name == "DrawResultPanelAssetSlot", context + ": draw panel role remains exact")

func _validate_draw_geometry(game: Control, context: String) -> void:
	var artwork := load(str(game.PANEL_EXACT3_ART_PATHS.DrawResultBackgroundArtworkSlot)) as Texture2D
	_assert(artwork != null and artwork.get_size() == Vector2(934, 669), context + ": adopted draw artwork source geometry remains exact")
	_assert(game.DRAW_RESULT_INNER_RECT == Rect2(64, 90, 1092, 648), context + ": runtime safe inner frame remains exact")
	var title := game._msg_panel.get_node_or_null("DrawResultTitle") as Label
	var summary := game._msg_panel.get_node_or_null("DrawResultSummary") as Label
	var footer := game._msg_panel.get_node_or_null("DrawResultFooter") as Label
	_assert(title != null and summary != null and footer != null, context + ": title summary and footer exist")
	if title == null or summary == null or footer == null:
		return
	var title_rect := Rect2(title.position, title.size)
	var summary_rect := Rect2(summary.position, summary.size)
	var footer_rect := Rect2(footer.position, footer.size)
	_assert(_inside(title_rect, game.DRAW_RESULT_INNER_RECT), context + ": title stays inside the adopted art inner frame")
	_assert(title.get_theme_font_size("font_size") == game.DRAW_RESULT_TITLE_FONT_SIZE, context + ": title uses the fitted readable font size")
	_assert(_inside(summary_rect, game.DRAW_RESULT_INNER_RECT) and _inside(footer_rect, game.DRAW_RESULT_INNER_RECT), context + ": summary and footer stay inside the inner frame")
	var card_rects: Array[Rect2] = []
	for i in range(3):
		var card := game._msg_panel.get_node_or_null("DrawPlayerGrid%d" % i) as Panel
		_assert(card != null, context + ": player card %d exists" % i)
		if card == null:
			continue
		var card_rect := Rect2(card.position, card.size)
		var expected_position: Vector2 = game.DRAW_RESULT_CARD_ORIGIN + Vector2(float(i) * (game.DRAW_RESULT_CARD_SIZE.x + game.DRAW_RESULT_CARD_GAP), 0)
		_assert(card.position == expected_position and card.size == game.DRAW_RESULT_CARD_SIZE, context + ": player card %d uses equal fitted geometry" % i)
		_assert(_inside(card_rect, game.DRAW_RESULT_INNER_RECT), context + ": player card %d stays inside the adopted art inner frame" % i)
		for child: Node in card.get_children():
			if child is Label:
				_assert((child as Label).get_theme_font_size("font_size") >= game.UI_FONT_SECONDARY, context + ": player card text remains readable")
		card_rects.append(card_rect)
	_assert(card_rects.size() == 3, context + ": exactly three player cards are measured")
	var all_rects: Array[Rect2] = [title_rect, summary_rect]
	all_rects.append_array(card_rects)
	all_rects.append(footer_rect)
	all_rects.append(Rect2(game._btn_table_view.position, game._btn_table_view.size))
	all_rects.append(Rect2(game._msg_ok.position, game._msg_ok.size))
	for rect: Rect2 in all_rects:
		_assert(_inside(rect, game.DRAW_RESULT_INNER_RECT), context + ": every draw element stays inside the inner frame")
	for i in range(all_rects.size()):
		for j in range(i + 1, all_rects.size()):
			_assert(not all_rects[i].intersects(all_rects[j]), "%s: draw elements %d and %d do not overlap (%s vs %s)" % [context, i, j, str(all_rects[i]), str(all_rects[j])])


func _on_game_ended_observed(result: Dictionary) -> void:
	if result.get("draw", false):
		_observed_draw_game_ended += 1


func _finish() -> void:
	if _failed:
		get_tree().quit(1)
		return
	print("PASS draw_result_visibility_regression game_ended_draw_path=1 empty_info=1 no_tenpai=1 tenpai_async=1 overlay=1 panel=1 next=1 inner_frame=1 title=1 cards3=1 overlap0=1")
	get_tree().quit(0)

func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
