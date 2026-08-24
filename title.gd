extends Control

const PRIVACY_POLICY_URL := "https://rotenkogames.com/privacy"
const BACK_INPUT_DEBOUNCE_MSEC := 250
const TITLE_CREDITS_TEXT := "クレジット"
const TITLE_CREDITS_RECT := Rect2(1490, 903, 220, 64)
const TITLE_CREDITS_FONT_SIZE := 26

var credits_popup: Control
var _last_back_input_msec: int = -BACK_INPUT_DEBOUNCE_MSEC


func _ready() -> void:
	get_window().go_back_requested.connect(_on_system_back_requested)
	_build_ui()
	AudioManager.play_bgm("bgm_title.ogg")


func _unhandled_input(event: InputEvent) -> void:
	if not _consume_back_input(event):
		return
	_handle_back_navigation()


func _on_system_back_requested() -> void:
	if _accept_back_request():
		_handle_back_navigation()


func _handle_back_navigation() -> void:
	if credits_popup.visible:
		credits_popup.hide()
	elif OS.get_name() != "iOS":
		get_tree().quit()


func _consume_back_input(event: InputEvent) -> bool:
	var is_back := event.is_action_pressed("ui_cancel")
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return false
		is_back = is_back or event.keycode == KEY_BACK or event.keycode == KEY_ESCAPE
	if not is_back:
		return false
	get_viewport().set_input_as_handled()
	return _accept_back_request()


func _accept_back_request() -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_back_input_msec < BACK_INPUT_DEBOUNCE_MSEC:
		return false
	_last_back_input_msec = now
	return true


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := TextureRect.new()
	bg.position = Vector2.ZERO
	bg.size = Vector2(1920, 1080)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture = load("res://assets/bg/bg_title_new.png")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var start_button := _make_image_button(
		"res://assets/ui/menu_buttons/menu_title_game_start.webp", Rect2(610, 760, 700, 265)
	)
	start_button.pressed.connect(func(): get_tree().change_scene_to_file("res://Menu.tscn"))
	add_child(start_button)

	var credits_button := _make_title_credits_button()
	credits_button.pressed.connect(_show_credits_popup)
	add_child(credits_button)

	credits_popup = _build_credits_popup()
	add_child(credits_popup)


func _make_image_button(texture_path: String, rect: Rect2) -> TextureButton:
	var button := TextureButton.new()
	button.position = rect.position
	button.size = rect.size
	button.texture_normal = load(texture_path)
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.focus_mode = Control.FOCUS_NONE
	button.button_down.connect(func():
		button.modulate = Color(0.86, 0.86, 0.86)
		button.position = rect.position + Vector2(0, 5)
	)
	button.button_up.connect(func():
		button.modulate = Color.WHITE
		button.position = rect.position
	)
	return button


func _make_title_credits_button() -> Button:
	var button := Button.new()
	button.name = "CreditsTextButton"
	button.text = TITLE_CREDITS_TEXT
	button.position = TITLE_CREDITS_RECT.position
	button.size = TITLE_CREDITS_RECT.size
	button.focus_mode = Control.FOCUS_NONE
	button.flat = true
	button.add_theme_font_size_override("font_size", TITLE_CREDITS_FONT_SIZE)
	button.add_theme_color_override("font_color", Color("f4ead0"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color("d8ccb0"))
	button.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.80))
	button.add_theme_constant_override("outline_size", 3)
	_add_hand_drawn_credit_frame(button)
	return button


func _add_hand_drawn_credit_frame(button: Button) -> void:
	var fill := Polygon2D.new()
	fill.name = "CreditsFrameFill"
	fill.color = Color("1d4468")
	fill.polygon = PackedVector2Array([
		Vector2(12, 11), Vector2(207, 10),
		Vector2(209, 53), Vector2(12, 54),
	])
	fill.show_behind_parent = true
	button.add_child(fill)

	var outer := Line2D.new()
	outer.name = "CreditsFrameOuter"
	outer.width = 1.5
	outer.default_color = Color(0.96, 0.88, 0.72, 0.78)
	outer.antialiased = true
	outer.points = PackedVector2Array([
		Vector2(10, 9), Vector2(210, 8), Vector2(211, 55),
		Vector2(9, 56), Vector2(10, 9),
	])
	button.add_child(outer)

	var inner := Line2D.new()
	inner.name = "CreditsFrameInner"
	inner.width = 1.0
	inner.default_color = Color(1.0, 0.96, 0.86, 0.42)
	inner.antialiased = true
	inner.points = PackedVector2Array([
		Vector2(12, 11), Vector2(207, 10), Vector2(209, 53),
		Vector2(12, 54), Vector2(12, 11),
	])
	button.add_child(inner)


func _build_credits_popup() -> Control:
	var overlay := _make_overlay()
	var panel := _make_panel(Rect2(180, 70, 1560, 940))
	overlay.add_child(panel)

	var title := _make_label("クレジット", Rect2(70, 32, 1420, 75), 52, HORIZONTAL_ALIGNMENT_CENTER)
	panel.add_child(title)

	var credits := RichTextLabel.new()
	credits.position = Vector2(110, 125)
	credits.size = Vector2(1340, 650)
	credits.bbcode_enabled = true
	credits.fit_content = false
	credits.scroll_active = true
	credits.selection_enabled = false
	credits.add_theme_font_size_override("normal_font_size", 25)
	credits.add_theme_font_size_override("bold_font_size", 29)
	credits.add_theme_color_override("default_color", Color("352f2d"))
	credits.text = _credits_text()
	panel.add_child(credits)
	_enable_drag_scroll(credits)

	var privacy_link := _make_text_button(
		"プライバシーポリシーを見る", Rect2(470, 805, 620, 80), Color("10a7b7"), 28
	)
	privacy_link.pressed.connect(func(): OS.shell_open(PRIVACY_POLICY_URL))
	panel.add_child(privacy_link)

	var close_button := _make_text_button("戻る", Rect2(1325, 35, 165, 68), Color("d54a6d"), 28)
	close_button.pressed.connect(overlay.hide)
	panel.add_child(close_button)
	return overlay


func _enable_drag_scroll(content: RichTextLabel) -> void:
	var scroll_bar: VScrollBar = content.get_v_scroll_bar()
	content.set_meta("touch_drag_active", false)
	content.gui_input.connect(func(event: InputEvent) -> void:
		var drag_y := 0.0
		if event is InputEventScreenTouch:
			content.set_meta("touch_drag_active", event.pressed)
		elif event is InputEventScreenDrag:
			content.set_meta("touch_drag_active", true)
			drag_y = event.relative.y
		elif event is InputEventMouseMotion:
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT and not content.get_meta("touch_drag_active", false):
				drag_y = event.relative.y
		if not is_zero_approx(drag_y):
			scroll_bar.value -= drag_y
			content.accept_event()
	)


func _credits_text() -> String:
	return """[center][b]企画・ゲームデザイン・制作・運営[/b]
狼天紅ゲームズ

[b]店舗協力・店舗素材提供[/b]
3人麻雀ぱぱ様

[b]コーディング[/b]
OpenAI Codex / Anthropic Claude Code

[b]ゲームエンジン[/b]
Godot Engine

[b]UI・背景・キャラクター制作[/b]
Adobe Firefly

[b]オリジナルBGM / SE制作[/b]
Suno

[b]キャラクターボイス[/b]
AivisSpeech

[b]音源加工[/b]
FFmpeg

[/center]

――――――――――――――――――――

[center][b]Godot Engine License[/b][/center]
Copyright (c) 2014-present Godot Engine contributors.
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE."""


func _show_credits_popup() -> void:
	credits_popup.show()


func _make_overlay() -> Control:
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 20

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.08, 0.06, 0.08, 0.78)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(shade)
	overlay.hide()
	return overlay


func _make_panel(rect: Rect2) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size

	var style := StyleBoxFlat.new()
	style.bg_color = Color("fff9e8")
	style.border_color = Color("4a3430")
	style.set_border_width_all(7)
	style.set_corner_radius_all(34)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 18
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _make_label(text_value: String, rect: Rect2, font_size: int, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text_value
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("352f2d"))
	label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.85))
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _make_text_button(text_value: String, rect: Rect2, color: Color, font_size: int = 32) -> Button:
	var button := Button.new()
	button.text = text_value
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)

	var normal := StyleBoxFlat.new()
	normal.bg_color = color
	normal.border_color = Color(0.86, 0.62, 0.22)
	normal.set_border_width_all(5)
	normal.set_corner_radius_all(18)
	normal.shadow_color = Color(0, 0, 0, 0.30)
	normal.shadow_size = 9
	normal.shadow_offset = Vector2(0, 3)

	var hover := normal.duplicate()
	hover.bg_color = color.lightened(0.10)
	hover.border_color = Color(1.0, 0.78, 0.32)
	var pressed := normal.duplicate()
	pressed.bg_color = color.darkened(0.12)
	pressed.shadow_size = 2
	pressed.shadow_offset = Vector2(0, 1)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	return button
