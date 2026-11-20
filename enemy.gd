extends CharacterBody2D

const ENEMY_TEXTURE := preload("res://enemy.png")
const PoisonSlimeScript := preload("res://poison_slime.gd")

signal defeated

@export var max_health := 3
@export var move_speed := 48.0
@export var patrol_only := false
@export var area_b_roamer := false
@export var roam_min_x := 34.0
@export var roam_max_x := 1246.0
@export var slime_drop_interval := 0.55
@export var movement_start_delay := 0.0

var health := 3
var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity"))
var attack_timer := 0.0
var hit_flash := 0.0
var patrol_direction := -1.0
var patrol_origin := 0.0
var enemy_sprite: Sprite2D
var slime_drop_timer := 0.0
var roam_floor_points := PackedVector2Array()
var movement_delay_remaining := 0.0

func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	patrol_origin = global_position.x
	enemy_sprite = Sprite2D.new()
	enemy_sprite.texture = ENEMY_TEXTURE
	# The visible artwork is about 64 px tall, twice the original 32 px enemy.
	enemy_sprite.scale = Vector2(0.105, 0.105)
	enemy_sprite.position = Vector2(0.0, 25.0)
	add_child(enemy_sprite)
	if area_b_roamer:
		slime_drop_timer = randf_range(0.1, slime_drop_interval)
		movement_delay_remaining = movement_start_delay

func _physics_process(delta: float) -> void:
	attack_timer = maxf(0.0, attack_timer - delta)
	hit_flash = maxf(0.0, hit_flash - delta)
	if is_instance_valid(enemy_sprite):
		enemy_sprite.modulate = Color("f4d17b") if hit_flash > 0.0 else Color.WHITE
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if area_b_roamer:
		if movement_delay_remaining > 0.0:
			movement_delay_remaining = maxf(0.0, movement_delay_remaining - delta)
			global_position.y = _roam_ground_y_at(global_position.x) - 30.0
			queue_redraw()
			return
		_update_area_b_roamer(delta, player)
		queue_redraw()
		return
	if patrol_only:
		var patrol_min := patrol_origin - 80.0
		var patrol_max := patrol_origin + 80.0
		var next_x := global_position.x + patrol_direction * move_speed * delta
		if next_x <= patrol_min:
			next_x = patrol_min
			patrol_direction = 1.0
		elif next_x >= patrol_max:
			next_x = patrol_max
			patrol_direction = -1.0
		global_position.x = next_x
		if player and absf(player.global_position.x - global_position.x) < 42.0 and absf(player.global_position.y - global_position.y) < 42.0 and attack_timer <= 0.0:
			player.call("take_damage", 1)
			attack_timer = 1.1
		queue_redraw()
		return
	if player and global_position.distance_to(player.global_position) < 190.0:
		patrol_direction = signf(player.global_position.x - global_position.x)
		if absf(player.global_position.x - global_position.x) > 38.0:
			velocity.x = patrol_direction * move_speed
		else:
			velocity.x = 0.0
			if attack_timer <= 0.0 and absf(player.global_position.y - global_position.y) < 55.0:
				player.call("take_damage", 1)
				attack_timer = 1.1
	else:
		if absf(global_position.x - patrol_origin) > 80.0:
			patrol_direction *= -1.0
		velocity.x = patrol_direction * move_speed * 0.55
	if not is_on_floor():
		velocity.y += gravity * delta
	move_and_slide()
	for collision_index in range(get_slide_collision_count()):
		var collider := get_slide_collision(collision_index).get_collider()
		if collider is Node2D and collider.is_in_group("player") and attack_timer <= 0.0:
			collider.call("take_damage", 1)
			attack_timer = 1.1
			break
	queue_redraw()

func _update_area_b_roamer(delta: float, player: Node2D) -> void:
	if player and absf(player.global_position.x - global_position.x) > 22.0:
		patrol_direction = signf(player.global_position.x - global_position.x)
	if global_position.x <= roam_min_x and patrol_direction < 0.0:
		patrol_direction = 1.0
	elif global_position.x >= roam_max_x and patrol_direction > 0.0:
		patrol_direction = -1.0

	var next_x := clampf(global_position.x + patrol_direction * move_speed * delta, roam_min_x, roam_max_x)
	var current_ground_y := _roam_ground_y_at(global_position.x)
	var next_ground_y := _roam_ground_y_at(next_x)
	var grounded := velocity.y >= 0.0 and global_position.y + 30.0 >= current_ground_y - 1.0
	var climbing_step := next_ground_y < current_ground_y - 1.0
	if grounded:
		global_position.y = current_ground_y - 30.0
		velocity.y = 0.0
	if grounded and climbing_step:
		# Jump only when climbing onto a higher stair tread.
		velocity.y = -430.0
	elif grounded and next_ground_y > current_ground_y + 1.0:
		# Drop naturally when stepping down into the V.
		velocity.y = 1.0
	if not (grounded and climbing_step):
		if not grounded and climbing_step and global_position.y + 30.0 > next_ground_y:
			# Stay at the riser until the jump clears its top.
			next_x = global_position.x
		global_position.x = next_x
	if velocity.y != 0.0:
		velocity.y += gravity * delta
		global_position.y += velocity.y * delta
		var destination_ground_y := _roam_ground_y_at(global_position.x)
		if velocity.y > 0.0 and global_position.y + 30.0 >= destination_ground_y:
			global_position.y = destination_ground_y - 30.0
			velocity.y = 0.0
	else:
		global_position.y = _roam_ground_y_at(global_position.x) - 30.0
	var safe_ground_y := _roam_ground_y_at(global_position.x) - 30.0
	if global_position.y > safe_ground_y:
		global_position.y = safe_ground_y
		if velocity.y > 0.0:
			velocity.y = 0.0

	if player and global_position.distance_to(player.global_position) < 52.0 and attack_timer <= 0.0:
		player.call("take_damage", 1)
		attack_timer = 0.9

	slime_drop_timer -= delta
	if slime_drop_timer <= 0.0:
		_leave_poison_slime()
		slime_drop_timer = slime_drop_interval

func _roam_ground_y_at(x: float) -> float:
	if roam_floor_points.size() < 2:
		return global_position.y + 30.0
	var clamped_x := clampf(x, roam_floor_points[0].x, roam_floor_points[roam_floor_points.size() - 1].x)
	for index in range(roam_floor_points.size() - 1):
		var start := roam_floor_points[index]
		var finish := roam_floor_points[index + 1]
		if clamped_x <= finish.x:
			var span := finish.x - start.x
			var amount := 0.0 if span <= 0.0 else (clamped_x - start.x) / span
			return lerpf(start.y, finish.y, amount)
	return roam_floor_points[roam_floor_points.size() - 1].y

func _leave_poison_slime() -> void:
	var slime := Area2D.new()
	slime.set_script(PoisonSlimeScript)
	slime.position = position + Vector2(0.0, 28.0)
	slime.z_index = 1
	slime.collision_layer = 0
	slime.collision_mask = 2
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(50.0, 12.0)
	collision.shape = shape
	slime.add_child(collision)
	get_parent().add_child(slime)

func take_damage(amount: int) -> void:
	health -= amount
	hit_flash = 0.16
	if health <= 0:
		defeated.emit()
		queue_free()
	queue_redraw()

func _draw() -> void:
	for i in range(max_health):
		if i < health:
			draw_circle(Vector2(-12 + i * 12, -48), 3, Color("d77662"))
