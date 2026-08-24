extends "res://game.gd"

var test_se_calls: int = 0
var test_delay_calls: int = 0
var test_events: Array[Dictionary] = []

func _play_result_yaku_reveal_se() -> void:
	test_se_calls += 1
	test_events.append({"kind": "se", "visible": _visible_yaku_source_indices()})


func _result_delay() -> void:
	test_delay_calls += 1
	test_events.append({"kind": "delay", "visible": _visible_yaku_source_indices()})
	await get_tree().process_frame


func _visible_yaku_source_indices() -> Array[int]:
	var indices: Array[int] = []
	var flow := _msg_panel.get_node_or_null("ResultYakuTwoColumnFlow") as Control
	if flow == null:
		return indices
	for child: Node in flow.get_children():
		if child is Label and (child as Label).visible:
			indices.append(int(child.get_meta("source_index")))
	return indices
