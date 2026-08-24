extends Node

const GAME_SCRIPT := preload("res://game.gd")
const TOP_FORBIDDEN_TEXT := ["あなた", "東家", "南家", "西家", "ツモ", "ロン"]

var _failed := false

func _ready() -> void:
	var game := GAME_SCRIPT.new() as Control
	add_child(game)
	await get_tree().process_frame
	game._prepare_win_result_panel({"match_will_end": false})
	var hand: Array = []
	for tile_id in [11, 12, 13, 21, 22, 23, 31, 32, 33, 41, 42, 43, 45, 45]:
		hand.append(MahjongLogic.make_tile(tile_id))
	game._add_result_top_content({"winning_display_tiles": hand, "winning_display_melds": []}, {"hand": hand}, 0)
	_validate_top_text_absent(game)
	_validate_hand_geometry(game)
	# Includes the longest real yaku-name candidates from MahjongLogic in both columns.
	var yaku: Array = [
		{"name": "門前清自摸和", "han": 1}, {"name": "オープン立直", "han": 2},
		{"name": "12枚七対子", "han": 2}, {"name": "ホンロウトウ", "han": 2},
		{"name": "ダブルリーチ", "han": 2}, {"name": "萬子混一色", "han": 13},
		{"name": "門前清自摸和", "han": 1}, {"name": "オープン立直", "han": 2},
		{"name": "12枚七対子", "han": 2}, {"name": "ホンロウトウ", "han": 2},
		{"name": "ダブルリーチ", "han": 2}, {"name": "九蓮宝燈", "han": 13},
	]
	game._add_result_yaku_list(yaku)
	_validate_yaku_flow(game, yaku.size())
	var tier := game._add_result_rank_slot("倍満", game.RESULT_SCORE_TIER_RECT) as Control
	_assert(tier != null and tier.size.y == game.RESULT_SCORE_TIER_BASE_HEIGHT * game.RESULT_SCORE_TIER_SCALE, "score tier is exact 2.5x baseline height")
	_assert(_inside(Rect2(tier.position, tier.size), game.RESULT_MIDDLE_CENTER_RECT), "score tier remains inside score frame")
	_validate_major_sections(game)
	if _failed:
		get_tree().quit(1)
		return
	print("PASS result_panel_owner_corrections top_text0=1 hand_max_left=1 tier_2_5x=1 yaku_font_chip_equal=1 two_column=1 dynamic_gap_16_24=1 scrollbar0=1 containment=1 overlap0=1")
	get_tree().quit(0)

func _validate_top_text_absent(game: Control) -> void:
	for node: Node in game._result_dynamic_nodes:
		if node is Label:
			var label := node as Label
			if Rect2(label.position, label.size).intersects(game.RESULT_TOP_RECT):
				for forbidden: String in TOP_FORBIDDEN_TEXT:
					_assert(not label.text.contains(forbidden), "top frame omits " + forbidden)

func _validate_hand_geometry(game: Control) -> void:
	var tiles: Array[TextureRect] = []
	for node: Node in game._result_dynamic_nodes:
		if node is TextureRect and bool(node.get_meta("result_hand_tile", false)):
			tiles.append(node as TextureRect)
	_assert(tiles.size() == 14, "all fourteen hand tiles render")
	if tiles.size() != 14:
		return
	tiles.sort_custom(func(a: TextureRect, b: TextureRect) -> bool: return int(a.get_meta("source_index")) < int(b.get_meta("source_index")))
	_assert(tiles[0].position.x == game.RESULT_HAND_INNER_RECT.position.x, "hand uses the minimal 8px frame margin and is left aligned")
	for tile: TextureRect in tiles:
		_assert(_inside(Rect2(tile.position, tile.size), game.RESULT_TOP_RECT), "every hand tile remains inside the top frame")
	var normal_gap: float = tiles[1].position.x - (tiles[0].position.x + tiles[0].size.x)
	var winning_gap: float = tiles[-1].position.x - (tiles[-2].position.x + tiles[-2].size.x)
	_assert(is_equal_approx(normal_gap, game.RESULT_HAND_TILE_GAP), "normal tile order gap is preserved")
	_assert(is_equal_approx(winning_gap, game.RESULT_HAND_TILE_GAP + game.RESULT_WINNING_TILE_GAP), "winning tile remains distinctly separated")
	_assert(bool(tiles[-1].get_meta("winning_tile", false)) and tiles[-1].name == "ResultWinningTile", "last ordered tile is marked as the winning tile")
	var enlarged_width := tiles[0].size.x + 1.0
	var enlarged_total: float = enlarged_width * float(tiles.size()) + game.RESULT_HAND_TILE_GAP * float(tiles.size() - 1) + game.RESULT_WINNING_TILE_GAP
	_assert(enlarged_total > game.RESULT_HAND_INNER_RECT.size.x, "hand tiles are horizontally maximal within the frame")

func _validate_yaku_flow(game: Control, expected_count: int) -> void:
	var flow := game._msg_panel.get_node("ResultYakuTwoColumnFlow") as Control
	_assert(flow != null and Rect2(flow.position, flow.size) == game.RESULT_YAKU_CONTENT_RECT, "yaku flow uses the exact role frame content rect")
	_assert(_count_type(game._msg_panel, "ScrollContainer") == 0 and _count_type(game._msg_panel, "ScrollBar") == 0, "result role list creates no scroll UI or scrollbar")
	if flow == null:
		return
	_assert(flow.get_child_count() == expected_count, "every yaku remains displayed")
	var previous_index := -1
	var previous_column := 0
	var left_drawn_right: float = 0.0
	var right_drawn_left: float = flow.size.x
	var rects: Array[Rect2] = []
	for child: Node in flow.get_children():
		var row := child as Label
		_assert(row != null and row.get_theme_font_size("font_size") == game.RESULT_CHIP_FONT_SIZE and row.get_theme_font_size("font_size") == game.RESULT_YAKU_FONT_SIZE, "yaku font exactly equals chip font")
		if row == null:
			continue
		var source_index := int(row.get_meta("source_index", -1))
		var column := int(row.get_meta("flow_column", -1))
		_assert(source_index == previous_index + 1, "yaku source order remains exact")
		_assert(column >= previous_column, "flow fills left column before right column")
		previous_index = source_index
		previous_column = column
		var visual_rect := Rect2(row.position, row.size * row.scale)
		_assert(_inside(visual_rect, Rect2(Vector2.ZERO, flow.size)), "yaku row remains unclipped inside flow")
		for prior: Rect2 in rects:
			_assert(not visual_rect.intersects(prior), "yaku rows do not overlap")
		if column == 0:
			left_drawn_right = maxf(left_drawn_right, visual_rect.end.x)
		else:
			right_drawn_left = minf(right_drawn_left, visual_rect.position.x)
		rects.append(visual_rect)
	var measured_gap: float = right_drawn_left - left_drawn_right
	_assert(measured_gap >= game.RESULT_YAKU_COLUMN_GAP_MIN, "longest real yaku names retain at least the 16px visual column gap")
	_assert(measured_gap <= game.RESULT_YAKU_COLUMN_GAP_TARGET, "dynamic columns remove excessive inter-column whitespace")
	_assert(is_equal_approx(measured_gap, float(flow.get_meta("column_gap"))), "right column begins at the actual left-column maximum plus the chosen gap")
	_assert(is_equal_approx(left_drawn_right, float(flow.get_meta("left_column_drawn_width"))), "left column allocates only its actual maximum drawn text width")
	_assert(is_equal_approx(right_drawn_left, float(flow.get_meta("right_column_x"))), "right-column origin follows the measured left text edge")

func _validate_major_sections(game: Control) -> void:
	var sections := [game.RESULT_TOP_RECT, game.RESULT_MIDDLE_LEFT_RECT, game.RESULT_MIDDLE_CENTER_RECT, game.RESULT_MIDDLE_RIGHT_RECT, game.RESULT_BOTTOM_LEFT_RECT, game.RESULT_BOTTOM_RIGHT_RECT]
	for section: Rect2 in sections:
		_assert(_inside(section, Rect2(Vector2.ZERO, game._msg_panel.size)), "every result section remains inside 1370x1040 panel")
	for i in range(sections.size()):
		for j in range(i + 1, sections.size()):
			_assert(not sections[i].intersects(sections[j]), "result sections do not overlap")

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
