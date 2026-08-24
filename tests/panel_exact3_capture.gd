extends Control

const GAME_SCRIPT := preload("res://game.gd")

@export_enum("result", "draw", "home") var surface := "result"

func _ready() -> void:
	var game := GAME_SCRIPT.new()
	add_child(game)
	await get_tree().process_frame
	match surface:
		"draw":
			game._set_msg_panel_rect(game.DRAW_RESULT_PANEL_RECT)
			game._msg_panel.visible = true
			game._add_optional_background_slot(game._msg_panel, "DrawResultBackgroundArtworkSlot")
		"home":
			game._home_confirm_popup.visible = true
		_:
			game._prepare_win_result_panel({"match_will_end": false})
			game._msg_ok.visible = true
			game._btn_table_view.visible = true
			# Capture the preserved result-local wall rather than the table wall.
			GameState.dora_indicators = [MahjongLogic.make_tile(45)]
			GameState.rinshan = [MahjongLogic.make_tile(11), MahjongLogic.make_tile(12), MahjongLogic.make_tile(13), MahjongLogic.make_tile(14)]
			game._add_result_wanpai(0)
			var sample_hand: Array = []
			for tile_id in [11, 12, 13, 21, 22, 23, 31, 32, 33, 41, 42, 43, 45, 45]:
				sample_hand.append(MahjongLogic.make_tile(tile_id))
			game._add_result_hand(sample_hand)
			var yaku_flow := game._add_result_yaku_list([
				{"name": "立直", "han": 1}, {"name": "一発", "han": 1},
				{"name": "門前清自摸和", "han": 1}, {"name": "平和", "han": 1},
				{"name": "一盃口", "han": 1}, {"name": "ドラ", "han": 2},
				{"name": "赤ドラ", "han": 1}, {"name": "裏ドラ", "han": 1},
			])
			await game._reveal_result_yaku_rows(yaku_flow)
			game._add_result_label("8飜", Vector2(483, 342), Vector2(328, 36), 28, Color(1.0, 0.94, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
			game._add_result_rank_slot("倍満", game.RESULT_SCORE_TIER_RECT)
			game._add_result_label("16000点", Vector2(483, 588), Vector2(328, 36), 34, Color(1.0, 0.96, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
			game._add_result_label("チップ 6枚", game.RESULT_BOTTOM_LEFT_RECT.position + Vector2(24, 42), Vector2(300, 42), game.RESULT_CHIP_FONT_SIZE, Color(0.86, 1.0, 0.88))
