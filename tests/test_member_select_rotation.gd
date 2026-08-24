extends Node

const MENU_SCRIPT := preload("res://menu.gd")
const YATSUMI_BACKGROUND := "res://assets/ui/member_select_owner_adopted_r02/yatsumi_background_b.webp"
const NPC_BACKGROUNDS := {
	"kuma_def": "res://assets/ui/member_select_owner_adopted_r02/npc_background_kuma_papa.webp",
	"kuma_hiyake": "res://assets/ui/member_select_owner_adopted_r02/npc_background_kuma_hiyake.webp",
	"kuma_hokkyoku": "res://assets/ui/member_select_owner_adopted_r02/npc_background_kuma_hokkyoku.webp",
	"kuma_megane": "res://assets/ui/member_select_owner_adopted_r02/npc_background_kuma_megane.webp",
}
const NPC_FOREGROUNDS := {
	"kuma_def": "res://chara/kuma_def.webp",
	"kuma_hiyake": "res://chara/kuma_hiyake.webp",
	"kuma_hokkyoku": "res://assets/ui/member_select_owner_adopted_r02/npc_foreground_kuma_hokkyoku_review.webp",
	"kuma_megane": "res://chara/kuma_megane.webp",
}
const OWNER_ADOPTED_GAME_START := "res://assets/ui/game_start_owner_adopted_r02/game_start_r02_owner_adopted_as_is.webp"

func _ready() -> void:
	var menu := MENU_SCRIPT.new()
	menu._seat_npcs = {"bottom": "kuma_def", "right": "kuma_hiyake", "top": ""}
	menu._empty_seat = "top"
	var panel: Control = menu._build_member_select_panel()
	var game_start: Button = panel.get_node("MemberStartZoneAssetSlot/GameStartExistingRuntimeImage")
	_assert(panel.size == Vector2(1920, 1080), "member selection keeps the landscape logical viewport")
	var zone_panels := [menu._player_zone_nodes.panel, menu._opponent_zone_nodes[0].panel, menu._opponent_zone_nodes[1].panel, panel.get_node("MemberStartZoneAssetSlot")]
	var expected_zone_rects := [Rect2(32, 38, 440, 1004), Rect2(500, 38, 440, 1004), Rect2(968, 38, 440, 1004), Rect2(1436, 38, 452, 1004)]
	for i in range(zone_panels.size()):
		var zone: Panel = zone_panels[i]
		_assert(Rect2(zone.position, zone.size) == expected_zone_rects[i] and zone.clip_contents, "each of the four columns is an independent clipping region")
	_assert(menu._opponent_zone_nodes.size() == 2, "member selection has two independent opponent zones")
	_assert(menu._player_zone_nodes.role.text == "起家" and not menu._player_zone_nodes.role.visible, "player seat state remains available without duplicate visible text")
	_assert(menu._player_zone_nodes.role_art.texture != null and menu._player_zone_nodes.role_art.size == Vector2(360, 130) and menu._player_zone_nodes.role_art.position == Vector2(40, 20), "owner-adopted dealer art remains double width above the player change control")
	_assert(menu._player_zone_nodes.rotate.text == "" and menu._player_zone_nodes.rotate.icon != null, "owner-adopted player change image is bound")
	var player_alpha_rect: Rect2 = menu._player_zone_nodes.img.get_meta("visible_alpha_rect")
	_assert(menu._player_zone_nodes.img.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED and menu._player_zone_nodes.img.position == Vector2(-1149, 124) and menu._player_zone_nodes.img.size == Vector2(1408, 768) and menu._player_zone_nodes.img.scale == Vector2(2.0, 2.0) and not (menu._player_zone_nodes.img.texture is AtlasTexture) and menu._player_zone_nodes.img.texture.resource_path == "res://chara/hatimi.webp", "player uses the full original texture at exact 2.0x scale without source crop")
	_assert(is_equal_approx(player_alpha_rect.get_center().x, menu._player_zone_nodes.panel.size.x * 0.5) and is_equal_approx(player_alpha_rect.position.y, MENU_SCRIPT.MEMBER_PORTRAIT_VISIBLE_TOP), "player visible alpha is centered in its own column and raised")
	_assert(menu._player_zone_nodes.description.text == "プレイヤー。3人麻雀ぱぱへ遊びに来た女の子。" and menu._player_zone_nodes.description.z_index > menu._player_zone_nodes.img.z_index, "exact player copy remains readable over the enlarged art")
	_assert(menu._player_zone_nodes.role_art.position.y + menu._player_zone_nodes.role_art.size.y <= menu._player_zone_nodes.rotate.position.y, "dealer art stays above the operable player change control")
	_assert(menu._player_zone_nodes.rotate.z_index > menu._player_zone_nodes.img.z_index and menu._player_zone_nodes.role_art.z_index > menu._player_zone_nodes.img.z_index, "change and dealer art remain in front of portrait")
	var start_zone := panel.get_node("MemberStartZoneAssetSlot") as Control
	var back_button := start_zone.get_node("MemberSelectBackButton") as Button
	var start_rect := Rect2(game_start.position, game_start.size)
	_assert(game_start.icon is AtlasTexture and (game_start.icon as AtlasTexture).atlas.resource_path == OWNER_ADOPTED_GAME_START, "member select binds the owner-adopted direct-alpha Game Start R02 artwork")
	_assert(is_equal_approx(game_start.position.x, MENU_SCRIPT.MEMBER_GAME_START_HORIZONTAL_MARGIN) and is_equal_approx(game_start.size.x, start_zone.size.x - MENU_SCRIPT.MEMBER_GAME_START_HORIZONTAL_MARGIN * 2.0), "Game Start fills the fourth column width with 24px side margins")
	_assert(is_equal_approx(game_start.size.x / game_start.size.y, game_start.icon.get_size().aspect()), "Game Start preserves the adopted visible-art aspect ratio")
	_assert(_inside(start_rect, Rect2(Vector2.ZERO, start_zone.size)), "Game Start remains contained inside the fourth column")
	_assert(back_button != null and not start_rect.intersects(Rect2(back_button.position, back_button.size)), "Game Start and Back remain non-overlapping")
	_assert(_connection_count(game_start, "_on_match_start_pressed") == 1, "Game Start callback remains connected exactly once")
	_assert(menu._player_zone_nodes.background.texture != null and menu._player_zone_nodes.background.get_meta("asset_path") == "" and not menu._player_zone_nodes.panel.get_meta("asset_binding_pending"), "owner-adopted B background remains bound to the player zone")
	_assert(menu._player_zone_nodes.background.texture.resource_path == YATSUMI_BACKGROUND and menu._player_zone_nodes.panel.clip_contents, "player B background remains bound inside the player clipping zone")
	for opponent: Dictionary in menu._opponent_zone_nodes:
		_assert(not opponent.role.visible and opponent.role_art.visible and opponent.role_art.texture != null, "opponent seat uses owner-adopted artwork without duplicate text")
		_assert(opponent.button.text == "" and opponent.button.icon != null and opponent.button.size == Vector2(264, 111) and opponent.button.position == Vector2(8, 28), "owner-adopted NPC change image is bound at 1.5x size")
		_assert(opponent.background.texture != null and not opponent.panel.get_meta("asset_binding_pending") and opponent.panel.clip_contents, "adopted NPC background and foreground remain inside their own clipping zone")
		_assert(opponent.background.get_meta("asset_path") == NPC_BACKGROUNDS[str(menu._seat_npcs[opponent.seat])], "NPC background matches the displayed NPC identity")
		_assert(opponent.background.z_index < opponent.img.z_index and opponent.img.z_index < opponent.button.z_index and opponent.img.z_index < opponent.role_art.z_index and opponent.img.z_index < opponent.name.z_index and opponent.img.z_index < opponent.description.z_index, "NPC foreground slot is between the background and all member controls")
		var npc_id := str(menu._seat_npcs[opponent.seat])
		var npc_alpha_rect: Rect2 = opponent.img.get_meta("visible_alpha_rect")
		_assert(opponent.img.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED and opponent.img.position.y < 180.0 and opponent.img.size == Vector2(384, 376) and opponent.img.scale == Vector2(3.0, 3.0) and opponent.img.texture is AtlasTexture and opponent.img.get_meta("npc_identity") == npc_id and opponent.img.get_meta("asset_path") == NPC_FOREGROUNDS[npc_id] and not opponent.img.get_meta("asset_binding_pending"), "authoritative NPC art keeps its source and renders at exact 3.0x scale")
		_assert(is_equal_approx(npc_alpha_rect.get_center().x, opponent.panel.size.x * 0.5) and is_equal_approx(npc_alpha_rect.position.y, MENU_SCRIPT.MEMBER_PORTRAIT_VISIBLE_TOP), "NPC visible alpha is centered in its own column and raised")
	var original: Dictionary = menu._seat_npcs.duplicate(true)
	menu._rotate_player_starting_seat()
	_assert(menu._empty_seat == "bottom", "first rotation moves player position clockwise")
	_assert(menu._seat_npcs == {"bottom": "", "right": "kuma_def", "top": "kuma_hiyake"}, "first rotation moves every participant with its seat")
	_assert(menu._player_zone_nodes.role_art.position.y + menu._player_zone_nodes.role_art.size.y <= menu._player_zone_nodes.rotate.position.y and menu._player_zone_nodes.rotate.z_index > menu._player_zone_nodes.img.z_index, "rebuild preserves role-above-change order and front z-order")
	_assert(menu._player_zone_nodes.role.text == "西家" and menu._player_zone_nodes.role_art.size == Vector2(150, 64) and menu._player_zone_nodes.role_art.position == Vector2(145, 20), "rebuild updates the player wind artwork and centered non-dealer size")
	for opponent: Dictionary in menu._opponent_zone_nodes:
		_assert(opponent.button.z_index > opponent.img.z_index and opponent.role_art.z_index > opponent.img.z_index, "rebuild preserves opponent controls in front")
		var rotated_alpha_rect: Rect2 = opponent.img.get_meta("visible_alpha_rect")
		_assert(is_equal_approx(rotated_alpha_rect.get_center().x, opponent.panel.size.x * 0.5) and is_equal_approx(rotated_alpha_rect.position.y, MENU_SCRIPT.MEMBER_PORTRAIT_VISIBLE_TOP), "rotation keeps every NPC centered by visible alpha")
		_assert(opponent.description.position.y + opponent.description.size.y <= opponent.panel.size.y and opponent.img.texture != null and not opponent.img.get_meta("asset_binding_pending"), "NPC information fits and the cutout remains bound")
	menu._rotate_player_starting_seat()
	menu._rotate_player_starting_seat()
	_assert(menu._empty_seat == "top", "three rotations restore player position")
	_assert(menu._seat_npcs == original, "three rotations restore every physical assignment")
	for opponent: Dictionary in menu._opponent_zone_nodes:
		_assert(opponent.background.get_meta("asset_path") == NPC_BACKGROUNDS[str(menu._seat_npcs[opponent.seat])], "rotation rebuild keeps the NPC background mapped to its identity")

	var right_before := str(menu._seat_npcs.right)
	var top_before := str(menu._seat_npcs.top)
	menu._selected_seat = "bottom"
	menu._candidate_seat = "bottom"
	menu._candidate_npc = ""
	menu._cycle_candidate(1)
	menu._confirm_candidate()
	_assert(str(menu._seat_npcs.right) == right_before, "NPC change leaves the other opponent unchanged")
	_assert(str(menu._seat_npcs.top) == top_before, "NPC change leaves the second other opponent unchanged")
	_assert(str(menu._seat_npcs.bottom) != "", "NPC change keeps the target opponent populated")
	for opponent: Dictionary in menu._opponent_zone_nodes:
		_assert(opponent.background.get_meta("asset_path") == NPC_BACKGROUNDS[str(menu._seat_npcs[opponent.seat])], "NPC change refreshes the adopted background for its new identity")

	for npc_id: String in NPC_BACKGROUNDS:
		menu._seat_npcs = {"bottom": npc_id, "right": "kuma_hiyake", "top": ""}
		menu._empty_seat = "top"
		menu._refresh_member_select()
		_assert(menu._opponent_zone_nodes[0].background.get_meta("asset_path") == NPC_BACKGROUNDS[npc_id], "every adopted NPC identity maps to its exact background")
		_assert(menu._opponent_zone_nodes[0].img.get_meta("npc_identity") == npc_id and menu._opponent_zone_nodes[0].img.get_meta("asset_path") == NPC_FOREGROUNDS[npc_id] and menu._opponent_zone_nodes[0].img.texture != null, "every NPC foreground maps to its authoritative identity")
	for npc_id: String in NPC_FOREGROUNDS:
		_assert(MENU_SCRIPT.MEMBER_NPC_FOREGROUND_BY_ID.has(npc_id) and MENU_SCRIPT.MEMBER_NPC_FOREGROUND_BY_ID[npc_id] == NPC_FOREGROUNDS[npc_id], "foreground mapping uses only the exact authoritative asset")
	print("PASS test_member_select_rotation")
	get_tree().quit()

func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y


func _connection_count(button: Button, method_name: String) -> int:
	if button == null:
		return 0
	var count := 0
	for connection: Dictionary in button.pressed.get_connections():
		var callable: Callable = connection.get("callable", Callable())
		if callable.get_method() == method_name:
			count += 1
	return count


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	get_tree().quit(1)
