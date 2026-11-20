extends CharacterBody2D
class_name Player

signal coins_changed(total: int)
signal health_changed(current: int, maximum: int)
signal message_requested(text: String)
signal interaction_requested
signal died

@export var move_speed := 245.0
@export var jump_velocity := -430.0
@export var max_health := 5
@export var attack_damage := 1

var health := 5
var coins := 0
var facing := 1
var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity"))
var attack_cooldown := 0.0
var attack_flash := 0.0
var invulnerability := 0.0
var has_gun := false
var gun_drawn := false
var craft_weapon_available := false
var ignore_interaction_until_released := false

func _ready() -> void:
	add_to_group("player")
	health = max_health

func _physics_process(delta: float) -> void:
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	attack_flash = maxf(0.0, attack_flash - delta)
	invulnerability = maxf(0.0, invulnerability - delta)
	if not is_on_floor():
		velocity.y += gravity * delta
	var direction := Input.get_axis("move_left", "move_right")
	if direction != 0.0:
		facing = 1 if direction > 0.0 else -1
	velocity.x = move_toward(velocity.x, direction * move_speed, 1800.0 * delta)
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity
	if Input.is_action_just_pressed("attack"):
		attack()
	if Input.is_action_just_pressed("toggle_gun") and has_gun:
		gun_drawn = not gun_drawn
		message_requested.emit("Gun drawn." if gun_drawn else "Gun holstered.")
	if ignore_interaction_until_released:
		if not Input.is_action_pressed("interact"):
			ignore_interaction_until_released = false
	elif Input.is_action_just_pressed("interact"):
		interact()
	move_and_slide()
	for collision_index in range(get_slide_collision_count()):
		var collider: Object = get_slide_collision(collision_index).get_collider()
		if collider is Node2D and collider.is_in_group("enemies"):
			take_damage(1)
			break
	queue_redraw()

func attack() -> void:
	if attack_cooldown > 0.0 or not has_gun or not gun_drawn:
		return
	attack_cooldown = 0.3
	attack_flash = 0.12
	var bullet := Area2D.new()
	bullet.set_script(load("res://projectile.gd"))
	bullet.set("direction", Vector2(facing, 0))
	bullet.set("damage", attack_damage)
	bullet.global_position = global_position + Vector2(facing * 26, -12)
	bullet.collision_layer = 0
	bullet.collision_mask = 1
	var bullet_shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	bullet_shape.shape = circle
	bullet.add_child(bullet_shape)
	get_tree().current_scene.add_child(bullet)
	queue_redraw()

func unlock_gun() -> void:
	has_gun = true
	gun_drawn = false

func lock_gun() -> void:
	has_gun = false
	gun_drawn = false
	attack_flash = 0.0

func reset_coins() -> void:
	coins = 0
	coins_changed.emit(coins)

func interact() -> void:
	if craft_weapon_available:
		interaction_requested.emit()
		return
	var closest: Node2D
	var closest_distance := 100.0
	for npc in get_tree().get_nodes_in_group("npcs"):
		var distance := global_position.distance_to(npc.global_position)
		if distance < closest_distance:
			closest = npc
			closest_distance = distance
	if closest and closest.has_method("talk"):
		closest.call("talk")
	else:
		interaction_requested.emit()

func collect_coin(value: int) -> void:
	coins += value
	coins_changed.emit(coins)

func take_damage(amount: int) -> void:
	if invulnerability > 0.0:
		return
	health = maxi(0, health - amount)
	invulnerability = 0.85
	health_changed.emit(health, max_health)
	if health == 0:
		health = max_health
		global_position = Vector2(0, 397)
		velocity = Vector2.ZERO
		health_changed.emit(health, max_health)
		message_requested.emit("You regrouped in Area A.")
		died.emit()

func _draw() -> void:
	var flicker := invulnerability > 0.0 and int(Time.get_ticks_msec() / 90) % 2 == 0
	if flicker:
		return
	# A small hand-drawn explorer silhouette, ready to be replaced by sprite art.
	draw_set_transform(Vector2(0, 19), 0.0, Vector2(1.0, 0.33))
	draw_circle(Vector2.ZERO, 15, Color("172a32"))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-11, -12, 22, 28), Color("d18b59"), true)
	draw_rect(Rect2(-12, -13, 24, 8), Color("385c54"), true)
	draw_circle(Vector2(0, -21), 11, Color("f1c89b"))
	draw_arc(Vector2(0, -22), 12, PI, TAU, 16, Color("243d3a"), 5.0, true)
	draw_line(Vector2(facing * 4, -21), Vector2(facing * 8, -21), Color("26363a"), 2.0)
	draw_line(Vector2(-6, 15), Vector2(-9, 23), Color("344b50"), 5.0)
	draw_line(Vector2(6, 15), Vector2(9, 23), Color("344b50"), 5.0)
	if gun_drawn:
		draw_set_transform(Vector2(facing * 8.0, -13.0), 0.0, Vector2(facing, 1.0))
		draw_rect(Rect2(0.0, 0.0, 26.0, 9.0), Color("#7c8d87"), true)
		draw_rect(Rect2(21.0, 2.0, 9.0, 5.0), Color("#e4d59d"), true)
		draw_set_transform(Vector2.ZERO)
		if attack_flash > 0.0:
			draw_circle(Vector2(facing * 43.0, -9.0), 5.0, Color("#f2d18c"))
