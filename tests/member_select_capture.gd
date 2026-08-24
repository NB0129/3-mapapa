extends Control

const MENU_SCRIPT := preload("res://menu.gd")

@export var left_npc := "kuma_def"
@export var right_npc := "kuma_hiyake"

func _ready() -> void:
	var menu := MENU_SCRIPT.new()
	add_child(menu)
	await get_tree().process_frame
	menu._seat_npcs = {"bottom": left_npc, "right": right_npc, "top": ""}
	menu._empty_seat = "top"
	menu._show_member_select()
	await get_tree().create_timer(0.7).timeout
