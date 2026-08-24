extends Control

const GAME_SCRIPT := preload("res://game.gd")
const BASE_VIEWPORT := Vector2(1920, 1080)
const RESULT_PANEL_POSITION := Vector2(530, 20)
const RESULT_ACTION_REGION := Rect2(492, 650, 830, 274)
const EXPECTED_PRIMARY := Rect2(792, 675, 518, 224)
const EXPECTED_SECONDARY := Rect2(510, 731, 259, 112)
const REPRESENTATIVE_LANDSCAPES := [
	Vector2(1920, 1080),
	Vector2(1280, 720),
	Vector2(1063, 540),
	Vector2(960, 540),
]

var _failed := false


func _ready() -> void:
	var game := GAME_SCRIPT.new() as Control
	add_child(game)
	await get_tree().process_frame
	game._prepare_win_result_panel({"match_will_end": false})
	await get_tree().process_frame

	_validate_current_result_layout(game)
	_validate_preserved_result_references(game)

	game.queue_free()
	if _failed:
		get_tree().quit(1)
		return
	print("PASS result_next_hand_double_size_test primary=518x224 secondary=259x112 ratio=2.0 divider_x=492 overlap=0 clipping=0 callbacks=1 viewports=4")
	get_tree().quit(0)


func _validate_current_result_layout(game: Control) -> void:
	var primary := Rect2(game._msg_ok.position, game._msg_ok.size)
	var secondary := Rect2(game._btn_table_view.position, game._btn_table_view.size)
	_assert(primary == EXPECTED_PRIMARY, "next-hand uses the current actual 518x224 rect")
	_assert(secondary == EXPECTED_SECONDARY, "view-table uses the current actual 259x112 rect")
	_assert(is_equal_approx(primary.size.x, secondary.size.x * 2.0) and is_equal_approx(primary.size.y, secondary.size.y * 2.0), "next-hand is exactly 2.0x view-table in both dimensions")
	_assert(secondary.end.x <= primary.position.x, "view-table remains left of next-hand")
	_assert(_rect_inside(primary, RESULT_ACTION_REGION), "next-hand is contained in the intended result action region")
	_assert(_rect_inside(secondary, RESULT_ACTION_REGION), "view-table is contained in the intended result action region")
	_assert(not primary.intersects(secondary), "result action buttons do not overlap")
	_assert(_has_action_divider(game), "result action divider remains at x=492")
	_assert(str(game._msg_ok.name) == "ResultPrimaryButtonAssetSlot", "next-hand retains its primary button role")
	_assert(str(game._btn_table_view.name) == "ResultSecondaryButtonAssetSlot", "view-table retains its secondary button role")
	_assert(_matching_connection_count(game._msg_ok, "_on_msg_ok_pressed") == 1, "next-hand callback remains mapped exactly once")
	_assert(_matching_connection_count(game._btn_table_view, "_on_table_view_pressed") == 1, "view-table callback remains mapped exactly once")
	for viewport_size: Vector2 in REPRESENTATIVE_LANDSCAPES:
		_assert(_mapped_inside_viewport(primary, viewport_size), "next-hand is unclipped at %s" % viewport_size)
		_assert(_mapped_inside_viewport(secondary, viewport_size), "view-table is unclipped at %s" % viewport_size)


func _validate_preserved_result_references(game: Control) -> void:
	_assert(str(game.PANEL_EXACT3_ART_PATHS.get("ResultBackgroundArtworkSlot", "")) == "res://assets/ui/panel_exact3/result_panel.webp", "adopted result panel reference remains exact")
	_assert(str(game.RESULT_BUTTON_ART_PATHS.get("next_hand", "")) == "res://assets/ui/result_buttons_exact2/next_hand.webp", "next-hand artwork reference remains exact")
	_assert(str(game.RESULT_BUTTON_ART_PATHS.get("view_table", "")) == "res://assets/ui/result_buttons_exact2/view_table.webp", "view-table artwork reference remains exact")
	_assert(game._msg_ok.icon != null and game._btn_table_view.icon != null, "actual result path binds both adopted button artworks")
	_assert(ResourceLoader.exists("res://assets/ui/panel_exact3/result_panel.webp"), "adopted result panel resource exists")
	_assert(ResourceLoader.exists("res://assets/ui/result_buttons_exact2/next_hand.webp"), "next-hand resource exists")
	_assert(ResourceLoader.exists("res://assets/ui/result_buttons_exact2/view_table.webp"), "view-table resource exists")
	for method_name: String in ["_add_result_hand", "_add_result_wanpai", "_add_result_yaku_list", "_add_result_rank_slot", "_result_score_transition_text"]:
		_assert(game.has_method(method_name), "%s result content path remains available" % method_name)
	for tier_name: String in ["mangan", "haneman", "baiman", "sanbaiman", "yakuman"]:
		_assert(game.SCORE_TIER_TEXTURES.has(tier_name), "%s score-tier reference remains available" % tier_name)


func _has_action_divider(game: Control) -> bool:
	for node: Node in game._result_dynamic_nodes:
		if node is ColorRect:
			var divider := node as ColorRect
			if divider.position == Vector2(492, 650) and divider.size == Vector2(2, 274):
				return true
	return false


func _matching_connection_count(button: Button, method_name: String) -> int:
	var count := 0
	for connection: Dictionary in button.pressed.get_connections():
		var target: Callable = connection.get("callable", Callable())
		if target.get_method() == method_name:
			count += 1
	return count


func _mapped_inside_viewport(local_rect: Rect2, viewport_size: Vector2) -> bool:
	var scale: float = minf(viewport_size.x / BASE_VIEWPORT.x, viewport_size.y / BASE_VIEWPORT.y)
	var content_size := BASE_VIEWPORT * scale
	var offset := (viewport_size - content_size) * 0.5
	var logical_rect := Rect2(RESULT_PANEL_POSITION + local_rect.position, local_rect.size)
	var mapped_rect := Rect2(offset + logical_rect.position * scale, logical_rect.size * scale)
	return _rect_inside(mapped_rect, Rect2(Vector2.ZERO, viewport_size))


func _rect_inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
