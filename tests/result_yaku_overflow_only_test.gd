extends Node

const GAME_SCRIPT := preload("res://game.gd")

var _failed := false

func _ready() -> void:
	var game := GAME_SCRIPT.new() as Control
	add_child(game)
	await get_tree().process_frame
	game._prepare_win_result_panel({"match_will_end": false})
	_assert(game.RESULT_YAKU_CONTENT_RECT.size.y == 312.0, "yaku content height remains exactly 312px")
	_assert(game.RESULT_YAKU_ROW_HEIGHT == 52.0 and game.RESULT_YAKU_MAX_ROWS_PER_COLUMN == 6, "font30 uses fixed 52px rows with six-row capacity")
	_validate_count(game, 4, 4, 0)
	_validate_count(game, 6, 6, 0)
	_validate_count(game, 7, 6, 1)
	_validate_count(game, 12, 6, 6)
	_validate_rejected_thirteen(game)
	if _failed:
		get_tree().quit(1)
		return
	print("PASS result_yaku_overflow_only count4_left_only_packed=1 count6_left_only=1 count7_6_plus_1=1 count12_6_plus_6=1 count13_fail_closed=1 row52=1 scroll0=1 containment=1 overlap0=1")
	get_tree().quit(0)


func _validate_count(game: Control, count: int, expected_left: int, expected_right: int) -> void:
	var flow := game._add_result_yaku_list(_make_yaku(count)) as Control
	_assert(flow != null and not bool(flow.get_meta("overflow_rejected", true)), "supported yaku count is accepted")
	if flow == null:
		return
	_assert(flow.get_child_count() == count, "every supported yaku creates exactly one row")
	_assert(int(flow.get_meta("left_row_count")) == expected_left and int(flow.get_meta("right_row_count")) == expected_right, "overflow-only column counts are exact")
	_assert(bool(flow.get_meta("right_column_active")) == (expected_right > 0), "right column exists only after the sixth item")
	_assert(_count_type(flow, "ScrollContainer") == 0 and _count_type(flow, "ScrollBar") == 0, "overflow-only flow creates no scroll UI")
	var rects: Array[Rect2] = []
	var left_drawn_right: float = 0.0
	var right_drawn_left: float = flow.size.x
	var actual_left := 0
	var actual_right := 0
	for i in range(flow.get_child_count()):
		var row := flow.get_child(i) as Label
		_assert(row != null and not row.visible and row.get_theme_font_size("font_size") == game.RESULT_YAKU_FONT_SIZE, "each supported row starts hidden at font30")
		if row == null:
			continue
		var column: int = int(row.get_meta("flow_column"))
		var row_index: int = int(row.get_meta("flow_row"))
		var expected_column: int = 0 if i < game.RESULT_YAKU_MAX_ROWS_PER_COLUMN else 1
		var expected_row: int = i if expected_column == 0 else i - game.RESULT_YAKU_MAX_ROWS_PER_COLUMN
		_assert(column == expected_column and row_index == expected_row, "source order fills left six before right")
		_assert(is_equal_approx(row.position.y, float(expected_row) * game.RESULT_YAKU_ROW_HEIGHT) and is_equal_approx(row.size.y, game.RESULT_YAKU_ROW_HEIGHT), "rows use fixed 52px top-packed steps")
		var rect := Rect2(row.position, row.size * row.scale)
		_assert(_inside(rect, Rect2(Vector2.ZERO, flow.size)), "every row remains inside the 312px role field")
		for prior: Rect2 in rects:
			_assert(not rect.intersects(prior), "role rows never overlap")
		rects.append(rect)
		if column == 0:
			actual_left += 1
			left_drawn_right = maxf(left_drawn_right, rect.end.x)
		else:
			actual_right += 1
			right_drawn_left = minf(right_drawn_left, rect.position.x)
	_assert(actual_left == expected_left and actual_right == expected_right, "no right-column labels exist for six or fewer roles")
	if expected_right == 0:
		_assert(float(flow.get_meta("column_gap")) == 0.0, "single-column counts reserve no inter-column gap")
	else:
		var gap := right_drawn_left - left_drawn_right
		_assert(gap >= game.RESULT_YAKU_COLUMN_GAP_MIN and gap <= game.RESULT_YAKU_COLUMN_GAP_TARGET, "overflow column keeps only the required 16-24px gap")
	if count == 4:
		_assert(rects.size() == 4 and rects[0].position.y == 0.0 and rects[3].position.y == 156.0, "four roles remain one packed left column instead of 2+2")
	_dispose_flow(game, flow)


func _validate_rejected_thirteen(game: Control) -> void:
	var flow := game._add_result_yaku_list(_make_yaku(13)) as Control
	_assert(flow != null and bool(flow.get_meta("overflow_rejected", false)), "thirteen roles are rejected fail-closed")
	_assert(flow != null and flow.get_child_count() == 0 and int(flow.get_meta("rejected_count", 0)) == 13, "rejected overflow draws no partial role list")
	if flow != null:
		_dispose_flow(game, flow)


func _make_yaku(count: int) -> Array:
	var yaku: Array = []
	for i in range(count):
		yaku.append({"name": "検証役%02d" % i, "han": i % 3 + 1})
	return yaku


func _dispose_flow(game: Control, flow: Control) -> void:
	game._result_dynamic_nodes.erase(flow)
	game._msg_panel.remove_child(flow)
	flow.queue_free()


func _count_type(root: Node, type_name: String) -> int:
	var count := 1 if root.is_class(type_name) else 0
	for child: Node in root.get_children():
		count += _count_type(child, type_name)
	return count


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
