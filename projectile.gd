extends Area2D

var direction := Vector2.RIGHT
var speed := 500.0
var lifetime := 1.1
var damage := 1

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
	queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemies"):
		body.call("take_damage", damage)
		queue_free()
	elif body is StaticBody2D:
		queue_free()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 9, Color(0.55, 0.85, 0.82, 0.25))
	draw_circle(Vector2.ZERO, 5, Color("a9efdc"))
	draw_circle(Vector2(-2, -2), 2, Color("f4ffe6"))
