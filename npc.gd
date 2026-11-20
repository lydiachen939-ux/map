extends Node2D

const NPC_TEXTURE := preload("res://npc.png")

signal dialogue_changed(text: String)
signal name_requested
signal dialogue_finished
signal npc_departed

var dialogue_step := 0
var player_name := "Traveler"
var is_leaving := false
var waiting_to_leave := false
var exit_delay := 0.0
var exit_x := 1400.0
var exit_speed := 520.0
var npc_sprite: Sprite2D

func _ready() -> void:
	add_to_group("npcs")
	npc_sprite = Sprite2D.new()
	npc_sprite.texture = NPC_TEXTURE
	# The supplied art has transparent padding; this scale makes the visible
	# character about 70 px tall, close to the original drawn NPC.
	npc_sprite.scale = Vector2(0.09, 0.09)
	npc_sprite.position = Vector2(0.0, -2.0)
	add_child(npc_sprite)

func _process(delta: float) -> void:
	if waiting_to_leave:
		exit_delay -= delta
		if exit_delay <= 0.0:
			waiting_to_leave = false
			is_leaving = true
			remove_from_group("npcs")
	if not is_leaving:
		return
	npc_sprite.flip_h = exit_speed > 0.0
	position.x += exit_speed * delta
	if position.x >= exit_x:
		npc_departed.emit()
		queue_free()
	queue_redraw()

func leave_to_right(screen_edge: float, delay_seconds: float = 0.0) -> void:
	exit_x = screen_edge
	exit_delay = maxf(0.0, delay_seconds)
	waiting_to_leave = exit_delay > 0.0
	is_leaving = not waiting_to_leave
	if is_leaving:
		remove_from_group("npcs")

func talk() -> void:
	match dialogue_step:
		0:
			dialogue_changed.emit("Oh a new one showed up")
			dialogue_step = 1
		1:
			dialogue_changed.emit("What is your name?")
			name_requested.emit()
			dialogue_step = 2
		2:
			dialogue_changed.emit("Enter your name above.")
		3:
			dialogue_changed.emit("You: Where am I?")
			dialogue_step = 4
		4:
			dialogue_changed.emit("Go through the tunnel and find out yourself")
			dialogue_step = 5
			dialogue_finished.emit()
		_:
			dialogue_changed.emit("Go through the tunnel and find out yourself")

func enter_name(value: String) -> void:
	player_name = value.strip_edges()
	if player_name.is_empty():
		player_name = "Traveler"
	dialogue_changed.emit("Hello %s" % player_name)
	dialogue_step = 3
