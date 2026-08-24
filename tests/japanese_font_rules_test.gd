extends Control

const MENU_SCRIPT := preload("res://menu.gd")
const GAME_SCRIPT := preload("res://game.gd")
const RULE_BOOK := preload("res://rule_book_data.gd")
const THEME_PATH := "res://assets/fonts/sanmapapa_japanese_theme.tres"
const JAPANESE_FONT_PATH := "res://assets/fonts/noto_sans_jp/NotoSansJP-Regular.otf"
const SYMBOL_FONT_PATH := "res://assets/fonts/noto_sans_symbols2/NotoSansSymbols2-Regular.ttf"
const JAPANESE_LICENSE_PATH := "res://assets/fonts/noto_sans_jp/OFL.txt"
const SYMBOL_LICENSE_PATH := "res://assets/fonts/noto_sans_symbols2/OFL.txt"
const FONT_PROVENANCE_PATH := "res://assets/fonts/FONT_PROVENANCE.md"

@export var capture_only := false

var _failed := false
var _builders: Array[Control] = []
var _runtime_font: Font


func _ready() -> void:
	await get_tree().process_frame
	_validate_project_theme()
	if capture_only:
		await _validate_rules_surface("menu", MENU_SCRIPT, true)
		if _failed:
			get_tree().quit(1)
			return
		print("PASS japanese_font_rules_capture")
		return
	await _validate_rules_surface("menu", MENU_SCRIPT, false)
	await _validate_rules_surface("game", GAME_SCRIPT, false)
	if _failed:
		get_tree().quit(1)
		return
	print("PASS japanese_font_rules_test window=%s viewport=%s" % [get_window().size, get_viewport_rect().size])
	get_tree().quit(0)


func _validate_project_theme() -> void:
	_assert(str(ProjectSettings.get_setting("gui/theme/custom", "")) == THEME_PATH, "project-wide theme points to bundled Japanese theme")
	_assert(ResourceLoader.exists(THEME_PATH), "project-wide theme resource exists")
	_assert(ResourceLoader.exists(JAPANESE_FONT_PATH), "bundled Japanese font resource exists")
	_assert(ResourceLoader.exists(SYMBOL_FONT_PATH), "bundled symbol fallback resource exists")
	_assert(FileAccess.file_exists(JAPANESE_LICENSE_PATH), "Japanese font OFL accompanies the bundled font")
	_assert(FileAccess.file_exists(SYMBOL_LICENSE_PATH), "symbol font OFL accompanies the bundled font")
	_assert(FileAccess.file_exists(FONT_PROVENANCE_PATH), "font provenance accompanies the bundled fonts")
	var project_theme := load(THEME_PATH) as Theme
	_assert(project_theme != null, "project-wide theme loads")
	if project_theme == null:
		return
	_runtime_font = project_theme.default_font
	_assert(_runtime_font is FontVariation, "project-wide default font is the explicit bundled-font variation")
	if not (_runtime_font is FontVariation):
		return
	var variation := _runtime_font as FontVariation
	var japanese_font := variation.base_font as FontFile
	_assert(japanese_font != null and japanese_font.resource_path == JAPANESE_FONT_PATH, "Japanese font is the primary bundled face")
	_assert(variation.fallbacks.size() == 1, "runtime font has one explicit bundled fallback")
	var symbol_font := variation.fallbacks[0] as FontFile if variation.fallbacks.size() == 1 else null
	_assert(symbol_font != null and symbol_font.resource_path == SYMBOL_FONT_PATH, "symbol fallback is the bundled Symbols 2 face")
	if japanese_font != null:
		_assert(not japanese_font.allow_system_fallback, "Japanese font does not use system fallback")
	if symbol_font != null:
		_assert(not symbol_font.allow_system_fallback, "symbol font does not use system fallback")
	_assert(_runtime_font.has_char(0x30EB), "runtime font contains Japanese katakana")
	_assert(_runtime_font.has_char(0x1F50D), "runtime font explicitly covers the code-native magnifying-glass symbol")


func _validate_rules_surface(scope: String, script_resource: Script, keep_for_capture: bool) -> void:
	var builder := script_resource.new() as Control
	_builders.append(builder)
	var panel := builder.call("_build_rules_popup") as Panel
	_assert(panel != null, "%s rules panel builds" % scope)
	if panel == null:
		return
	add_child(panel)
	await get_tree().process_frame
	_assert(panel.position == Vector2(250, 90), "%s rules panel keeps its logical position" % scope)
	_assert(panel.size == Vector2(1420, 900), "%s rules panel keeps its logical size" % scope)
	_assert(panel.position.x >= 0.0 and panel.position.y >= 0.0 and panel.position.x + panel.size.x <= 1920.0 and panel.position.y + panel.size.y <= 1080.0, "%s rules panel remains inside the 1920x1080 logical viewport" % scope)

	var title := _find_text_control(panel, "ルール表") as Label
	var close_button := _find_text_control(panel, "閉じる") as Button
	_assert(title != null, "%s rules title exists" % scope)
	_assert(close_button != null, "%s close button exists" % scope)
	_validate_text_control(scope + "/title", title)
	_validate_text_control(scope + "/close", close_button)
	if title != null:
		var title_min := title.get_combined_minimum_size()
		_assert(title.position.x + title_min.x <= panel.size.x and title.position.y + title_min.y <= panel.size.y, "%s title metrics remain inside the panel" % scope)
	if close_button != null:
		_assert(_rect_inside(close_button.get_rect(), Rect2(Vector2.ZERO, panel.size)), "%s close button remains inside the panel" % scope)
		_assert(_minimum_fits(close_button), "%s close text is not clipped" % scope)

	var tabs: Array = RULE_BOOK.tabs()
	var previous_rect := Rect2()
	for index in range(tabs.size()):
		var tab_title := str(tabs[index].get("title", ""))
		var tab_button := _find_text_control(panel, tab_title) as Button
		_assert(tab_button != null, "%s tab %d exists" % [scope, index])
		_validate_text_control("%s/tab%d" % [scope, index], tab_button)
		if tab_button != null:
			var rect := tab_button.get_rect()
			_assert(_rect_inside(rect, Rect2(Vector2.ZERO, panel.size)), "%s tab %d remains inside the panel" % [scope, index])
			_assert(_minimum_fits(tab_button), "%s tab %d text is not clipped" % [scope, index])
			if index > 0:
				_assert(not previous_rect.intersects(rect), "%s adjacent tabs %d/%d do not overlap" % [scope, index - 1, index])
			previous_rect = rect

	var body := builder.get("_rules_body_label") as Label
	_assert(body != null, "%s rules body label exists" % scope)
	if body != null:
		_validate_text_control(scope + "/body", body)
		_assert(body.size.x == 1290.0 and body.size.y >= 1200.0, "%s rules body preserves the scrollable text extent" % scope)
		for index in range(tabs.size()):
			builder.call("_select_rule_tab", index)
			await get_tree().process_frame
			var expected_body := str(tabs[index].get("body", ""))
			_assert(body.text == expected_body, "%s tab %d body content is unchanged" % [scope, index])
			_assert_text_supported("%s/body%d" % [scope, index], body.text, _runtime_font)
			_assert(body.get_visible_line_count() == body.get_line_count(), "%s tab %d body has no internal label clipping" % [scope, index])

	if not keep_for_capture:
		panel.queue_free()
		await get_tree().process_frame
		_builders.erase(builder)
		builder.free()


func _validate_text_control(scope: String, control: Control) -> void:
	if control == null or _runtime_font == null:
		return
	var resolved := control.get_theme_font("font")
	_assert(resolved == _runtime_font, "%s inherits the single project-wide bundled font" % scope)
	var text: String = ""
	if control is Label:
		text = (control as Label).text
	elif control is Button:
		text = (control as Button).text
	_assert_text_supported(scope, text, resolved)


func _assert_text_supported(scope: String, text: String, font: Font) -> void:
	if font == null:
		_assert(false, "%s has no resolved font" % scope)
		return
	for index in range(text.length()):
		var codepoint := text.unicode_at(index)
		if codepoint > 0x7F:
			_assert(font.has_char(codepoint), "%s missing U+%04X" % [scope, codepoint])


func _find_text_control(root: Node, expected: String) -> Control:
	if (root is Label or root is Button) and root.text == expected:
		return root as Control
	for child in root.get_children():
		var found := _find_text_control(child, expected)
		if found != null:
			return found
	return null


func _minimum_fits(control: Control) -> bool:
	var minimum := control.get_combined_minimum_size()
	return minimum.x <= control.size.x + 0.5 and minimum.y <= control.size.y + 0.5


func _rect_inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
