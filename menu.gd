extends Control

const SCREEN_SIZE := Vector2(1920, 1080)
const RULE_BOOK := preload("res://rule_book_data.gd")
const LEFT_W := 512.0
const MID_W := 768.0
const RIGHT_W := 640.0
const SLIDE_SEC := 0.55
const BACK_INPUT_DEBOUNCE_MSEC := 250
const SEATS := ["bottom", "right", "top"]
const MEMBER_SELECT_ASSET_ROOT := "res://assets/ui/member_select_owner_adopted_r02/"
const MEMBER_BG_YATSUMI := MEMBER_SELECT_ASSET_ROOT + "yatsumi_background_b.webp"
const MEMBER_BG_NPC_BY_ID := {
	"kuma_def": MEMBER_SELECT_ASSET_ROOT + "npc_background_kuma_papa.webp",
	"kuma_hiyake": MEMBER_SELECT_ASSET_ROOT + "npc_background_kuma_hiyake.webp",
	"kuma_hokkyoku": MEMBER_SELECT_ASSET_ROOT + "npc_background_kuma_hokkyoku.webp",
	"kuma_megane": MEMBER_SELECT_ASSET_ROOT + "npc_background_kuma_megane.webp",
}
# Existing game cutouts remain authoritative. The owner accepted the current
# polar-bear foreground in context on 2026-08-24; keep this exact runtime tuple.
const MEMBER_NPC_FOREGROUND_BY_ID := {
	"kuma_def": "res://chara/kuma_def.webp",
	"kuma_hiyake": "res://chara/kuma_hiyake.webp",
	"kuma_hokkyoku": MEMBER_SELECT_ASSET_ROOT + "npc_foreground_kuma_hokkyoku_review.webp",
	"kuma_megane": "res://chara/kuma_megane.webp",
}
const MEMBER_BUTTON_CHANGE := MEMBER_SELECT_ASSET_ROOT + "change.webp"
const MEMBER_BUTTON_NPC_CHANGE := MEMBER_SELECT_ASSET_ROOT + "npc_change.webp"
const MEMBER_SEAT_KITA := MEMBER_SELECT_ASSET_ROOT + "kita_r03_owner_adopted_as_is.webp"
const MEMBER_SEAT_SOUTH := MEMBER_SELECT_ASSET_ROOT + "south.webp"
const MEMBER_SEAT_WEST := MEMBER_SELECT_ASSET_ROOT + "west.webp"
const MEMBER_GAME_START := "res://assets/ui/game_start_owner_adopted_r02/game_start_r02_owner_adopted_as_is.webp"
const MEMBER_GAME_START_HORIZONTAL_MARGIN := 24.0
const MEMBER_GAME_START_USED_ASPECT := 1885.0 / 696.0
# Display-only crop for the owner-accepted polar foreground; source pixels remain untouched.
const MEMBER_POLAR_BUST_REGION := Rect2i(500, 0, 700, 750)
const MEMBER_PORTRAIT_VISIBLE_TOP := 180.0

const NPC_DESCRIPTIONS := {
	"kuma_black": "くまぱぱの中に生まれた別の人格\nが具現化したくま",
	"kuma_def": "普通の白くま",
	"kuma_hiyake": "南国在中のノリノリくま\n特性：ゼンツ",
	"kuma_hokkyoku": "麻雀ぱぱに紛れ込んだ野生の熊\n熊なのでツモ切りしかできない",
	"kuma_megane": "眼鏡の分だけ賢い\n特性：リーチにはオリ",
	"kuma_saibo": "AIによって命を吹き込まれた最強のNPC",
}

var _left_panel: Panel
var _stats_panel: Panel
var _start_panel: Panel
var _select_panel: Control
var _dan_label: Label
var _stats_label: Label
var _rank_label: Label
var _p_label: Label
var _seat_npcs: Dictionary = {}
var _empty_seat: String = "top"
var _selected_seat: String = "bottom"
var _slot_nodes: Dictionary = {}
var _role_labels: Dictionary = {}
var _intro_panel: Panel
var _player_zone_nodes: Dictionary = {}
var _opponent_zone_nodes: Array = []
var _candidate_seat: String = ""
var _candidate_npc: String = ""
var _rules_popup: Panel
var _rules_body_label: Label
var _rules_scroll: ScrollContainer
var _rules_tab_buttons: Array = []
var _settings_popup: Panel
var _bgm_slider: HSlider
var _se_slider: HSlider
var _last_back_input_msec: int = -BACK_INPUT_DEBOUNCE_MSEC

func _ready() -> void:
	get_window().go_back_requested.connect(_on_system_back_requested)
	_seat_npcs = SaveData.selected_npc_seats.duplicate(true)
	_empty_seat = SaveData.selected_empty_seat
	if _seat_npcs.is_empty():
		_seat_npcs = SaveData.DEFAULT_NPC_SEATS.duplicate()
		_empty_seat = "top"
	_remove_unselectable_npcs()
	_build_ui()
	_refresh_stats()
	AudioManager.play_bgm("bgm_menyu.ogg")
	call_deferred("_play_entry_animation")


func _unhandled_input(event: InputEvent) -> void:
	if not _consume_back_input(event):
		return
	_handle_back_navigation()


func _on_system_back_requested() -> void:
	if _accept_back_request():
		_handle_back_navigation()


func _handle_back_navigation() -> void:
	if _settings_popup != null and _settings_popup.visible:
		_settings_popup.visible = false
	elif _rules_popup != null and _rules_popup.visible:
		_rules_popup.visible = false
	elif _select_panel != null and _select_panel.position.x < SCREEN_SIZE.x:
		_show_main_menu()
	else:
		get_tree().change_scene_to_file("res://Title.tscn")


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
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	size = SCREEN_SIZE
	custom_minimum_size = SCREEN_SIZE

	var bg := TextureRect.new()
	bg.position = Vector2.ZERO
	bg.size = SCREEN_SIZE
	bg.texture = load("res://assets/bg/bg_title.webp")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)

	var mask := ColorRect.new()
	mask.position = Vector2.ZERO
	mask.size = SCREEN_SIZE
	mask.color = Color(0, 0, 0, 0.0)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mask)

	_left_panel = _build_character_panel()
	_stats_panel = _build_stats_panel()
	_start_panel = _build_start_panel()
	_left_panel.z_index = 10
	_stats_panel.z_index = 1
	_start_panel.z_index = 1
	add_child(_left_panel)
	add_child(_stats_panel)
	add_child(_start_panel)
	_rules_popup = _build_rules_popup()
	_rules_popup.z_index = 50
	_rules_popup.visible = false
	add_child(_rules_popup)
	_settings_popup = _build_settings_popup()
	_settings_popup.z_index = 55
	_settings_popup.visible = false
	add_child(_settings_popup)

func _build_character_panel() -> Panel:
	var panel := _make_panel(Color(0.02, 0.12, 0.28, 0.34), Rect2(0, 0, LEFT_W, 1080))
	var img := TextureRect.new()
	img.texture = _make_used_rect_texture("res://chara/hatimi.webp")
	img.position = Vector2(38, 130)
	img.size = Vector2(640, 880)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	panel.add_child(img)
	return panel

func _build_stats_panel() -> Panel:
	var panel := _make_panel(Color(0.04, 0.08, 0.09, 0.30), Rect2(LEFT_W, 0, MID_W, 1080))
	panel.add_child(_make_label("成績", Vector2(50, 42), 40, Color(0.78, 0.94, 1.0)))

	var dan_box := _make_panel(Color(0.10, 0.10, 0.24, 0.82), Rect2(44, 120, 552, 190))
	panel.add_child(dan_box)
	dan_box.add_child(_make_label("段位", Vector2(26, 18), 24, Color(0.78, 0.82, 1.0)))
	_dan_label = _make_label("--", Vector2(26, 66), 54, Color(1.0, 0.84, 0.22))
	dan_box.add_child(_dan_label)

	var stats_box := _make_panel(Color(0.06, 0.18, 0.12, 0.82), Rect2(44, 350, 552, 360))
	panel.add_child(stats_box)
	stats_box.add_child(_make_label("通算", Vector2(26, 20), 26, Color(0.75, 1.0, 0.84)))
	_stats_label = _make_label("", Vector2(26, 72), 26)
	_stats_label.size = Vector2(500, 250)
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_box.add_child(_stats_label)

	var rank_box := _make_panel(Color(0.18, 0.10, 0.08, 0.82), Rect2(44, 750, 258, 210))
	panel.add_child(rank_box)
	rank_box.add_child(_make_label("着順", Vector2(24, 18), 24))
	_rank_label = _make_label("", Vector2(24, 66), 24)
	rank_box.add_child(_rank_label)

	var p_box := _make_panel(Color(0.18, 0.15, 0.05, 0.82), Rect2(338, 750, 258, 210))
	panel.add_child(p_box)
	p_box.add_child(_make_label("累計P", Vector2(24, 18), 24))
	_p_label = _make_label("0 P", Vector2(24, 78), 38, Color(1.0, 0.88, 0.22))
	p_box.add_child(_p_label)
	return panel

func _build_start_panel() -> Panel:
	var panel := _make_panel(Color(0.08, 0.06, 0.06, 0.30), Rect2(LEFT_W + MID_W, 0, RIGHT_W, 1080))

	var btn_taikyoku := _make_image_button("res://assets/ui/menu_buttons/menu_btn_taikyoku.webp", Vector2(360, 360))
	btn_taikyoku.position = Vector2((RIGHT_W - btn_taikyoku.size.x) * 0.5, 24)
	btn_taikyoku.pressed.connect(_show_member_select)
	panel.add_child(btn_taikyoku)

	var btn_ruuruhyou := _make_image_button("res://assets/ui/menu_buttons/menu_btn_rules.webp", Vector2(520, 150))
	btn_ruuruhyou.position = _right_panel_center_pos(btn_ruuruhyou.size, 402)
	btn_ruuruhyou.pressed.connect(_on_rules_pressed)
	panel.add_child(btn_ruuruhyou)

	var btn_haihu := _make_image_button("res://assets/ui/menu_buttons/menu_btn_haihu.webp", Vector2(520, 150))
	btn_haihu.position = _right_panel_center_pos(btn_haihu.size, 548)
	btn_haihu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/gamelog/GameLogListScreen.tscn"))
	panel.add_child(btn_haihu)

	var btn_simyu := _make_image_button("res://assets/ui/menu_buttons/menu_btn_simulator.webp", Vector2(520, 150))
	btn_simyu.position = _right_panel_center_pos(btn_simyu.size, 694)
	btn_simyu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/simulator/SimulatorScreen.tscn"))
	panel.add_child(btn_simyu)

	var icon_modoru := _make_image_button("res://assets/ui/menu_buttons/menu_btn_back.webp", Vector2(300, 128))
	icon_modoru.position = Vector2(RIGHT_W - icon_modoru.size.x - 40, 910)
	icon_modoru.pressed.connect(func(): get_tree().change_scene_to_file("res://Title.tscn"))
	panel.add_child(icon_modoru)

	var icon_settings := _make_image_button("res://assets/ui/menu_buttons/menu_icon_settings.webp", Vector2(112, 112))
	icon_settings.position = Vector2(icon_modoru.position.x - icon_settings.size.x - 24, 924)
	icon_settings.pressed.connect(_on_settings_pressed)
	panel.add_child(icon_settings)

	return panel

func _play_entry_animation() -> void:
	_left_panel.position.x = -LEFT_W
	_stats_panel.position.y = -1080
	_start_panel.position.x = SCREEN_SIZE.x
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_left_panel, "position", Vector2(0, 0), SLIDE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_stats_panel, "position", Vector2(LEFT_W, 0), SLIDE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_start_panel, "position", Vector2(LEFT_W + MID_W, 0), SLIDE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _refresh_stats() -> void:
	_dan_label.text = SaveData.get_dan_name() + "  " + str(SaveData.dan_points) + "/10"
	var tg: int = SaveData.total_games
	if tg <= 0:
		_stats_label.text = "対局なし\n対局後に成績が表示されます"
		_rank_label.text = "1位 0\n2位 0\n3位 0"
	else:
		var avg_rank := 0.0
		for i in range(SaveData.rank_count.size()):
			avg_rank += float(i + 1) * float(SaveData.rank_count[i])
		avg_rank /= float(tg)
		var agari_rate := 0.0
		if SaveData.total_kyoku > 0:
			agari_rate = float(SaveData.total_agari) / float(SaveData.total_kyoku) * 100.0
		_stats_label.text = "対局数: %d\n平均着順: %.2f\n和了率: %.1f%%\n総局数: %d" % [tg, avg_rank, agari_rate, SaveData.total_kyoku]
		_rank_label.text = "1位 %d\n2位 %d\n3位 %d" % [SaveData.rank_count[0], SaveData.rank_count[1], SaveData.rank_count[2]]
	_p_label.text = str(SaveData.total_p) + " P"

func _show_member_select() -> void:
	if _select_panel == null:
		_select_panel = _build_member_select_panel()
		_select_panel.position = Vector2(SCREEN_SIZE.x, 0)
		_select_panel.z_index = 20
		add_child(_select_panel)
	# The legacy left-menu portrait is a distinct node with a global z-index.
	# It is disabled while member select is shown, rather than hidden behind a
	# new opaque surface, so only the intended player illustration is rendered.
	if _left_panel != null:
		_left_panel.visible = false
	_enforce_player_member_foreground()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_stats_panel, "position", Vector2(-MID_W, 0), SLIDE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_start_panel, "position", Vector2(-RIGHT_W, 0), SLIDE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_select_panel, "position", Vector2.ZERO, SLIDE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _show_main_menu() -> void:
	if _left_panel != null:
		_left_panel.visible = true
	_candidate_seat = ""
	_candidate_npc = ""
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_stats_panel, "position", Vector2(LEFT_W, 0), SLIDE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_start_panel, "position", Vector2(LEFT_W + MID_W, 0), SLIDE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if _select_panel != null:
		tween.tween_property(_select_panel, "position", Vector2(SCREEN_SIZE.x, 0), SLIDE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _build_member_select_panel() -> Control:
	var root := Control.new()
	root.size = SCREEN_SIZE
	root.name = "MemberSelectFourColumnAssetSlot"
	var bg_panel := _make_panel(Color(0.025, 0.045, 0.06, 0.98), Rect2(0, 0, SCREEN_SIZE.x, SCREEN_SIZE.y))
	root.add_child(bg_panel)
	# Unapproved visual art is intentionally not bound. These four code-native
	# zones are stable slots for a later, separately authorized skin pass.
	_player_zone_nodes = _add_player_member_zone(root, Vector2(32, 38), Vector2(440, 1004))
	_opponent_zone_nodes.clear()
	_opponent_zone_nodes.append(_add_opponent_member_zone(root, Vector2(500, 38), Vector2(440, 1004), 0))
	_opponent_zone_nodes.append(_add_opponent_member_zone(root, Vector2(968, 38), Vector2(440, 1004), 1))
	var start_zone := _make_member_zone(Vector2(1436, 38), Vector2(452, 1004), "MemberStartZoneAssetSlot")
	root.add_child(start_zone)
	# Restore the ornate legacy member-select button documented by the live spec.
	# Behavior remains on the same callback; only the existing artwork changes.
	var game_start_width: float = start_zone.size.x - MEMBER_GAME_START_HORIZONTAL_MARGIN * 2.0
	var game_start_size := Vector2(game_start_width, game_start_width / MEMBER_GAME_START_USED_ASPECT)
	var btn_start := _make_image_button(MEMBER_GAME_START, game_start_size)
	btn_start.name = "GameStartExistingRuntimeImage"
	btn_start.position = Vector2(MEMBER_GAME_START_HORIZONTAL_MARGIN, 365)
	btn_start.pressed.connect(_on_match_start_pressed)
	start_zone.add_child(btn_start)

	var btn_back := _make_image_button("res://assets/ui/menu_buttons/menu_btn_back.webp", Vector2(220, 100))
	btn_back.name = "MemberSelectBackButton"
	btn_back.position = Vector2(116, 528)
	btn_back.pressed.connect(_show_main_menu)
	start_zone.add_child(btn_back)

	_refresh_member_select()
	return root


func _enforce_player_member_foreground() -> void:
	if _player_zone_nodes.is_empty():
		return
	var panel: Panel = _player_zone_nodes.panel
	var img: TextureRect = _player_zone_nodes.img
	var role_art: TextureRect = _player_zone_nodes.role_art
	var rotate: Button = _player_zone_nodes.rotate
	img.z_index = 10
	role_art.z_index = 30
	rotate.z_index = 30
	panel.move_child(img, 0)
	panel.move_child(role_art, -1)
	panel.move_child(rotate, -1)
func _make_member_zone(pos: Vector2, zone_size: Vector2, slot_name: String) -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = zone_size
	panel.name = slot_name
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var background_slot := TextureRect.new()
	background_slot.name = "MemberZoneBackground"
	background_slot.size = zone_size
	background_slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_slot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_slot.z_index = 0
	background_slot.set_meta("asset_binding_pending", true)
	background_slot.set_meta("asset_path", "")
	panel.clip_contents = true
	panel.add_child(background_slot)
	panel.set_meta("asset_binding_pending", true)
	return panel
func _add_player_member_zone(root: Control, pos: Vector2, zone_size: Vector2) -> Dictionary:
	var panel := _make_member_zone(pos, zone_size, "MemberPlayerZoneAssetSlot")
	root.add_child(panel)
	var background: TextureRect = panel.get_node("MemberZoneBackground")
	background.texture = load(MEMBER_BG_YATSUMI)
	background.set_meta("asset_binding_pending", false)
	panel.set_meta("asset_binding_pending", false)
	var role := _make_label("", Vector2(228, 30), 40, Color(0.94, 0.96, 1.0))
	role.name = "SeatRoleState"
	role.size = Vector2(180, 72)
	role.visible = false
	panel.add_child(role)
	var role_art := _make_member_art_texture("SeatRoleArtwork")
	panel.add_child(role_art)
	var rotate := _make_image_button(MEMBER_BUTTON_CHANGE, Vector2(176, 100))
	rotate.name = "PlayerChangeImageButton"
	rotate.position = Vector2(28, 20)
	rotate.z_index = 30
	rotate.pressed.connect(_rotate_player_starting_seat)
	panel.add_child(rotate)
	var img := TextureRect.new()
	img.name = "PlayerFullTextureDoubleScale"
	# Full original 1408x768 texture at exact 2.0x render scale; no Atlas crop.
	img.position = Vector2(-1149, 124)
	img.size = Vector2(1408, 768)
	img.scale = Vector2(2.0, 2.0)
	img.texture = load("res://chara/hatimi.webp")
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.z_index = 10
	panel.add_child(img)
	_place_member_portrait_by_visible_alpha(img, zone_size)
	var backing := ColorRect.new()
	backing.position = Vector2(22, 748)
	backing.size = Vector2(396, 216)
	backing.color = Color(0.01, 0.018, 0.04, 0.64)
	backing.z_index = 20
	panel.add_child(backing)
	var name_label := _make_label("白隈八美", Vector2(34, 758), 38, Color(1.0, 0.93, 0.70))
	name_label.size = Vector2(372, 50)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.z_index = 30
	panel.add_child(name_label)
	var description := _make_label("プレイヤー。3人麻雀ぱぱへ遊びに来た女の子。", Vector2(34, 814), 26, Color(0.94, 0.96, 1.0))
	description.size = Vector2(372, 126)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	description.z_index = 30
	panel.add_child(description)
	return {"panel": panel, "background": background, "role": role, "role_art": role_art, "rotate": rotate, "img": img, "name": name_label, "description": description, "backing": backing}
func _add_opponent_member_zone(root: Control, pos: Vector2, zone_size: Vector2, zone_index: int) -> Dictionary:
	var panel := _make_member_zone(pos, zone_size, "MemberOpponent%dZoneAssetSlot" % zone_index)
	root.add_child(panel)
	var background: TextureRect = panel.get_node("MemberZoneBackground")
	var change := _make_image_button(MEMBER_BUTTON_NPC_CHANGE, Vector2(264, 111))
	change.name = "NpcChangeImageButton%d" % zone_index
	change.position = Vector2(8, 28)
	change.z_index = 30
	change.pressed.connect(_change_displayed_opponent.bind(zone_index))
	panel.add_child(change)
	var role := _make_label("", Vector2(210, 26), 40, Color(0.94, 0.96, 1.0))
	role.name = "SeatRoleState"
	role.size = Vector2(190, 76)
	role.visible = false
	panel.add_child(role)
	var role_art := _make_member_art_texture("SeatRoleArtwork")
	panel.add_child(role_art)
	var img := TextureRect.new()
	img.name = "NpcBustUp"
	img.position = Vector2(-356, 128)
	img.size = Vector2(384, 376)
	img.scale = Vector2(3.0, 3.0)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.z_index = 10
	img.set_meta("asset_binding_pending", true)
	panel.add_child(img)
	var backing := ColorRect.new()
	backing.position = Vector2(22, 650)
	backing.size = Vector2(396, 314)
	backing.color = Color(0.01, 0.018, 0.04, 0.64)
	backing.z_index = 20
	panel.add_child(backing)
	var name_label := _make_label("", Vector2(34, 664), 38, Color(1.0, 0.93, 0.70))
	name_label.size = Vector2(372, 52)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.z_index = 30
	panel.add_child(name_label)
	var description := _make_label("", Vector2(38, 730), 27, Color(0.93, 0.96, 1.0))
	description.size = Vector2(364, 210)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	description.z_index = 30
	panel.add_child(description)
	return {"panel": panel, "background": background, "button": change, "role": role, "role_art": role_art, "img": img, "name": name_label, "description": description, "backing": backing, "seat": ""}
func _refresh_member_select() -> void:
	if _player_zone_nodes.is_empty():
		return
	_set_member_seat_art(_player_zone_nodes, _player_wind_for_empty_seat(_empty_seat))
	var opponents := _opponent_seats_in_display_order()
	for i in range(_opponent_zone_nodes.size()):
		var nodes: Dictionary = _opponent_zone_nodes[i]
		var seat: String = str(opponents[i])
		nodes["seat"] = seat
		_opponent_zone_nodes[i] = nodes
		var npc_id := str(_seat_npcs.get(seat, ""))
		var role: Label = nodes.role
		_set_member_seat_art(nodes, _wind_for_seat(seat, _empty_seat))
		_set_member_npc_background(nodes, npc_id)
		var img: TextureRect = nodes.img
		_set_member_npc_gameplay_portrait(img, npc_id, nodes.panel.size)
		var name_label: Label = nodes.name
		name_label.text = SaveData.get_npc_name(npc_id) if npc_id != "" else ""
		var description: Label = nodes.description
		description.text = _get_npc_description(npc_id)
	_enforce_player_member_foreground()

func _set_member_npc_background(nodes: Dictionary, npc_id: String) -> void:
	var background: TextureRect = nodes.background
	var asset_path: String = str(MEMBER_BG_NPC_BY_ID.get(npc_id, ""))
	background.texture = load(asset_path) if asset_path != "" else null
	background.set_meta("asset_path", asset_path)
	background.set_meta("asset_binding_pending", background.texture == null)
	var panel: Panel = nodes.panel
	panel.set_meta("asset_binding_pending", background.texture == null)

func _set_member_npc_gameplay_portrait(img: TextureRect, npc_id: String, zone_size: Vector2) -> void:
	var asset_path: String = str(MEMBER_NPC_FOREGROUND_BY_ID.get(npc_id, ""))
	if asset_path == "":
		img.texture = null
	elif npc_id == "kuma_hokkyoku":
		img.texture = _make_region_texture(asset_path, MEMBER_POLAR_BUST_REGION)
	else:
		img.texture = _make_used_rect_texture(asset_path)
	img.set_meta("npc_identity", npc_id)
	img.set_meta("asset_path", asset_path)
	img.set_meta("asset_binding_pending", asset_path == "" or img.texture == null)
	_place_member_portrait_by_visible_alpha(img, zone_size)

func _place_member_portrait_by_visible_alpha(img: TextureRect, zone_size: Vector2) -> void:
	if img.texture == null:
		return
	var image: Image = img.texture.get_image()
	if image == null or image.is_empty():
		return
	var texture_size := Vector2(image.get_size())
	var used_rect := image.get_used_rect()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0 or used_rect.size == Vector2i.ZERO:
		return
	var fit_scale := minf(img.size.x / texture_size.x, img.size.y / texture_size.y)
	var fitted_size := texture_size * fit_scale
	var fitted_offset := (img.size - fitted_size) * 0.5
	var visible_top_left := fitted_offset + Vector2(used_rect.position) * fit_scale
	var visible_size := Vector2(used_rect.size) * fit_scale
	var visible_center_x := visible_top_left.x + visible_size.x * 0.5
	img.position = Vector2(
		zone_size.x * 0.5 - visible_center_x * img.scale.x,
		MEMBER_PORTRAIT_VISIBLE_TOP - visible_top_left.y * img.scale.y
	)
	img.set_meta("visible_alpha_rect", Rect2(
		img.position + visible_top_left * img.scale,
		visible_size * img.scale
	))

func _set_member_seat_art(nodes: Dictionary, wind: int) -> void:
	var role: Label = nodes.role
	role.text = _seat_label_for_wind(wind)
	role.visible = false
	var role_art: TextureRect = nodes.role_art
	var art_path := _member_seat_art_path(wind)
	role_art.texture = _make_used_rect_texture(art_path) if art_path != "" else null
	role_art.visible = role_art.texture != null
	var panel: Panel = nodes.panel
	var is_player := nodes.has("rotate")
	if is_player:
		if wind == MahjongLogic.EAST:
			role_art.size = Vector2(360, 130)
			role_art.position = Vector2(40, 20)
		else:
			role_art.size = Vector2(150, 64)
			role_art.position = Vector2(145, 20)
		var rotate: Button = nodes.rotate
		rotate.position = Vector2((panel.size.x - rotate.size.x) * 0.5, role_art.position.y + role_art.size.y + 14)
	else:
		var change: Button = nodes.button
		if wind == MahjongLogic.EAST:
			role_art.size = Vector2(360, 130)
			role_art.position = Vector2(40, 152)
		else:
			role_art.size = Vector2(150, 64)
			role_art.position = Vector2(282, 51)

func _member_seat_art_path(wind: int) -> String:
	match wind:
		MahjongLogic.EAST: return MEMBER_SEAT_KITA
		MahjongLogic.SOUTH: return MEMBER_SEAT_SOUTH
		MahjongLogic.WEST: return MEMBER_SEAT_WEST
		_: return ""

func _make_member_art_texture(node_name: String) -> TextureRect:
	var art := TextureRect.new()
	art.name = node_name
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.z_index = 30
	return art
func _change_displayed_opponent(zone_index: int) -> void:
	if zone_index < 0 or zone_index >= _opponent_zone_nodes.size():
		return
	var seat: String = str(_opponent_zone_nodes[zone_index].seat)
	# Reuse the existing candidate cycle, then commit only this opponent.
	_selected_seat = seat
	_candidate_seat = seat
	_candidate_npc = ""
	_cycle_candidate(1)
	_confirm_candidate()

func _next_seat_clockwise(seat: String) -> String:
	var idx := SEATS.find(seat)
	if idx < 0:
		return SEATS[0]
	return SEATS[(idx + 1) % SEATS.size()]

func _rotate_player_starting_seat() -> void:
	# Move all three participants together. The blank is the player position, so
	# this updates the saved physical assignment consumed by GameState.start_match,
	# rather than merely rotating the labels shown in the menu.
	var rotated: Dictionary = {}
	for seat in SEATS:
		rotated[_next_seat_clockwise(seat)] = _seat_npcs.get(seat, "")
	_seat_npcs = rotated
	_empty_seat = _next_seat_clockwise(_empty_seat)
	_refresh_member_select()

func _opponent_seats_in_display_order() -> Array:
	var result: Array = []
	for seat in SEATS:
		if seat != _empty_seat:
			result.append(seat)
	return result

func _player_wind_for_empty_seat(empty_seat: String) -> int:
	match empty_seat:
		"bottom": return MahjongLogic.WEST
		"right": return MahjongLogic.SOUTH
		_: return MahjongLogic.EAST

func _wind_for_seat(seat: String, empty_seat: String) -> int:
	var wind_map := {"bottom": MahjongLogic.SOUTH, "right": MahjongLogic.WEST, "top": MahjongLogic.NORTH}
	match empty_seat:
		"bottom": wind_map = {"bottom": MahjongLogic.NORTH, "right": MahjongLogic.EAST, "top": MahjongLogic.SOUTH}
		"right": wind_map = {"bottom": MahjongLogic.WEST, "right": MahjongLogic.NORTH, "top": MahjongLogic.EAST}
	return int(wind_map.get(seat, MahjongLogic.EAST))

func _seat_label_for_wind(wind: int) -> String:
	match wind:
		MahjongLogic.EAST: return "起家"
		MahjongLogic.SOUTH: return "南家"
		MahjongLogic.WEST: return "西家"
		_: return ""
func _make_dashed_border(size: Vector2, color: Color) -> Control:
	var root := Control.new()
	root.position = Vector2.ZERO
	root.size = size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dash_len := 16.0
	var gap := 10.0
	var thick := 3.0
	var x := 0.0
	while x < size.x:
		root.add_child(_dash_rect(Vector2(x, 0), Vector2(min(dash_len, size.x - x), thick), color))
		root.add_child(_dash_rect(Vector2(x, size.y - thick), Vector2(min(dash_len, size.x - x), thick), color))
		x += dash_len + gap
	var y := 0.0
	while y < size.y:
		root.add_child(_dash_rect(Vector2(0, y), Vector2(thick, min(dash_len, size.y - y)), color))
		root.add_child(_dash_rect(Vector2(size.x - thick, y), Vector2(thick, min(dash_len, size.y - y)), color))
		y += dash_len + gap
	return root

func _dash_rect(pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = pos
	rect.size = size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _refresh_role_labels() -> void:
	for key in _role_labels.keys():
		var entry: Dictionary = _role_labels[key]
		var label: Label = entry.label
		var role_text := _role_for_position(str(key))
		label.text = _vertical_role_text(role_text) if str(key) == "right" else role_text
		if label.label_settings != null:
			label.label_settings.font_color = Color(0.62, 0.64, 0.68) if role_text == "空席" else Color(1.0, 0.90, 0.35)

func _vertical_role_text(text: String) -> String:
	if text.length() <= 1:
		return text
	return "\n".join(text.split(""))

func _role_for_position(pos: String) -> String:
	match _empty_seat:
		"top":
			return {"player": "起家", "bottom": "南", "right": "西", "top": "空席"}.get(pos, "")
		"bottom":
			return {"right": "起家", "top": "南", "player": "西", "bottom": "空席"}.get(pos, "")
		"right":
			return {"top": "起家", "player": "南", "bottom": "西", "right": "空席"}.get(pos, "")
	return ""

func _update_intro() -> void:
	for child in _intro_panel.get_children():
		child.queue_free()
	var npc_id := _candidate_npc if _candidate_seat == _selected_seat and _candidate_npc != "" else str(_seat_npcs.get(_selected_seat, ""))
	var pos := Vector2(1432, 40)
	_intro_panel.position = pos
	_intro_panel.size = Vector2(468, 731)
	var clip := Control.new()
	clip.position = Vector2(24, 24)
	clip.size = Vector2(420, 390)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_panel.add_child(clip)
	var img := TextureRect.new()
	img.position = Vector2(-250, -173)
	img.size = Vector2(420, 390)
	img.scale = Vector2(2.16, 2.16)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if npc_id != "":
		var intro_path: String
		if npc_id == "kuma_hokkyoku":
			intro_path = SaveData.get_npc_path_game(npc_id)
			img.position = Vector2(-115, -87)
			img.scale = Vector2(1.512, 1.512)
		else:
			intro_path = SaveData.get_npc_path(npc_id)
		img.texture = load(intro_path)
	clip.add_child(img)
	var prev_btn := _make_button("←", Color(0.22, 0.34, 0.56), Vector2(74, 52), 28)
	prev_btn.position = Vector2(130, 430)
	prev_btn.pressed.connect(func(): _cycle_candidate(-1))
	_intro_panel.add_child(prev_btn)
	var next_btn := _make_button("→", Color(0.22, 0.34, 0.56), Vector2(74, 52), 28)
	next_btn.position = Vector2(264, 430)
	next_btn.pressed.connect(func(): _cycle_candidate(1))
	_intro_panel.add_child(next_btn)
	var text := "空席" if npc_id == "" else SaveData.get_npc_name(npc_id)
	_intro_panel.add_child(_make_label(text, Vector2(34, 500), 40, Color(1.0, 0.92, 0.68)))
	var desc := _make_label(_get_npc_description(npc_id), Vector2(24, 558), 30, Color(0.90, 0.94, 1.0))
	desc.size = Vector2(420, 88)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_panel.add_child(desc)
	var confirm := _make_button("NPC選択", Color(0.15, 0.50, 0.24), Vector2(240, 64), 26)
	confirm.position = Vector2(114, 650)
	confirm.disabled = _candidate_seat == "" or _candidate_npc == ""
	confirm.pressed.connect(_confirm_candidate)
	_intro_panel.add_child(confirm)

func _get_npc_description(npc_id: String) -> String:
	if npc_id == "":
		return "空席"
	return NPC_DESCRIPTIONS.get(npc_id, SaveData.get_npc_name(npc_id))

func _change_seat_npc(seat: String) -> void:
	_selected_seat = seat
	_candidate_seat = seat
	_candidate_npc = ""
	_cycle_candidate(1)

func _cycle_candidate(direction: int) -> void:
	_candidate_seat = _selected_seat
	var ids: Array = _selectable_npc_ids()
	var current := _candidate_npc if _candidate_npc != "" else str(_seat_npcs.get(_selected_seat, ""))
	var start_idx: int = ids.find(current)
	for offset in range(1, ids.size() + 1):
		var idx: int = (start_idx + offset * direction) % ids.size()
		if idx < 0:
			idx += ids.size()
		var candidate: String = ids[idx]
		if _is_candidate_available(candidate, _selected_seat):
			_candidate_npc = candidate
			break
	_refresh_member_select()

func _confirm_candidate() -> void:
	if _candidate_seat == "" or _candidate_npc == "":
		return
	if str(_seat_npcs.get(_candidate_seat, "")) == "":
		_seat_npcs[_candidate_seat] = _candidate_npc
		_rotate_empty_after_fill(_candidate_seat)
	else:
		_seat_npcs[_candidate_seat] = _candidate_npc
	_empty_seat = _find_empty_seat()
	_candidate_seat = ""
	_candidate_npc = ""
	_refresh_member_select()

func _is_candidate_available(npc_id: String, target_seat: String) -> bool:
	var _unused_npc_id := npc_id
	var _unused_target_seat := target_seat
	return true

func _first_unused_npc(ids: Array) -> String:
	for id: String in ids:
		if id not in _seat_npcs.values():
			return id
	return "kuma_def"

func _rotate_empty_after_fill(filled_seat: String) -> void:
	var next_empty := "top"
	match filled_seat:
		"top": next_empty = "right"
		"right": next_empty = "bottom"
		"bottom": next_empty = "top"
	for seat in SEATS:
		if seat == next_empty:
			_seat_npcs[seat] = ""
		elif str(_seat_npcs.get(seat, "")) == "":
			_seat_npcs[seat] = _first_unused_npc(_selectable_npc_ids())
	_empty_seat = next_empty

func _selectable_npc_ids() -> Array:
	var ids: Array = SaveData.NPC_DEFS.keys()
	ids.erase("kuma_black")
	ids.erase("kuma_saibo")
	ids.sort()
	return ids

func _remove_unselectable_npcs() -> void:
	for seat in SEATS:
		if str(_seat_npcs.get(seat, "")) in ["kuma_black", "kuma_saibo"]:
			_seat_npcs[seat] = _first_unused_npc(_selectable_npc_ids())

func _find_empty_seat() -> String:
	for seat in SEATS:
		if str(_seat_npcs.get(seat, "")) == "":
			return seat
	return "top"

func _on_match_start_pressed() -> void:
	SaveData.set_npc_seats(_seat_npcs)
	get_tree().change_scene_to_file("res://Game.tscn")

func _on_rules_pressed() -> void:
	_rules_popup.visible = true
	_select_rule_tab(0)

func _build_rules_popup() -> Panel:
	var panel := _make_panel(Color(0.07, 0.08, 0.12, 0.96), Rect2(250, 90, 1420, 900))
	panel.add_child(_make_label("ルール表", Vector2(36, 24), 50, Color(1.0, 0.92, 0.55)))
	var btn_close := _make_button("閉じる", Color(0.35, 0.25, 0.25), Vector2(130, 58), 24)
	btn_close.position = Vector2(1240, 28)
	btn_close.pressed.connect(func(): _rules_popup.visible = false)
	panel.add_child(btn_close)
	_rules_tab_buttons.clear()
	var tabs: Array = RULE_BOOK.tabs()
	var tab_x := 36.0
	for i in range(tabs.size()):
		var tab: Dictionary = tabs[i]
		var btn := _make_button(str(tab.get("title", "")), Color(0.18, 0.24, 0.34), Vector2(150, 56), 30)
		btn.position = Vector2(tab_x, 104)
		btn.pressed.connect(func(idx := i): _select_rule_tab(idx))
		panel.add_child(btn)
		_rules_tab_buttons.append(btn)
		tab_x += 158.0
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(36, 184)
	scroll.size = Vector2(1348, 670)
	panel.add_child(scroll)
	_rules_scroll = scroll
	_rules_body_label = Label.new()
	_rules_body_label.size = Vector2(1290, 1200)
	_rules_body_label.custom_minimum_size = Vector2(1290, 1200)
	_rules_body_label.add_theme_font_size_override("font_size", 40)
	_rules_body_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.90))
	_rules_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll.add_child(_rules_body_label)
	_enable_drag_scroll(scroll, panel)
	_select_rule_tab(0)
	return panel

func _select_rule_tab(idx: int) -> void:
	var tabs: Array = RULE_BOOK.tabs()
	if idx < 0 or idx >= tabs.size() or _rules_body_label == null:
		return
	for i in range(_rules_tab_buttons.size()):
		_rules_tab_buttons[i].modulate = Color(1.0, 0.92, 0.55) if i == idx else Color.WHITE
	_rules_body_label.text = str(tabs[idx].get("body", ""))
	call_deferred("_reset_rules_scroll")

func _reset_rules_scroll() -> void:
	if _rules_scroll != null:
		_rules_scroll.scroll_vertical = 0
		_rules_scroll.scroll_horizontal = 0

func _enable_drag_scroll(scroll: ScrollContainer, surface_parent: Control) -> void:
	var drag_surface := Control.new()
	drag_surface.position = scroll.position
	drag_surface.size = Vector2(scroll.size.x - 32.0, scroll.size.y - 32.0)
	drag_surface.mouse_filter = Control.MOUSE_FILTER_STOP
	drag_surface.z_index = 5
	drag_surface.set_meta("touch_drag_active", false)
	surface_parent.add_child(drag_surface)
	drag_surface.gui_input.connect(func(event: InputEvent) -> void:
		var drag_delta := Vector2.ZERO
		if event is InputEventScreenTouch:
			drag_surface.set_meta("touch_drag_active", event.pressed)
		elif event is InputEventScreenDrag:
			drag_surface.set_meta("touch_drag_active", true)
			drag_delta = event.relative
		elif event is InputEventMouseMotion:
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT and not drag_surface.get_meta("touch_drag_active", false):
				drag_delta = event.relative
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				drag_delta.y = 72.0 * event.factor
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				drag_delta.y = -72.0 * event.factor
		if not drag_delta.is_zero_approx():
			scroll.scroll_horizontal -= int(round(drag_delta.x))
			scroll.scroll_vertical -= int(round(drag_delta.y))
			drag_surface.accept_event()
	)

func _build_settings_popup() -> Panel:
	var panel := Panel.new()
	panel.size = Vector2(860, 560)
	# メニュー背景の3分割レイアウト上で、設定パネルが画面全体の見た目の中央に来る位置。
	panel.position = Vector2(370, 260)
	var empty_style := StyleBoxEmpty.new()
	panel.add_theme_stylebox_override("panel", empty_style)

	var panel_bg := TextureRect.new()
	panel_bg.texture = _make_used_rect_texture("res://assets/ui/menu_buttons/menu_settings_panel.webp")
	panel_bg.position = Vector2.ZERO
	panel_bg.size = panel.size
	panel_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	panel_bg.stretch_mode = TextureRect.STRETCH_SCALE
	panel_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(panel_bg)

	# 視覚的な重心がパネル中央に来るよう、操作内容全体を右寄せする。
	panel.add_child(_make_label("BGM音量", Vector2(270, 195), 34))
	_bgm_slider = HSlider.new()
	_bgm_slider.min_value = 0.0
	_bgm_slider.max_value = 1.0
	_bgm_slider.step = 0.05
	_bgm_slider.position = Vector2(470, 203)
	_bgm_slider.size = Vector2(320, 48)
	_bgm_slider.value_changed.connect(_on_bgm_slider_changed)
	panel.add_child(_bgm_slider)

	panel.add_child(_make_label("SE音量", Vector2(270, 289), 34))
	_se_slider = HSlider.new()
	_se_slider.min_value = 0.0
	_se_slider.max_value = 1.0
	_se_slider.step = 0.05
	_se_slider.position = Vector2(470, 297)
	_se_slider.size = Vector2(320, 48)
	_se_slider.value_changed.connect(_on_se_slider_changed)
	panel.add_child(_se_slider)

	# Application lifecycle is intentionally not controlled from this panel.
	var close_btn := _make_image_button("res://assets/ui/menu_buttons/menu_settings_close.webp", Vector2(250, 124))
	close_btn.position = Vector2(305, 397)
	close_btn.pressed.connect(func(): panel.visible = false)
	panel.add_child(close_btn)
	return panel

func _on_settings_pressed() -> void:
	if _bgm_slider != null:
		_bgm_slider.value = AudioManager.bgm_volume
	if _se_slider != null:
		_se_slider.value = AudioManager.se_volume
	_settings_popup.visible = true

func _on_bgm_slider_changed(value: float) -> void:
	SaveData.bgm_volume = value
	AudioManager.set_bgm_volume(value)
	SaveData.save_data()

func _on_se_slider_changed(value: float) -> void:
	SaveData.se_volume = value
	AudioManager.set_se_volume(value)
	SaveData.save_data()

func _make_panel(color: Color, rect: Rect2) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(8)
	p.add_theme_stylebox_override("panel", style)
	return p

func _make_label(text: String, pos: Vector2, font_size: int = 18, color: Color = Color(0.95, 0.95, 0.9)) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l

func _make_role_label(pos: Vector2) -> Dictionary:
	var box := _make_panel(Color(0.02, 0.02, 0.04, 0.72), Rect2(pos, Vector2(180, 70)))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _make_label("", Vector2.ZERO, 50, Color(1.0, 0.90, 0.35))
	l.size = Vector2(180, 70)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow := LabelSettings.new()
	shadow.font_size = 50
	shadow.font_color = Color(1.0, 0.90, 0.35)
	shadow.shadow_color = Color(0, 0, 0, 0.85)
	shadow.shadow_size = 5
	l.label_settings = shadow
	box.add_child(l)
	return {"box": box, "label": l}

func _make_side_role_label(pos: Vector2) -> Dictionary:
	var box := Control.new()
	box.position = pos
	box.size = Vector2(70, 180)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := _make_panel(Color(0.02, 0.02, 0.04, 0.72), Rect2(Vector2(70, 0), Vector2(180, 70)))
	frame.rotation_degrees = 90.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(frame)
	var l := _make_label("", Vector2.ZERO, 50, Color(1.0, 0.90, 0.35))
	l.size = box.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow := LabelSettings.new()
	shadow.font_size = 50
	shadow.font_color = Color(1.0, 0.90, 0.35)
	shadow.shadow_color = Color(0, 0, 0, 0.85)
	shadow.shadow_size = 5
	l.label_settings = shadow
	box.add_child(l)
	return {"box": box, "label": l}

func _make_player_role_label(pos: Vector2) -> Dictionary:
	var box := _make_panel(Color(0.02, 0.02, 0.04, 0.72), Rect2(pos, Vector2(180, 180)))
	box.z_index = 20
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sub := _make_label("Player", Vector2(18, 34), 22, Color.WHITE)
	sub.size = Vector2(120, 28)
	box.add_child(sub)
	var l := _make_label("", Vector2(0, 55), 50, Color(1.0, 0.90, 0.35))
	l.size = Vector2(180, 70)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow := LabelSettings.new()
	shadow.font_size = 50
	shadow.font_color = Color(1.0, 0.90, 0.35)
	shadow.shadow_color = Color(0, 0, 0, 0.85)
	shadow.shadow_size = 5
	l.label_settings = shadow
	box.add_child(l)
	return {"box": box, "label": l}

func _make_image_button(path: String, size: Vector2) -> Button:
	var btn := Button.new()
	btn.icon = _make_used_rect_texture(path)
	btn.expand_icon = true
	btn.custom_minimum_size = size
	btn.size = size
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)
	return btn

func _right_panel_center_pos(size: Vector2, y: float) -> Vector2:
	return Vector2((RIGHT_W - size.x) * 0.5, y)

func _make_button(text: String, bg_color: Color, min_size: Vector2 = Vector2(180, 56), font_size: int = 24) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.size = min_size
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.86))
	btn.add_theme_color_override("font_pressed_color", Color(0.94, 0.84, 0.60))
	btn.add_theme_color_override("font_outline_color", Color(0.16, 0.08, 0.04))
	btn.add_theme_constant_override("outline_size", 4)
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = Color(0.86, 0.62, 0.22)
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 7
	style.shadow_offset = Vector2(0, 3)
	var hover := style.duplicate()
	hover.bg_color = bg_color.lightened(0.08)
	hover.border_color = Color(1.0, 0.78, 0.32)
	var pressed := style.duplicate()
	pressed.bg_color = bg_color.darkened(0.12)
	pressed.shadow_size = 2
	pressed.shadow_offset = Vector2(0, 1)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	return btn

func _is_primary_press(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton:
		if OS.has_feature("mobile"):
			return false
		return ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
	if ev is InputEventScreenTouch:
		return ev.pressed
	if ev is InputEventScreenDrag:
		return false
	return false

func _make_used_rect_texture(path: String) -> Texture2D:
	var base: Texture2D = load(path)
	if base == null:
		return null
	var img: Image = base.get_image()
	if img == null:
		return base
	var used_rect: Rect2i = img.get_used_rect()
	if used_rect.size == Vector2i.ZERO or used_rect.size == img.get_size():
		return base
	var atlas := AtlasTexture.new()
	atlas.atlas = base
	atlas.region = Rect2(Vector2(used_rect.position), Vector2(used_rect.size))
	return atlas

func _make_region_texture(path: String, region: Rect2i) -> Texture2D:
	var base: Texture2D = load(path)
	if base == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = base
	atlas.region = Rect2(Vector2(region.position), Vector2(region.size))
	return atlas
