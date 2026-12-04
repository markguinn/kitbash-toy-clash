class_name PlayerInfo
extends VBoxContainer

@export var player: Player:
	set(v):
		player = v
		_update_labels()
		_connect_player_signals()

@export var player_name: String:
	set(v):
		player_name = v
		_update_labels()

@onready var name_label: Label = $Name
@onready var health_label: Label = $Health
@onready var keys_label: Label = $Keys


func _ready() -> void:
	_update_labels()


func _update_labels() -> void:
	if name_label:
		name_label.text = player_name if player_name else "Player"
	if health_label and player and player.life:
		health_label.text = "HP: %d" % round(player.life.hp)
	if keys_label and player:
		keys_label.text = "Keys: %d" % player.inventory.keys


func _connect_player_signals() -> void:
	if player.life:
		player.inventory.changed.connect(_update_labels)
		player.life.healed.connect(_update_labels.unbind(1))
		player.life.hurt.connect(_update_labels.unbind(2))
	else:
		player.ready.connect(_connect_player_signals, CONNECT_ONE_SHOT)
