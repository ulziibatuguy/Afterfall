class_name Interactable
extends Node3D
## Anything the player can use. The owner supplies the prompt and the action.

var prompt := "Use"
var action := Callable()
var reach := 2.3
var enabled := true

func _ready() -> void:
	add_to_group("interactable")

func interact(player: Node) -> void:
	if enabled and action.is_valid():
		action.call(player)
