extends Area2D

const SCRAP_METAL_TEXTURE := preload("res://scrap_metal.png")

signal collected(coin_id: int)

@export var value := 1
@export var coin_id := -1
var phase := 0.0
var scrap_sprite: Sprite2D

func _ready() -> void:
	add_to_group("coins")
	body_entered.connect(_on_body_entered)
	scrap_sprite = Sprite2D.new()
	scrap_sprite.texture = SCRAP_METAL_TEXTURE
	# Its visible width stays close to the old coin while it squashes side to side.
	scrap_sprite.scale = Vector2(0.018, 0.018)
	add_child(scrap_sprite)

func _process(delta: float) -> void:
	phase += delta
	var turn := absf(sin(phase * 3.0))
	scrap_sprite.scale.x = 0.018 * (0.73 + turn * 0.27)
	queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		body.call("collect_coin", value)
		collected.emit(coin_id)
		queue_free()

func _draw() -> void:
	var width := 8.0 + absf(sin(phase * 3.0)) * 5.0
	draw_circle(Vector2(0, 1), width + 3.0, Color(0.75, 0.83, 1.0, 0.18))
