extends Node2D

const PlayerScript = preload("res://player.gd")
const NpcScript = preload("res://npc.gd")
const CoinScript = preload("res://coin.gd")
const EnemyScript = preload("res://enemy.gd")
const AreaMapScript = preload("res://area_map.gd")
const AREA_A_BACKGROUND = preload("res://background_a.png")
const AREA_A_PLATFORMS = preload("res://platforms_a.png")
const TUNNEL_DOOR_TEXTURE = preload("res://tunnel_door.png")

const AREA_IDS := ["A", "B", "C", "D", "E", "F"]
const AREA_LEVELS := [0, 1, 1, 2, 2, 2]
const FLOOR_RATIO := 0.83

var screen_size := Vector2(1280.0, 720.0)
var floor_y := 598.0
var player: Player
var camera: Camera2D
var room_root: Node2D
var hud: CanvasLayer
var status_label: Label
var coin_label: Label
var make_weapon_button: Button
var inventory_status_label: Label
var region_label: Label
var dialogue_label: Label
var name_entry: LineEdit
var hint_label: Label
var map_panel: PanelContainer
var inventory_panel: PanelContainer
var area_map: Control
var area_npc: Node2D
var current_area := "A"
var active_tunnels: Array[Dictionary] = []
var area_a_tunnel_unlocked := false
var area_a_conversation_done := false
var area_a_npc_departed := false
var area_a_enemy_defeated := false
var area_a_collected_coins: Dictionary = {}
var area_a_coins_collected := 0
var area_a_gun_made := false
var area_b_enemies_remaining := 0
var transition_pending := false
var message_timer := 0.0

func _ready() -> void:
	screen_size = get_viewport_rect().size
	floor_y = screen_size.y * FLOOR_RATIO
	camera = Camera2D.new()
	camera.position = screen_size * 0.5
	add_child(camera)
	camera.make_current()
	_build_room("A")
	_build_player()
	_build_hud()
	player.health_changed.connect(_on_health_changed)
	player.coins_changed.connect(_on_player_coins_changed)
	player.died.connect(_on_player_died)
	player.message_requested.connect(_show_message)
	player.interaction_requested.connect(_on_interaction_requested)
	_on_health_changed(player.health, player.max_health)
	_update_area_label()
	_update_area_a_ui()

func _process(delta: float) -> void:
	message_timer = maxf(0.0, message_timer - delta)
	if message_timer == 0.0 and not name_entry.visible:
		dialogue_label.visible = false
	_update_hint()
	if Input.is_action_just_pressed("open_map"):
		map_panel.visible = not map_panel.visible
		inventory_panel.visible = false
	if Input.is_action_just_pressed("open_inventory"):
		inventory_panel.visible = not inventory_panel.visible
		map_panel.visible = false
	if Input.is_action_just_pressed("ui_cancel"):
		map_panel.visible = false
		inventory_panel.visible = false
	if not transition_pending:
		_check_horizontal_exit()
		_bound_player_to_area()
	if current_area == "B":
		var player_stair_y := _area_b_ground_height(player.global_position.x) - 23.0
		if player.global_position.y > player_stair_y:
			player.global_position.y = player_stair_y
			if player.velocity.y > 0.0:
				player.velocity.y = 0.0
	if player.global_position.y > floor_y + 90.0:
		player.global_position = Vector2(screen_size.x * 0.5, floor_y - 24.0)
		player.velocity = Vector2.ZERO

func _build_player() -> void:
	player = PlayerScript.new()
	player.name = "Player"
	player.position = Vector2(screen_size.x * 0.5, floor_y - 24.0)
	player.z_index = 6
	player.collision_layer = 2
	player.collision_mask = 1
	var collider := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 12.0
	capsule.height = 46.0
	collider.shape = capsule
	player.add_child(collider)
	add_child(player)

func _build_room(area_id: String) -> void:
	current_area = area_id
	active_tunnels.clear()
	if is_instance_valid(room_root):
		room_root.queue_free()
	area_npc = null
	room_root = Node2D.new()
	room_root.name = "CurrentArea"
	add_child(room_root)
	var level := _level_for_area(area_id)
	if area_id == "B":
		_add_area_b_v_ground()
	else:
		var floor_body := StaticBody2D.new()
		floor_body.position = Vector2(screen_size.x * 0.5, floor_y + 75.0)
		_add_rectangle_collision(floor_body, Vector2(screen_size.x + 160.0, 150.0))
		_add_rectangle_art(floor_body, Vector2(screen_size.x + 160.0, 150.0), Color("#40554d"), Color("#91a77e"))
		room_root.add_child(floor_body)
	# Low ledges are reachable by a jump and vary from area to area.
	var platform_data := _platforms_for_area(area_id)
	for platform in platform_data:
		var body := StaticBody2D.new()
		body.position = Vector2(platform["x"], platform["top"] + 10.0)
		_add_rectangle_collision(body, Vector2(platform["width"], 20.0))
		_add_rectangle_art(body, Vector2(platform["width"], 20.0), Color("#4b6154"), Color("#a0ad7f"))
		room_root.add_child(body)
	if area_id == "A":
		# Keep the floor and ledge collisions, but draw the supplied background
		# over their placeholder art so characters appear on the background.
		_add_fullscreen_art(room_root, AREA_A_BACKGROUND, "AreaABackground")
	_add_area_tunnels(area_id)
	if area_id == "A":
		_add_fullscreen_art(room_root, AREA_A_PLATFORMS, "AreaAPlatformArt")
	if area_id == "A":
		_add_area_coins()
		if not area_a_conversation_done:
			_add_area_npc()
		if not area_a_enemy_defeated:
			_spawn_area_a_enemy()
	elif area_id == "B":
		_spawn_area_b_enemies()
	_update_area_a_ui()
	queue_redraw()

func _add_area_npc() -> void:
	area_npc = Node2D.new()
	area_npc.name = "NewcomerNPC"
	area_npc.set_script(NpcScript)
	area_npc.position = Vector2(screen_size.x * 0.66, floor_y - 24.0)
	area_npc.connect("dialogue_changed", _show_message)
	area_npc.connect("name_requested", _on_npc_name_requested)
	area_npc.connect("dialogue_finished", _on_npc_dialogue_finished)
	area_npc.connect("npc_departed", _on_area_a_npc_departed)
	room_root.add_child(area_npc)

func _add_fullscreen_art(parent: Node2D, texture: Texture2D, node_name: String) -> void:
	var art := Sprite2D.new()
	art.name = node_name
	art.texture = texture
	art.position = screen_size * 0.5
	art.scale = Vector2(screen_size.x / texture.get_width(), screen_size.y / texture.get_height())
	parent.add_child(art)

func _add_area_coins() -> void:
	var placements := [
		Vector2(screen_size.x * 0.24, floor_y - 78.0 - 18.0),
		Vector2(screen_size.x * 0.91, floor_y - 19.0),
	Vector2(screen_size.x * 0.64, floor_y - 145.0 - 18.0),
		Vector2(screen_size.x * 0.51, floor_y - 78.0 - 18.0),
		Vector2(screen_size.x * 0.77, floor_y - 78.0 - 18.0)
	]
	for coin_id in range(placements.size()):
		if area_a_collected_coins.has(coin_id):
			continue
		var coin := Area2D.new()
		coin.set_script(CoinScript)
		coin.set("coin_id", coin_id)
		coin.position = placements[coin_id]
		coin.collision_layer = 0
		coin.collision_mask = 2
		var collision := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 16.0
		collision.shape = circle
		coin.add_child(collision)
		coin.connect("collected", _on_area_a_coin_collected)
		room_root.add_child(coin)

func _spawn_area_a_enemy() -> void:
	if current_area != "A" or area_a_enemy_defeated:
		return
	if is_instance_valid(room_root.get_node_or_null("AreaAEnemy")):
		return
	var enemy := CharacterBody2D.new()
	enemy.name = "AreaAEnemy"
	enemy.set_script(EnemyScript)
	enemy.position = Vector2(screen_size.x * 0.16 + 80.0, floor_y - 31.0)
	enemy.z_index = 6
	enemy.set("patrol_only", true)
	enemy.collision_layer = 1
	enemy.collision_mask = 3
	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 30.0
	collision.shape = circle
	enemy.add_child(collision)
	enemy.connect("defeated", _on_area_a_enemy_defeated)
	room_root.add_child(enemy)

func _add_rectangle_collision(body: StaticBody2D, size: Vector2) -> void:
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	collision.shape = rectangle
	body.add_child(collision)

func _add_rectangle_art(parent: Node2D, size: Vector2, body_color: Color, top_color: Color) -> void:
	var art := Polygon2D.new()
	art.polygon = PackedVector2Array([Vector2(-size.x * 0.5, -size.y * 0.5), Vector2(size.x * 0.5, -size.y * 0.5), Vector2(size.x * 0.5, size.y * 0.5), Vector2(-size.x * 0.5, size.y * 0.5)])
	art.color = body_color
	parent.add_child(art)
	var top := Polygon2D.new()
	top.polygon = PackedVector2Array([Vector2(-size.x * 0.5, -size.y * 0.5 - 5.0), Vector2(size.x * 0.5, -size.y * 0.5 - 5.0), Vector2(size.x * 0.5, -size.y * 0.5 + 5.0), Vector2(-size.x * 0.5, -size.y * 0.5 + 5.0)])
	top.color = top_color
	parent.add_child(top)

func _add_boundary_wall(parent: Node2D, x: float) -> void:
	var wall := StaticBody2D.new()
	wall.position = Vector2(x, floor_y * 0.5)
	_add_rectangle_collision(wall, Vector2(36.0, floor_y))
	_add_rectangle_art(wall, Vector2(36.0, floor_y), Color("#40554d"), Color("#40554d"))
	parent.add_child(wall)

func _platforms_for_area(area_id: String) -> Array:
	var center := screen_size.x * 0.5
	var low := floor_y - 78.0
	match area_id:
		"A": return [
			{"x": center * 0.48, "top": low, "width": 150.0},
			{"x": center * 0.75, "top": floor_y - 145.0, "width": 142.0},
			{"x": center * 1.02, "top": low, "width": 142.0},
			{"x": center * 1.28, "top": floor_y - 145.0, "width": 142.0},
			{"x": center * 1.55, "top": low, "width": 150.0}
		]
		_: return []

func _area_b_ground_points() -> PackedVector2Array:
	var high_y := floor_y - 221.0
	var middle_y := floor_y - 154.0
	var low_y := floor_y - 87.0
	var valley_y := floor_y - 20.0
	return PackedVector2Array([
		Vector2(0.0, high_y),
		Vector2(screen_size.x * 0.155, high_y),
		Vector2(screen_size.x * 0.155, middle_y),
		Vector2(screen_size.x * 0.265, middle_y),
		Vector2(screen_size.x * 0.265, low_y),
		Vector2(screen_size.x * 0.375, low_y),
		Vector2(screen_size.x * 0.375, valley_y),
		Vector2(screen_size.x * 0.625, valley_y),
		Vector2(screen_size.x * 0.625, low_y),
		Vector2(screen_size.x * 0.735, low_y),
		Vector2(screen_size.x * 0.735, middle_y),
		Vector2(screen_size.x * 0.845, middle_y),
		Vector2(screen_size.x * 0.845, high_y),
		Vector2(screen_size.x, high_y)
	])

func _area_b_ground_height(x: float) -> float:
	var points := _area_b_ground_points()
	var clamped_x := clampf(x, 0.0, screen_size.x)
	for index in range(points.size() - 1):
		var start := points[index]
		var finish := points[index + 1]
		if clamped_x <= finish.x:
			var span := finish.x - start.x
			var t := 0.0 if span <= 0.0 else (clamped_x - start.x) / span
			return lerpf(start.y, finish.y, t)
	return points[points.size() - 1].y

func _add_area_b_v_ground() -> void:
	var ground_polygon := _area_b_ground_points()
	ground_polygon.append(Vector2(screen_size.x, screen_size.y + 200.0))
	ground_polygon.append(Vector2(0.0, screen_size.y + 200.0))
	var ground := StaticBody2D.new()
	ground.name = "AreaBVGround"
	var collision := CollisionPolygon2D.new()
	collision.build_mode = CollisionPolygon2D.BUILD_SOLIDS
	collision.polygon = ground_polygon
	ground.add_child(collision)
	var art := Polygon2D.new()
	art.polygon = ground_polygon
	art.color = Color("#40554d")
	ground.add_child(art)
	var edge := Line2D.new()
	edge.points = _area_b_ground_points()
	edge.width = 8.0
	edge.default_color = Color("#91a77e")
	ground.add_child(edge)
	room_root.add_child(ground)

func _spawn_area_b_enemies() -> void:
	area_b_enemies_remaining = 2
	for enemy_index in range(2):
		var enemy := CharacterBody2D.new()
		enemy.name = "AreaBEnemy%d" % (enemy_index + 1)
		enemy.set_script(EnemyScript)
		var spawn_x := screen_size.x * (0.21 if enemy_index == 0 else 0.79)
		enemy.position = Vector2(spawn_x, _area_b_ground_height(spawn_x) - 30.0)
		enemy.z_index = 6
		enemy.set("area_b_roamer", true)
		enemy.set("move_speed", 90.0)
		enemy.set("patrol_direction", -1.0 if enemy_index == 0 else 1.0)
		enemy.set("roam_min_x", 40.0)
		enemy.set("roam_max_x", screen_size.x - 40.0)
		enemy.set("roam_floor_points", _area_b_ground_points())
		enemy.set("slime_drop_interval", 0.55)
		enemy.set("movement_start_delay", 2.0 if enemy_index == 0 else 6.0)
		enemy.collision_layer = 1
		enemy.collision_mask = 3
		var collision := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 30.0
		collision.shape = circle
		enemy.add_child(collision)
		enemy.connect("defeated", _on_area_b_enemy_defeated)
		room_root.add_child(enemy)

func _add_area_tunnels(area_id: String) -> void:
	var center_y := floor_y - 24.0
	match area_id:
		"A": _add_tunnel("B", Vector2(screen_size.x * 0.16, center_y))
		"B":
			var door_x := screen_size.x * 0.5
			var door_ground_y := floor_y - 20.0
			_add_tunnel("A", Vector2(door_x, door_ground_y - 24.0), door_ground_y)
		"C": _add_tunnel("D", Vector2(screen_size.x * 0.78, center_y))
		"D": _add_tunnel("C", Vector2(screen_size.x * 0.16, center_y))
		"F": _add_tunnel("A", Vector2(screen_size.x * 0.5, center_y))

func _add_tunnel(target_area: String, at: Vector2, door_ground_y: float = -1.0) -> void:
	active_tunnels.append({"to": target_area, "position": at})
	var door_frame := Sprite2D.new()
	door_frame.texture = TUNNEL_DOOR_TEXTURE
	door_frame.region_enabled = true
	door_frame.region_rect = Rect2(163.0, 516.0, 85.0, 82.0)
	var frame_ground_y := floor_y if door_ground_y < 0.0 else door_ground_y
	door_frame.position = Vector2(at.x, frame_ground_y - 41.0)
	door_frame.z_index = 5
	room_root.add_child(door_frame)
	var sign := Label.new()
	sign.text = "TUNNEL  →  %s" % target_area
	sign.position = Vector2(at.x - 90.0, at.y - 116.0)
	sign.size = Vector2(180.0, 26.0)
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.add_theme_font_size_override("font_size", 15)
	sign.add_theme_color_override("font_color", Color("#f2d18d"))
	room_root.add_child(sign)

func _check_horizontal_exit() -> void:
	var target := ""
	var destination_x := 0.0
	if player.global_position.x >= screen_size.x - 24.0:
		match current_area:
			"B": target = "C"
			"D": target = "E"
			"E": target = "F"
		if target != "":
			destination_x = 38.0
	elif player.global_position.x <= 24.0:
		match current_area:
			"C": target = "B"
			"E": target = "D"
			"F": target = "E"
		if target != "":
			destination_x = screen_size.x - 38.0
	if target != "":
		if current_area == "B" and area_b_enemies_remaining > 0:
			if message_timer <= 0.0:
				_show_message("Defeat both Area B enemies before leaving!")
			return
		transition_pending = true
		call_deferred("_travel_to", target, destination_x)

func _bound_player_to_area() -> void:
	var min_x := 25.0
	var max_x := screen_size.x - 25.0
	if player.global_position.x < min_x:
		player.global_position.x = min_x
		if player.velocity.x < 0.0:
			player.velocity.x = 0.0
	if player.global_position.x > max_x:
		player.global_position.x = max_x
		if player.velocity.x > 0.0:
			player.velocity.x = 0.0

func _on_interaction_requested() -> void:
	if is_instance_valid(make_weapon_button) and make_weapon_button.visible:
		_craft_area_a_gun()
		return
	var nearest := _nearest_tunnel()
	if nearest.is_empty() or player.global_position.distance_to(nearest["position"]) > 100.0:
		_show_message("Move close to a tunnel entrance and press Enter.")
		return
	if current_area == "B" and area_b_enemies_remaining > 0:
		_show_message("Defeat both Area B enemies before leaving!")
		return
	if current_area == "A" and nearest["to"] == "B" and not area_a_tunnel_unlocked:
		_show_message("Talk to the newcomer before entering this tunnel.")
		return
	if current_area == "A" and nearest["to"] == "B" and not area_a_npc_departed:
		_show_message("Wait for the newcomer to leave.")
		return
	transition_pending = true
	call_deferred("_travel_to", nearest["to"], _tunnel_spawn_x(nearest["to"]))

func _on_npc_dialogue_finished() -> void:
	area_a_conversation_done = true
	area_a_tunnel_unlocked = true
	if is_instance_valid(area_npc):
		area_npc.call("leave_to_right", screen_size.x + 60.0, 3.0)

func _on_area_a_npc_departed() -> void:
	area_a_npc_departed = true
	if current_area == "A":
		_spawn_area_a_enemy()

func _on_area_a_coin_collected(coin_id: int) -> void:
	if area_a_collected_coins.has(coin_id):
		return
	area_a_collected_coins[coin_id] = true
	area_a_coins_collected = area_a_collected_coins.size()
	_update_area_a_ui()
	if area_a_coins_collected < 5:
		_show_message("Scrap metal: %d / 5" % area_a_coins_collected)
	else:
		_show_message("All 5 scrap metal pieces collected! Make a weapon.")

func _on_area_a_enemy_defeated() -> void:
	area_a_enemy_defeated = true

func _on_area_b_enemy_defeated() -> void:
	area_b_enemies_remaining = maxi(0, area_b_enemies_remaining - 1)
	if area_b_enemies_remaining == 0 and current_area == "B":
		_show_message("Area B clear! You can leave now.")
	elif current_area == "B":
		_show_message("Area B enemies remaining: %d" % area_b_enemies_remaining)

func _on_player_died() -> void:
	if current_area != "A":
		return
	area_a_collected_coins.clear()
	area_a_coins_collected = 0
	area_a_gun_made = false
	player.lock_gun()
	player.reset_coins()
	if is_instance_valid(inventory_status_label):
		inventory_status_label.text = "Gun not crafted. Collect all 5 scrap metal pieces in Area A."
	_update_area_a_ui()
	call_deferred("_respawn_area_a_coins")
	_show_message("You were defeated. Recollect all 5 scrap metal pieces!")

func _respawn_area_a_coins() -> void:
	if current_area != "A" or not is_instance_valid(room_root):
		return
	for child in room_root.get_children():
		if child.is_in_group("coins"):
			room_root.remove_child(child)
			child.queue_free()
	_add_area_coins()

func _on_player_coins_changed(total: int) -> void:
	if is_instance_valid(coin_label) and current_area == "A":
		coin_label.text = "SCRAP METAL  %d / 5" % area_a_coins_collected

func _craft_area_a_gun() -> void:
	if area_a_gun_made or area_a_coins_collected < 5:
		return
	area_a_gun_made = true
	player.unlock_gun()
	_update_area_a_ui()
	if is_instance_valid(inventory_status_label):
		inventory_status_label.text = "Gun crafted! Press G to draw it, then J or left click to fire."
	_show_message("Congradulations! You have gained a gun :)\nPress G to draw gun")

func _update_area_a_ui() -> void:
	if is_instance_valid(coin_label):
		coin_label.visible = current_area == "A"
		coin_label.text = "SCRAP METAL  %d / 5" % area_a_coins_collected
	if is_instance_valid(make_weapon_button):
		make_weapon_button.visible = area_a_coins_collected >= 5 and not area_a_gun_made
	if is_instance_valid(player):
		player.craft_weapon_available = is_instance_valid(make_weapon_button) and make_weapon_button.visible

func _on_npc_name_requested() -> void:
	name_entry.visible = true
	name_entry.clear()
	name_entry.grab_focus()
	player.set_physics_process(false)

func _on_player_name_submitted(value: String) -> void:
	if is_instance_valid(area_npc):
		area_npc.call("enter_name", value)
	name_entry.visible = false
	name_entry.release_focus()
	# Enter submitted the name; require a fresh key press to advance dialogue.
	player.ignore_interaction_until_released = true
	player.set_physics_process(true)

func _nearest_tunnel() -> Dictionary:
	var nearest: Dictionary = {}
	var best_distance := INF
	for tunnel in active_tunnels:
		var distance: float = player.global_position.distance_to(tunnel["position"])
		if distance < best_distance:
			best_distance = distance
			nearest = tunnel
	return nearest

func _tunnel_spawn_x(area_id: String) -> float:
	var tunnel_x_ratio := 0.16
	if area_id == "B":
		return screen_size.x * 0.5
	if area_id == "C":
		tunnel_x_ratio = 0.78
	elif area_id == "F":
		tunnel_x_ratio = 0.5
	# Place the player just to the right of the destination entrance.
	return minf(screen_size.x - 40.0, screen_size.x * tunnel_x_ratio + 48.0)

func _travel_to(target_area: String, spawn_x: float) -> void:
	var carried_gun := player.has_gun
	var carried_gun_drawn := player.gun_drawn
	_build_room(target_area)
	if target_area == "B" and not carried_gun:
		player.unlock_gun()
		if is_instance_valid(inventory_status_label):
			inventory_status_label.text = "Gun acquired. Press G to draw it."
		_show_message("You found a gun. Press G to draw it.")
	else:
		player.has_gun = carried_gun
		player.gun_drawn = carried_gun and carried_gun_drawn
	var spawn_y := floor_y - 24.0
	if target_area == "B":
		spawn_y = floor_y - 20.0 - 24.0
	player.global_position = Vector2(spawn_x, spawn_y)
	player.velocity = Vector2.ZERO
	_update_area_label()
	transition_pending = false

func _level_for_area(area_id: String) -> int:
	return AREA_LEVELS[AREA_IDS.find(area_id)]

func _update_area_label() -> void:
	region_label.text = "AREA %s  ·  LEVEL %d" % [current_area, _level_for_area(current_area)]
	if area_map:
		area_map.set("current_area", current_area)
		area_map.queue_redraw()

func _update_hint() -> void:
	if current_area == "A" and not area_a_conversation_done and is_instance_valid(area_npc) and player.global_position.distance_to(area_npc.global_position) < 105.0:
		hint_label.text = "Enter  Talk / continue conversation"
		return
	var nearest := _nearest_tunnel()
	if not nearest.is_empty() and player.global_position.distance_to(nearest["position"]) < 112.0:
		hint_label.text = "Enter  Tunnel to Area %s" % nearest["to"]
	else:
		hint_label.text = "← / → Travel same-level  ·  Enter Interact  ·  M Map"

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	status_label = _label("♥ ♥ ♥ ♥ ♥", 19, Color("#f6ecd6"))
	status_label.position = Vector2(22.0, 18.0)
	root.add_child(status_label)
	make_weapon_button = Button.new()
	make_weapon_button.text = "MAKE A WEAPON"
	make_weapon_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	make_weapon_button.offset_left = -120.0
	make_weapon_button.offset_right = 120.0
	make_weapon_button.offset_top = 76.0
	make_weapon_button.offset_bottom = 122.0
	make_weapon_button.add_theme_font_size_override("font_size", 18)
	make_weapon_button.visible = false
	make_weapon_button.pressed.connect(_craft_area_a_gun)
	root.add_child(make_weapon_button)
	region_label = _label("", 22, Color("#fff0cf"))
	region_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	region_label.offset_top = 20.0
	region_label.offset_bottom = 56.0
	region_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(region_label)
	dialogue_label = _label("", 17, Color("#fff4dc"))
	dialogue_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_label.offset_left = 130.0
	dialogue_label.offset_right = -130.0
	dialogue_label.offset_top = -94.0
	dialogue_label.offset_bottom = -42.0
	dialogue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialogue_label.add_theme_stylebox_override("normal", _panel_style(Color("#172a32"), 0.94))
	dialogue_label.visible = false
	root.add_child(dialogue_label)
	name_entry = LineEdit.new()
	name_entry.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	name_entry.offset_left = -190.0
	name_entry.offset_right = 190.0
	name_entry.offset_top = -154.0
	name_entry.offset_bottom = -112.0
	name_entry.placeholder_text = "Enter your name, then press Enter"
	name_entry.max_length = 24
	name_entry.visible = false
	name_entry.z_index = 2
	name_entry.text_submitted.connect(_on_player_name_submitted)
	root.add_child(name_entry)
	hint_label = _label("", 14, Color("#fff0cf"))
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_label.offset_top = -38.0
	hint_label.offset_bottom = -14.0
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint_label)
	map_panel = _make_map_overlay(root)
	inventory_panel = _make_overlay(root, "Wayfarer Satchel", "Gun not crafted. Collect all 5 scrap metal pieces in Area A.\nJ / left click fires after crafting.\n\nPress I or Esc to close.")
	_update_area_a_ui()
	map_panel.visible = false
	inventory_panel.visible = false

func _make_map_overlay(parent: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -385.0
	panel.offset_right = 385.0
	panel.offset_top = -260.0
	panel.offset_bottom = 260.0
	panel.add_theme_stylebox_override("panel", _panel_style(Color("#172a32"), 0.98))
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 8)
	panel.add_child(stack)
	var title := _label("AREA MAP", 22, Color("#f2cf8d"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)
	area_map = Control.new()
	area_map.set_script(AreaMapScript)
	area_map.custom_minimum_size = Vector2(710.0, 360.0)
	stack.add_child(area_map)
	var legend := _label("Gold dashed arrows are tunnels. Green arrows are horizontal paths.\nLevel numbers show the layout. Press M or Esc to close.", 13, Color("#c3cabb"))
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(legend)
	parent.add_child(panel)
	return panel

func _make_overlay(parent: Control, title_text: String, body_text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -220.0
	panel.offset_right = 220.0
	panel.offset_top = -150.0
	panel.offset_bottom = 150.0
	panel.add_theme_stylebox_override("panel", _panel_style(Color("#172a32"), 0.97))
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)
	var title := _label(title_text, 26, Color("#f2cf8d"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var body := _label(body_text, 16, Color("#e3e4d6"))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(body)
	if title_text == "Wayfarer Satchel":
		inventory_status_label = body
	parent.add_child(panel)
	return panel

func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _panel_style(color: Color, alpha: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.r, color.g, color.b, alpha)
	style.border_color = Color("#84947d")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style

func _on_health_changed(current: int, maximum: int) -> void:
	var hearts := ""
	for index in range(maximum):
		hearts += "♥ " if index < current else "♡ "
	status_label.text = hearts.strip_edges()

func _show_message(text: String) -> void:
	dialogue_label.text = text
	dialogue_label.visible = true
	message_timer = 2.6

func _draw() -> void:
	var palettes := [Color("#263c43"), Color("#30483e"), Color("#29474a"), Color("#393d42"), Color("#49433c"), Color("#293747")]
	var colors: Color = palettes[AREA_IDS.find(current_area)]
	draw_rect(Rect2(Vector2.ZERO, screen_size), colors, true)
	var horizon := floor_y - 42.0
	for ridge in range(5):
		var x := float(ridge) * screen_size.x * 0.28 - screen_size.x * 0.12
		var peak := horizon - screen_size.y * (0.22 + float((ridge * 7) % 13) / 100.0)
		var ridge_color := colors.lightened(0.1 + float(ridge % 2) * 0.035)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 250.0, floor_y), Vector2(x + 35.0, peak), Vector2(x + 330.0, floor_y)]), ridge_color)
	for detail in range(27):
		var x := float(detail) * screen_size.x / 26.0
		var y := floor_y - 25.0 - float((detail * 31) % 105)
		draw_line(Vector2(x, floor_y - 9.0), Vector2(x - 5.0, floor_y - 28.0), Color("#829776"), 2.0)
		draw_line(Vector2(x, floor_y - 16.0), Vector2(x + 7.0, floor_y - 25.0), Color("#829776"), 2.0)
		draw_circle(Vector2(x + 20.0, y), 3.0, Color("#c4a978"))
	for tunnel in active_tunnels:
		var at: Vector2 = tunnel["position"]
		draw_rect(Rect2(at.x - 27.0, floor_y - 63.0, 54.0, 63.0), Color("#1c2c32"), true)
		draw_arc(Vector2(at.x, floor_y), 34.0, PI, TAU, 24, Color("#d0b77f"), 4.0, true)
		draw_line(Vector2(at.x - 34.0, floor_y), Vector2(at.x - 34.0, floor_y - 6.0), Color("#d0b77f"), 4.0)
		draw_line(Vector2(at.x + 34.0, floor_y), Vector2(at.x + 34.0, floor_y - 6.0), Color("#d0b77f"), 4.0)
