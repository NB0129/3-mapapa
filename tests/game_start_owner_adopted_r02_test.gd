extends Node

const MENU_SCRIPT := preload("res://menu.gd")
const WEBP_PATH := "res://assets/ui/game_start_owner_adopted_r02/game_start_r02_owner_adopted_as_is.webp"
const SOURCE_BYTES := 1409205
const SOURCE_SHA256 := "46288B1875EE5A929C3C00C910F28637202FB37F48619E6E8383E7D75758CD89"
const WEBP_BYTES := 1014988
const WEBP_SHA256 := "DDCA5DFBC170E23BE1AD7516B1116BA1211AC71D7AB1903C6B4E4678DAF62932"
const DECODED_RGBA_SHA256 := "D552689A90928CACC206230D8B6A0FC856F052F6A202068EF65CEFF8B3DC11A0"
const SOURCE_DIMENSIONS := Vector2i(1983, 793)

var _failed := false

func _ready() -> void:
	_assert(SOURCE_BYTES > 0 and SOURCE_SHA256.length() == 64, "source adoption receipt metadata remains recorded")
	_validate_exact_tuple(ProjectSettings.globalize_path(WEBP_PATH), WEBP_BYTES, WEBP_SHA256, "runtime WebP")
	var webp := Image.load_from_file(ProjectSettings.globalize_path(WEBP_PATH))
	_assert(webp != null and not webp.is_empty(), "runtime WebP decodes")
	if webp != null and not webp.is_empty():
		webp.convert(Image.FORMAT_RGBA8)
		_assert(webp.get_size() == SOURCE_DIMENSIONS, "runtime dimensions match the adopted source receipt")
		_assert(_sha256(webp.get_data()) == DECODED_RGBA_SHA256, "runtime decoded RGBA hash matches the adoption receipt")
	var menu := MENU_SCRIPT.new()
	menu._seat_npcs = {"bottom": "kuma_def", "right": "kuma_hiyake", "top": ""}
	menu._empty_seat = "top"
	var panel: Control = menu._build_member_select_panel()
	var zone := panel.get_node("MemberStartZoneAssetSlot") as Control
	var button := panel.get_node("MemberStartZoneAssetSlot/GameStartExistingRuntimeImage") as Button
	_assert(button != null and button.icon is AtlasTexture and (button.icon as AtlasTexture).atlas.resource_path == WEBP_PATH, "existing Game Start button binds the adopted R02 WebP")
	if button != null and zone != null and button.icon != null:
		var expected_width: float = zone.size.x - MENU_SCRIPT.MEMBER_GAME_START_HORIZONTAL_MARGIN * 2.0
		var button_rect := Rect2(button.position, button.size)
		var back := zone.get_node("MemberSelectBackButton") as Button
		_assert(is_equal_approx(button.size.x, expected_width) and is_equal_approx(button.position.x, MENU_SCRIPT.MEMBER_GAME_START_HORIZONTAL_MARGIN), "Game Start uses maximum fourth-column width with exact 24px side margins")
		_assert(is_equal_approx(button.size.x / button.size.y, button.icon.get_size().aspect()), "Game Start preserves its owner-adopted visible-art aspect ratio")
		_assert(_inside(button_rect, Rect2(Vector2.ZERO, zone.size)), "Game Start remains contained in the fourth column")
		_assert(back != null and not button_rect.intersects(Rect2(back.position, back.size)), "enlarged Game Start does not overlap Back")
	_assert(_connection_count(button, "_on_match_start_pressed") == 1, "existing Game Start callback remains connected exactly once")
	if _failed:
		get_tree().quit(1)
		return
	print("PASS game_start_owner_adopted_r02 source_receipt_metadata=1 runtime_tuple=1 runtime_decoded_rgba_receipt_match=1 bind=1 max_width=1 aspect=1 containment=1 overlap0=1 callback=1")
	get_tree().quit(0)

func _validate_exact_tuple(path: String, expected_bytes: int, expected_hash: String, label: String) -> void:
	_assert(FileAccess.file_exists(path), label + " exists")
	if not FileAccess.file_exists(path):
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	_assert(bytes.size() == expected_bytes, label + " byte count matches")
	_assert(_sha256(bytes) == expected_hash, label + " SHA-256 matches")

func _sha256(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode().to_upper()

func _connection_count(button: Button, method_name: String) -> int:
	if button == null:
		return 0
	var count := 0
	for connection: Dictionary in button.pressed.get_connections():
		var callable: Callable = connection.get("callable", Callable())
		if callable.get_method() == method_name:
			count += 1
	return count

func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
