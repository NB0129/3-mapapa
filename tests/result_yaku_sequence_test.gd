extends Node

const TEST_GAME_SCRIPT := preload("res://tests/result_yaku_sequence_test_game.gd")

var _failed := false
var _reveal_events: Array[Dictionary] = []

func _ready() -> void:
	var game := TEST_GAME_SCRIPT.new()
	add_child(game)
	await get_tree().process_frame
	game._prepare_win_result_panel({"match_will_end": false})
	var yaku: Array = [
		{"name": "立直", "han": 1}, {"name": "一発", "han": 1},
		{"name": "門前清自摸和", "han": 1}, {"name": "平和", "han": 1},
		{"name": "一盃口", "han": 1}, {"name": "ドラ", "han": 2},
		{"name": "赤ドラ", "han": 1}, {"name": "裏ドラ", "han": 1},
	]
	var flow := game._add_result_yaku_list(yaku) as Control
	_assert(flow != null and flow.get_child_count() == yaku.size(), "all yaku rows are built once")
	if flow == null:
		get_tree().quit(1)
		return
	var rows_per_column: int = int(flow.get_meta("rows_per_column"))
	for child: Node in flow.get_children():
		var row := child as Label
		_assert(row != null and not row.visible, "every yaku row is initially hidden")
		if row != null:
			row.visibility_changed.connect(_on_row_visibility_changed.bind(row))
	await game._reveal_result_yaku_rows(flow)
	_assert(game.test_se_calls == yaku.size(), "legacy yaku SE is invoked exactly once per item")
	_assert(game.test_delay_calls == yaku.size(), "legacy reveal delay is awaited exactly once per item")
	_assert(game.RESULT_STEP_DELAY == 0.2, "legacy reveal interval remains exactly 0.2 seconds")
	_assert(game.RESULT_YAKU_SE_PATH == "wav/yakuhyouji.wav" and game.RESULT_YAKU_SE_VOLUME == 1.5, "legacy yaku SE asset and volume remain exact")
	_assert(ResourceLoader.exists("res://se/wav/yakuhyouji.wav"), "legacy yaku SE resource remains reachable")
	_assert(_reveal_events.size() == yaku.size(), "every row becomes visible exactly once")
	_assert(game.test_events.size() == yaku.size() * 2, "every item records exactly one SE event followed by one delay event")
	for i in range(flow.get_child_count()):
		var row := flow.get_child(i) as Label
		var expected_column := 0 if i < rows_per_column else 1
		var expected_row := i % rows_per_column
		_assert(row.visible and int(row.get_meta("source_index")) == i, "reveal preserves source order")
		_assert(int(row.get_meta("flow_column")) == expected_column and int(row.get_meta("flow_row")) == expected_row, "two-column order is left top-to-bottom then right top-to-bottom")
		if i < _reveal_events.size():
			_assert(int(_reveal_events[i].index) == i, "visible events occur in exact source order")
			if i > 0:
				_assert(int(_reveal_events[i].frame) > int(_reveal_events[i - 1].frame), "each next row waits for the preceding reveal interval")
		var expected_visible: Array[int] = []
		for visible_idx in range(i + 1):
			expected_visible.append(visible_idx)
		if i * 2 + 1 < game.test_events.size():
			var se_event: Dictionary = game.test_events[i * 2]
			var delay_event: Dictionary = game.test_events[i * 2 + 1]
			_assert(se_event.kind == "se" and delay_event.kind == "delay", "each item runs SE before its reveal delay")
			_assert(se_event.visible == expected_visible and delay_event.visible == expected_visible, "only the accumulated source-order rows are visible at each item cadence")
	if _failed:
		get_tree().quit(1)
		return
	print("PASS result_yaku_sequence initial_visible0=1 order_left_then_right=1 event_order_se_then_delay=1 accumulated_visibility=1 delay_exact1_per_item=1 se_exact1_per_item=1 legacy_asset=1 interval_0_2=1")
	get_tree().quit(0)


func _on_row_visibility_changed(row: Label) -> void:
	if row.visible:
		_reveal_events.append({"index": int(row.get_meta("source_index")), "frame": Engine.get_process_frames()})


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
