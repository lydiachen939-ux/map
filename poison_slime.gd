extends Area2D

var lifetime_remaining := 5.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	queue_redraw()

func _process(delta: float) -> void:
	lifetime_remaining -= delta
	if lifetime_remaining <= 0.0:
		queue_free()
		return
	modulate.a = clampf(lifetime_remaining / 5.0, 0.0, 1.0)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		body.call("take_damage", 1)

func _draw() -> void:
	draw_line(Vector2(-25.0, 2.0), Vector2(25.0, 2.0), Color("#347a31"), 10.0, true)
	draw_line(Vector2(-18.0, -1.0), Vector2(13.0, -1.0), Color("#63bb42"), 3.0, true)
	draw_circle(Vector2(-24.0, 2.0), 4.0, Color("#347a31"))
	draw_circle(Vector2(23.0, 2.0), 4.0, Color("#347a31"))
