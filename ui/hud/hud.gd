class_name HUD
extends CanvasLayer

const player_info_tpl = preload("res://ui/hud/player_info.tscn")

@onready var player_info_container: VBoxContainer = $PlayerInfoContainer

var player_infos: Array[PlayerInfo] = []


func _ready() -> void:
	for n in player_info_container.get_children():
		player_info_container.remove_child(n)
		n.queue_free()
	Game.player_added.connect(_on_player_added)
	Game.player_removed.connect(_on_player_removed)


func _on_player_added(player: Player, player_name: String) -> void:
	var node = player_info_tpl.instantiate()
	node.player = player
	node.player_name = player_name
	player_infos.append(node)
	player_info_container.add_child(node)


func _on_player_removed(player: Player) -> void:
	for n in player_infos:
		if n.player == player:
			player_infos.erase(n)
			player_info_container.remove_child(n)
			n.queue_free()
			break
