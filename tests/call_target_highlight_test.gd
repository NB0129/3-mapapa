extends Node

const GAME_SCRIPT := preload("res://game.gd")
const FOCUS_TILE_ID := 25

var _failed := false
var _game: Control
var _owner_idx := 2
var _latest_tile: Dictionary


func _ready() -> void:
	_game = GAME_SCRIPT.new() as Control
	add_child(_game)
	await get_tree().process_frame
	_assert(GameState.players.size() == 3, "test game initializes three players")
	if GameState.players.size() != 3:
		_finish()
		return
	_prepare_focus_state()
	_test_exact_latest_river_focus()
	_test_hand_candidates_and_pon_choice_persistence()
	_test_refresh_persistence()
	_test_taken_variant_and_non_river_fail_closed()
	_test_runtime_clear()
	_test_clear_path_wiring()
	_finish()


func _prepare_focus_state() -> void:
	_game._clear_call_target_highlight("test_setup")
	_game._player_drew = false
	_game._selected_idx = -1
	_game._pon_select_mode = false
	_game._pon_selectable.clear()
	_game._kan_select_mode = false
	_game._kan_selectable.clear()
	var older_duplicate := MahjongLogic.make_tile(FOCUS_TILE_ID)
	var taken_duplicate := MahjongLogic.make_tile(FOCUS_TILE_ID)
	taken_duplicate["is_taken"] = true
	_latest_tile = MahjongLogic.make_tile(FOCUS_TILE_ID)
	_latest_tile["is_riichi_tile"] = true
	GameState.players[_owner_idx].discards = [older_duplicate, taken_duplicate, _latest_tile]
	GameState.players[1].discards = [MahjongLogic.make_tile(31)]
	GameState.players[0].discards = [MahjongLogic.make_tile(41)]
	GameState.players[0].hand = [
		MahjongLogic.make_tile(FOCUS_TILE_ID),
		MahjongLogic.make_tile(FOCUS_TILE_ID, true),
		MahjongLogic.make_tile(FOCUS_TILE_ID),
		MahjongLogic.make_tile(26),
	]
	GameState.last_discard_player = _owner_idx
	GameState.last_discarded_tile = _latest_tile
	GameState.action_pon_from = _owner_idx
	GameState.action_minkan_possible = true
	GameState.action_is_ron = false
	GameState.phase = GameState.Phase.ACTION_WAIT
	_game._refresh_all()
	_game._capture_latest_river_discard_source(_owner_idx, _latest_tile)
	_game._activate_call_target_highlight(_owner_idx, _latest_tile, ["ron", "pon", "kan"])


func _test_exact_latest_river_focus() -> void:
	var focus: Dictionary = _game._call_target_focus
	_assert(
		int(focus.get("owner_idx", -1)) == _owner_idx
			and int(focus.get("discard_index", -1)) == 2
			and int(focus.get("tile_id", -1)) == FOCUS_TILE_ID
			and str(focus.get("tile_variant", "")) == "false:false:false",
		"logical focus preserves owner/index/tile/variant"
	)
	var target := _river_node(_owner_idx, 2)
	var older := _river_node(_owner_idx, 0)
	var taken := _river_node(_owner_idx, 1)
	_assert(target != null and older != null and taken != null, "river metadata map contains all exact indices")
	if target == null or older == null or taken == null:
		return
	_assert(
		int(target.get_meta("river_owner_idx", -1)) == _owner_idx
			and int(target.get_meta("river_discard_index", -1)) == 2
			and int(target.get_meta("river_tile_id", -1)) == FOCUS_TILE_ID
			and str(target.get_meta("river_tile_variant", "")) == "false:false:false",
		"rendered target carries owner/index/tile/variant metadata"
	)
	_assert(bool(target.get_meta("call_target_active", false)), "latest river tail is the exact active target")
	_assert(not bool(older.get_meta("call_target_active", false)), "older duplicate never becomes active")
	_assert(not bool(taken.get_meta("call_target_active", false)), "taken duplicate never becomes active")
	_assert(_has_cue(older, "same_river_dim") and _has_cue(taken, "same_river_dim"), "non-target tiles in the same river are lightly dimmed")
	_assert(not _has_cue(target, "same_river_dim"), "target itself is not dimmed")
	_assert(
		not _has_cue(_river_node(0, 0), "same_river_dim")
			and not _has_cue(_river_node(1, 0), "same_river_dim"),
		"other rivers are never dimmed"
	)
	var common := target.get_node_or_null("CallTargetCommonCue") as Control
	_assert(
		common != null
			and common.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and common.get_meta("call_color", Color.TRANSPARENT) == Color.WHITE
			and int(common.get_meta("border_width", 0)) >= 5,
		"common non-color cue is a thick white input-ignoring outline"
	)
	for action: String in ["ron", "pon", "kan"]:
		var ring := target.get_node_or_null("CallTargetActionRing_%s" % action) as Control
		_assert(
			ring != null
				and ring.mouse_filter == Control.MOUSE_FILTER_IGNORE
				and ring.get_parent() == target
				and ring.get_meta("call_color", Color.TRANSPARENT) == _game.CALL_TARGET_ACTION_COLORS[action],
			"%s ring uses its exact action color and follows the tile" % action
		)
	_assert(_action_ring_count(target) == 3, "multiple eligible actions render three rings on one target")
	_assert(
		is_equal_approx(float(target.get_meta("call_pulse_min", 0.0)), 1.0)
			and is_equal_approx(float(target.get_meta("call_pulse_max", 0.0)), 1.10)
			and _game._call_target_pulse_tween != null,
		"target pulse is configured for 1.00 to 1.10"
	)
	_assert(
		is_equal_approx(target.rotation_degrees, 270.0)
			and bool(target.get_meta("river_is_riichi_tile", false)),
		"decoration follows the upper-seat rotated riichi tile"
	)


func _test_hand_candidates_and_pon_choice_persistence() -> void:
	_game._refresh_hand()
	var candidate_count := 0
	for node in _game._tile_buttons:
		var container := node as Control
		var tile_id := int(container.get_meta("hand_tile_id", -1))
		if tile_id == FOCUS_TILE_ID:
			candidate_count += 1
			_assert(
				(container.get_meta("call_hand_candidate_actions", []) as Array) == ["pon", "kan"]
					and container.get_node_or_null("CallHandCandidateRing_pon") != null
					and container.get_node_or_null("CallHandCandidateRing_kan") != null
					and container.mouse_filter == Control.MOUSE_FILTER_STOP,
				"each of the exact three hand copies keeps input and gets Pon plus Daiminkan cues"
			)
		else:
			_assert(not container.has_meta("call_hand_candidate_actions"), "unrelated hand tile has no call cue")
	_assert(candidate_count == 3, "Daiminkan highlights exactly three hand copies")

	_game._pon_select_mode = true
	_game._pon_selectable = [0, 1, 2]
	_game._refresh_hand()
	var unrelated := _hand_node(3)
	_assert(unrelated != null and _has_existing_choice_dim(unrelated), "existing hand-choice dim remains on non-selectable copies")
	for idx in [0, 1, 2]:
		var candidate := _hand_node(idx)
		_assert(
			candidate != null
				and not _has_existing_choice_dim(candidate)
				and candidate.get_node_or_null("CallHandCandidateRing_pon") != null,
			"candidate input/dim behavior is preserved under call cue"
		)

	_game._pon_select_mode = false
	_game._pon_selectable.clear()
	_game._activate_call_target_highlight(_owner_idx, _latest_tile, ["ron"])
	_game._refresh_hand()
	for node in _game._tile_buttons:
		_assert(not (node as Control).has_meta("call_hand_candidate_actions"), "Ron highlights river only")

	_game._activate_call_target_highlight(_owner_idx, _latest_tile, ["pon", "kan"])
	GameState.action_pon_from = _owner_idx
	_game._on_pon_pressed()
	_assert(
		_game._pon_select_mode
			and not _game._call_target_focus.is_empty()
			and bool(_river_node(_owner_idx, 2).get_meta("call_target_active", false)),
		"river focus persists during Pon hand-choice"
	)
	_game._pon_select_mode = false
	_game._pon_selectable.clear()


func _test_refresh_persistence() -> void:
	var before := _river_node(_owner_idx, 2)
	var before_id := before.get_instance_id() if before != null else 0
	_game._refresh_npc_areas()
	var after := _river_node(_owner_idx, 2)
	_assert(
		after != null
			and after.get_instance_id() != before_id
			and bool(after.get_meta("call_target_active", false))
			and after.get_node_or_null("CallTargetCommonCue") != null
			and after.get_node_or_null("CallTargetActionRing_pon") != null,
		"river rebuild remaps by metadata and preserves the active focus"
	)


func _test_taken_variant_and_non_river_fail_closed() -> void:
	_game._clear_call_target_highlight("test_taken")
	_latest_tile["is_taken"] = true
	_game._refresh_npc_areas()
	_game._capture_latest_river_discard_source(_owner_idx, _latest_tile)
	_game._activate_call_target_highlight(_owner_idx, _latest_tile, ["ron"])
	_assert(_game._call_target_focus.is_empty(), "taken latest tail is excluded instead of falling back to an older duplicate")
	_latest_tile.erase("is_taken")

	var wrong_variant := MahjongLogic.make_tile(FOCUS_TILE_ID, true)
	GameState.last_discarded_tile = _latest_tile
	_game._capture_latest_river_discard_source(_owner_idx, _latest_tile)
	_game._activate_call_target_highlight(_owner_idx, wrong_variant, ["pon"])
	_assert(_game._call_target_focus.is_empty(), "same id with a different variant cannot steal focus")

	for source_name: String in ["nukita", "chankan"]:
		_game._clear_call_target_highlight("test_non_river")
		_game._latest_river_discard_source = {
			"source": source_name,
			"owner_idx": _owner_idx,
			"discard_index": 2,
			"river_size": 3,
			"tile_id": FOCUS_TILE_ID,
			"tile_variant": "false:false:false",
		}
		_game._activate_call_target_highlight(_owner_idx, _latest_tile, ["ron"])
		_assert(_game._call_target_focus.is_empty(), "%s Ron fails closed with highlight0" % source_name)


func _test_runtime_clear() -> void:
	GameState.last_discard_player = _owner_idx
	GameState.last_discarded_tile = _latest_tile
	_game._capture_latest_river_discard_source(_owner_idx, _latest_tile)
	_game._activate_call_target_highlight(_owner_idx, _latest_tile, ["ron", "pon", "kan"])
	_game._clear_call_target_highlight("test_runtime_clear")
	_assert(
		_game._call_target_focus.is_empty()
			and _game._latest_river_discard_source.is_empty()
			and _game._call_target_pulse_tween == null,
		"runtime clear removes focus, source, and pulse"
	)
	for node in _game._river_tile_nodes.values():
		if is_instance_valid(node):
			_assert(_decoration_count(node as Control) == 0, "runtime clear removes all river decoration")
	for node in _game._tile_buttons:
		if is_instance_valid(node):
			_assert(_decoration_count(node as Control) == 0, "runtime clear removes all hand decoration")


func _test_clear_path_wiring() -> void:
	var source := FileAccess.get_file_as_string("res://game.gd")
	var expected := {
		"_on_game_started": "hand_start",
		"_on_turn_started": "next_turn",
		"_on_tile_discarded": "new_discard",
		"_on_tile_button_pressed": "execute_pon_choice",
		"_on_ron_pressed": "execute_ron",
		"_on_pon_pressed": "execute_pon",
		"_on_kan_pressed": "execute_minkan",
		"_on_skip_pressed": "skip_cancel",
		"_skip_naki_opportunity": "skip_auto",
		"_on_msg_ok_pressed": "next_hand",
		"_on_game_ended": "result",
		"_on_home_confirm_yes_pressed": "confirmed_home",
	}
	for function_name: String in expected:
		var block := _function_block(source, function_name)
		var call_text := '_clear_call_target_highlight("%s")' % str(expected[function_name])
		_assert(not block.is_empty() and call_text in block, "%s wires exact clear reason %s" % [function_name, expected[function_name]])


func _river_node(owner_idx: int, discard_index: int) -> Control:
	return _game._river_tile_nodes.get(_game._river_tile_key(owner_idx, discard_index)) as Control


func _hand_node(hand_index: int) -> Control:
	for node in _game._tile_buttons:
		if is_instance_valid(node) and int((node as Control).get_meta("hand_index", -1)) == hand_index:
			return node as Control
	return null


func _has_cue(node: Control, cue: String) -> bool:
	if node == null:
		return false
	for child: Node in node.get_children():
		if str(child.get_meta("call_cue", "")) == cue:
			return true
	return false


func _action_ring_count(node: Control) -> int:
	var count := 0
	for child: Node in node.get_children():
		if str(child.get_meta("call_cue", "")) in ["ron", "pon", "kan"]:
			count += 1
	return count


func _decoration_count(node: Control) -> int:
	var count := 0
	for child: Node in node.get_children():
		if bool(child.get_meta("call_target_decoration", false)):
			count += 1
	return count


func _has_existing_choice_dim(node: Control) -> bool:
	if node == null:
		return false
	for child: Node in node.get_children():
		if child is ColorRect and is_equal_approx((child as ColorRect).color.a, 0.6):
			return true
	return false


func _function_block(source: String, function_name: String) -> String:
	var start := source.find("func %s(" % function_name)
	if start < 0:
		return ""
	var finish := source.find("\nfunc ", start + 1)
	if finish < 0:
		finish = source.length()
	return source.substr(start, finish - start)


func _finish() -> void:
	_game._clear_call_target_highlight("test_finish")
	if _failed:
		get_tree().quit(1)
		return
	print("PASS call_target_highlight latest_exact1=1 duplicate_older0=1 taken0=1 metadata=1 white=1 rings3=1 pulse=1 same_river_dim=1 rotated_riichi=1 hand_pon=1 hand_minkan3=1 pon_choice_persist=1 refresh=1 clears=1 nonriver0=1")
	get_tree().quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
