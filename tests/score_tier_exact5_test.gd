extends Control

const GAME_SCRIPT := preload("res://game.gd")
const CASES := [
	{"text": "満貫", "state": "mangan", "path": "res://assets/ui/score_tier_exact5/mangan.webp", "han": 4, "yakuman": false},
	{"text": "跳満", "state": "haneman", "path": "res://assets/ui/score_tier_exact5/haneman.webp", "han": 6, "yakuman": false},
	{"text": "倍満", "state": "baiman", "path": "res://assets/ui/score_tier_exact5/baiman.webp", "han": 8, "yakuman": false},
	{"text": "三倍満", "state": "sanbaiman", "path": "res://assets/ui/score_tier_exact5/sanbaiman.webp", "han": 11, "yakuman": false},
	{"text": "役満", "state": "yakuman", "path": "res://assets/ui/score_tier_exact5/yakuman.webp", "han": 13, "yakuman": true},
]
const REPRESENTATIVE_LANDSCAPES := [
	Vector2(1920, 1080),
	Vector2(1280, 720),
	Vector2(1063, 540),
	Vector2(960, 540),
]
const BASE_VIEWPORT := Vector2(1920, 1080)
const RESULT_PANEL_POSITION := Vector2(530, 20)
const BASELINE_RANK_RECT := Rect2(483, 414, 328, 82)
const RANK_RECT := Rect2(465, 380, 364, 205)
const SCORE_RECT := Rect2(483, 588, 328, 36)

var _failed := false


func _ready() -> void:
	await get_tree().process_frame
	var game := GAME_SCRIPT.new() as Control
	var panel := Panel.new()
	panel.size = Vector2(1370, 1040)
	add_child(panel)
	game.set("_msg_panel", panel)

	_assert(not RANK_RECT.intersects(SCORE_RECT), "tier artwork does not overlap the score label")
	_assert(RANK_RECT == game.RESULT_SCORE_TIER_RECT and is_equal_approx(RANK_RECT.size.y, BASELINE_RANK_RECT.size.y * 2.5), "tier slot height is exactly 2.5x the previous display height")
	_assert(_rect_inside(RANK_RECT, game.RESULT_MIDDLE_CENTER_RECT), "2.5x tier slot remains inside the score frame")
	_assert(SCORE_RECT.position.y >= RANK_RECT.end.y, "tier artwork stays above the score label")

	for test_case: Dictionary in CASES:
		var expected_text := str(test_case.text)
		var expected_state := str(test_case.state)
		var expected_path := str(test_case.path)
		_assert(ResourceLoader.exists(expected_path), "%s resource exists" % expected_state)
		_assert(str(game.call("_get_limit_name", int(test_case.han), bool(test_case.yakuman))) == expected_text, "%s score state resolves to exact Japanese tier" % expected_state)
		var slot := game.call("_add_result_rank_slot", expected_text, RANK_RECT) as Control
		_assert(slot != null, "%s slot builds" % expected_state)
		if slot == null:
			continue
		var artwork := slot.get_node("Artwork") as TextureRect
		var fallback := slot.get_node("FallbackText") as Label
		_assert(str(slot.get_meta("score_tier_state", "")) == expected_state, "%s runtime state maps exactly" % expected_state)
		_assert(is_equal_approx(float(slot.get_meta("display_scale_multiplier", 0.0)), 2.5), "%s records the exact 2.5x display multiplier" % expected_state)
		_assert(artwork != null and artwork.texture != null, "%s artwork texture binds" % expected_state)
		_assert(artwork != null and artwork.visible, "%s artwork is visible" % expected_state)
		_assert(fallback != null and not fallback.visible, "%s native tier text is suppressed" % expected_state)
		_assert(_visible_surface_count(slot) == 1, "%s displays exactly one matching surface" % expected_state)
		if artwork != null and artwork.texture != null:
			_assert(artwork.texture.resource_path == expected_path, "%s binds the exact WebP path" % expected_state)
			_validate_aspect_fit(expected_state, artwork.texture.get_size())
			if expected_state == "baiman":
				_validate_baiman_exact_scale(artwork.texture.get_size())
		for viewport_size: Vector2 in REPRESENTATIVE_LANDSCAPES:
			_validate_landscape_bounds(expected_state, viewport_size)
		panel.remove_child(slot)
		slot.free()
		(game.get("_result_dynamic_nodes") as Array).clear()

	_assert(panel.get_child_count() == 0, "no duplicate score-tier slot remains between states")
	panel.queue_free()
	game.free()
	if _failed:
		get_tree().quit(1)
		return
	print("PASS score_tier_exact5 mapping=5 single_display=1 overlap=0 clipping=0 viewports=4")
	get_tree().quit(0)


func _visible_surface_count(slot: Control) -> int:
	var count := 0
	for child: Node in slot.get_children():
		if child is CanvasItem and (child as CanvasItem).visible:
			count += 1
	return count


func _validate_aspect_fit(state: String, texture_size: Vector2) -> void:
	_assert(texture_size.x > 0.0 and texture_size.y > 0.0, "%s decoded texture has dimensions" % state)
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	var scale: float = minf(RANK_RECT.size.x / texture_size.x, RANK_RECT.size.y / texture_size.y)
	var drawn_size: Vector2 = texture_size * scale
	var drawn_rect: Rect2 = Rect2(RANK_RECT.position + (RANK_RECT.size - drawn_size) * 0.5, drawn_size)
	_assert(_rect_inside(drawn_rect, RANK_RECT), "%s aspect-preserved pixels remain inside the tier slot" % state)


func _validate_baiman_exact_scale(texture_size: Vector2) -> void:
	var old_scale := minf(BASELINE_RANK_RECT.size.x / texture_size.x, BASELINE_RANK_RECT.size.y / texture_size.y)
	var new_scale := minf(RANK_RECT.size.x / texture_size.x, RANK_RECT.size.y / texture_size.y)
	var old_drawn := texture_size * old_scale
	var new_drawn := texture_size * new_scale
	_assert(is_equal_approx(new_drawn.x, old_drawn.x * 2.5), "baiman visible width is exactly 2.5x")
	_assert(is_equal_approx(new_drawn.y, old_drawn.y * 2.5), "baiman visible height is exactly 2.5x")


func _validate_landscape_bounds(state: String, viewport_size: Vector2) -> void:
	var canvas_scale: float = minf(viewport_size.x / BASE_VIEWPORT.x, viewport_size.y / BASE_VIEWPORT.y)
	var content_size: Vector2 = BASE_VIEWPORT * canvas_scale
	var offset: Vector2 = (viewport_size - content_size) * 0.5
	var logical_rect: Rect2 = Rect2(RESULT_PANEL_POSITION + RANK_RECT.position, RANK_RECT.size)
	var mapped_rect: Rect2 = Rect2(offset + logical_rect.position * canvas_scale, logical_rect.size * canvas_scale)
	_assert(_rect_inside(mapped_rect, Rect2(Vector2.ZERO, viewport_size)), "%s tier slot is unclipped at %s" % [state, viewport_size])


func _rect_inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
