extends Node

const SCREENSHOT_FOLDER_NAME := "3人麻雀ぱぱ"
const OUTPUT_SIZE := Vector2i(1920, 1080)

var _capture_in_progress: bool = false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12:
		get_viewport().set_input_as_handled()
		capture_screenshot()

func capture_screenshot() -> void:
	if _capture_in_progress:
		return
	_capture_in_progress = true
	await RenderingServer.frame_post_draw

	var image := get_viewport().get_texture().get_image()
	if image.is_empty():
		_capture_in_progress = false
		_show_notice("スクリーンショットの取得に失敗しました", true)
		return
	image = _crop_to_16_by_9(image)
	if image.get_size() != OUTPUT_SIZE:
		image.resize(OUTPUT_SIZE.x, OUTPUT_SIZE.y, Image.INTERPOLATE_LANCZOS)

	var directory_abs := _get_screenshot_directory()
	var mkdir_error := DirAccess.make_dir_recursive_absolute(directory_abs)
	if mkdir_error != OK:
		_capture_in_progress = false
		_show_notice("保存フォルダを作成できませんでした", true)
		return

	var now := Time.get_datetime_dict_from_system()
	var filename := "mapapa_%04d%02d%02d_%02d%02d%02d.png" % [
		now.year, now.month, now.day, now.hour, now.minute, now.second,
	]
	var save_path := directory_abs.path_join(filename)
	var duplicate_number := 2
	while FileAccess.file_exists(save_path):
		filename = "mapapa_%04d%02d%02d_%02d%02d%02d_%d.png" % [
			now.year, now.month, now.day, now.hour, now.minute, now.second, duplicate_number,
		]
		save_path = directory_abs.path_join(filename)
		duplicate_number += 1
	var save_error := image.save_png(save_path)
	_capture_in_progress = false
	if save_error != OK:
		_show_notice("スクリーンショットを保存できませんでした", true)
		return
	print("スクリーンショット保存: ", save_path)
	_show_notice("ピクチャー / 3人麻雀ぱぱ に保存しました：" + filename)

func _get_screenshot_directory() -> String:
	var pictures_dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pictures_dir.is_empty():
		pictures_dir = OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	return pictures_dir.path_join(SCREENSHOT_FOLDER_NAME)

func _crop_to_16_by_9(image: Image) -> Image:
	var size := image.get_size()
	if size.x <= 0 or size.y <= 0:
		return image
	var target_aspect := 16.0 / 9.0
	var current_aspect := float(size.x) / float(size.y)
	if is_equal_approx(current_aspect, target_aspect):
		return image
	var crop_rect: Rect2i
	if current_aspect > target_aspect:
		var crop_width := int(round(size.y * target_aspect))
		crop_rect = Rect2i((size.x - crop_width) / 2, 0, crop_width, size.y)
	else:
		var crop_height := int(round(size.x / target_aspect))
		crop_rect = Rect2i(0, (size.y - crop_height) / 2, size.x, crop_height)
	return image.get_region(crop_rect)

func _show_notice(message: String, is_error: bool = false) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1000
	get_tree().root.add_child(layer)
	var panel := ColorRect.new()
	panel.position = Vector2(560, 28)
	panel.size = Vector2(800, 64)
	panel.color = Color(0.45, 0.08, 0.08, 0.94) if is_error else Color(0.04, 0.20, 0.12, 0.94)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	var label := Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.text = message
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	await get_tree().create_timer(2.0).timeout
	if is_instance_valid(layer):
		layer.queue_free()
