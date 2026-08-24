extends Node

const GAME_SCRIPT := preload("res://game.gd")
const WEBP_PATH := "res://assets/ui/gameplay_back_owner_adopted_r01/gameplay_back_button_owner_adopted_r01.webp"
const WEBP_BYTES := 1112016
const WEBP_SHA256 := "E20A372D0C421D247895F95435AF7F671FB40C8F29DE1D4C9AACA94A5DB02850"
const RGBA_SHA256 := "B91B25D5E5421A58BAF96177D1E75B1E54322C722FAA8B31BEAF9E9403EAA5BA"
const BUTTON_RECT := Rect2(1096, 766, 800, 290)
const OLD_BUTTON_SIZE := Vector2(160, 58)
const SCREEN_RECT := Rect2(0, 0, 1920, 1080)
const TOP_RIGHT_ICON_AREA := Rect2(1484, 0, 436, 142)
var failed := false

func _ready() -> void:
	var path := ProjectSettings.globalize_path(WEBP_PATH)
	check(FileAccess.file_exists(path), "runtime WebP exists")
	var bytes := FileAccess.get_file_as_bytes(path)
	check(bytes.size() == WEBP_BYTES and sha(bytes) == WEBP_SHA256, "runtime tuple")
	var image := Image.load_from_file(path)
	check(image != null and not image.is_empty(), "runtime decode")
	if image != null and not image.is_empty():
		image.convert(Image.FORMAT_RGBA8)
		check(image.get_size() == Vector2i(2056, 765), "dimensions")
		check(sha(image.get_data()) == RGBA_SHA256, "decoded RGBA")
	var game := GAME_SCRIPT.new() as Control
	add_child(game)
	await get_tree().process_frame
	var button := game._btn_result_back as Button
	var art := button.get_node_or_null("GameplayBackOwnerAdoptedR01Artwork") as TextureRect if button != null else null
	check(button != null, "Back exists")
	if button != null:
		check(Rect2(button.position, button.size) == BUTTON_RECT, "hitbox")
		check(BUTTON_RECT.end == Vector2(1896, 1056), "right-bottom margin 24")
		check(rect_inside(BUTTON_RECT, SCREEN_RECT), "screen containment")
		check(not BUTTON_RECT.intersects(TOP_RIGHT_ICON_AREA), "top-right icon overlap zero")
		check(button.text.is_empty() and button.icon == null, "duplicate text/icon zero")
		check(connection_count(button) == 1, "callback exact1")
	check(art != null and art.texture != null, "art bound")
	if art != null and art.texture != null:
		check(art.texture.resource_path == WEBP_PATH, "exact bind")
		check(not (art.texture is AtlasTexture), "crop zero")
		check(art.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "aspect contain")
		check(art.mouse_filter == Control.MOUSE_FILTER_IGNORE, "input passthrough")
		check(art.size == BUTTON_RECT.size, "art rect follows enlarged hitbox")
		var texture_size := art.texture.get_size()
		var old_drawn_size := contained_drawn_size(texture_size, OLD_BUTTON_SIZE)
		var new_drawn_size := contained_drawn_size(texture_size, BUTTON_RECT.size)
		check(new_drawn_size.is_equal_approx(old_drawn_size * 5.0), "visual drawn bbox is 5x old size")
	if button != null:
		game._on_table_view_pressed()
		check(button.visible, "table view shows Back")
		button.pressed.emit()
		check(not button.visible and game._msg_panel.visible and game._win_overlay.visible, "Back callback")
	game.queue_free()
	if failed:
		get_tree().quit(1)
	else:
		print("PASS gameplay_back_owner_adopted_r01 tuple=1 rgba=1 bind=1 callback=1")
		get_tree().quit(0)

func connection_count(button: Button) -> int:
	var count := 0
	for c: Dictionary in button.pressed.get_connections():
		var target: Callable = c.get("callable", Callable())
		if target.get_method() == "_on_result_back_pressed":
			count += 1
	return count

func contained_drawn_size(texture_size: Vector2, target_size: Vector2) -> Vector2:
	var scale := minf(target_size.x / texture_size.x, target_size.y / texture_size.y)
	return texture_size * scale

func rect_inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y

func sha(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode().to_upper()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)
