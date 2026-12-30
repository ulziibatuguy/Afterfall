class_name PlayerInput
extends RefCounted
## One frame of intent. Touch, keyboard and gamepad all write here; the player only reads it.

var move := Vector2.ZERO  # x = strafe right, y = forward
var look := Vector2.ZERO  # radians
var sprint := false
var fire := false
var aim := false
var crouch := false
var jump := false
var up := false    # jump held down, for flying
var down := false  # crouch held down, for flying
var reload := false
var interact := false
var melee := false
var swap := false
var camera := false
var heal := false
var pressed := false  # fire went down this frame
var slot := -1

func consume() -> void:
	look = Vector2.ZERO
	jump = false
	reload = false
	interact = false
	melee = false
	swap = false
	camera = false
	heal = false
	pressed = false
	slot = -1
