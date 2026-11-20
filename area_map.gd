extends Control

var current_area := "A"

const NODE_CENTERS := {
	"A": Vector2(355.0, 48.0),
	"B": Vector2(175.0, 158.0),
	"C": Vector2(535.0, 158.0),
	"D": Vector2(95.0, 292.0),
	"E": Vector2(355.0, 292.0),
	"F": Vector2(615.0, 292.0)
}
const AREA_LEVEL := {"A": 0, "B": 1, "C": 1, "D": 2, "E": 2, "F": 2}
const CARD_SIZE := Vector2(96.0, 56.0)

func _draw() -> void:
	# Gold dotted routes use tunnels; green routes are horizontal screen-edge exits.
	_draw_link("A", "B", true, true)
	_draw_link("B", "A", true, false)
	_draw_link("B", "C", false, true)
	_draw_link("C", "B", false, false)
	_draw_link("C", "D", true, true)
	_draw_link("D", "C", true, false)
	_draw_link("D", "E", false, true)
	_draw_link("E", "D", false, false)
	_draw_link("E", "F", false, true)
	_draw_link("F", "E", false, false)
	_draw_link("F", "A", true, false)

	for area_id in NODE_CENTERS:
		_draw_node(area_id, NODE_CENTERS[area_id])

func _draw_link(from_area: String, to_area: String, is_tunnel: bool, curve: bool) -> void:
	var start: Vector2 = NODE_CENTERS[from_area]
	var finish: Vector2 = NODE_CENTERS[to_area]
	var color := Color("#e2bd73") if is_tunnel else Color("#a9c495")
	if from_area == "F" and to_area == "A":
		# This requested wraparound connection is routed around the map perimeter.
		var points := [Vector2(663.0, 292.0), Vector2(690.0, 292.0), Vector2(690.0, 10.0), Vector2(355.0, 10.0)]
		for index in range(points.size() - 1):
			_draw_segment(points[index], points[index + 1], color, is_tunnel)
		var end_point := NODE_CENTERS["A"] - Vector2(0.0, CARD_SIZE.y * 0.5)
		var tangent: Vector2 = (end_point - points[points.size() - 1]).normalized()
		_draw_segment(points[points.size() - 1], end_point, color, is_tunnel)
		_draw_arrow_head(end_point, tangent, color)
		return
	var direction := (finish - start).normalized()
	var side := Vector2(-direction.y, direction.x)
	var offset := 6.0 if curve else -6.0
	var start_point := start + direction * 50.0 + side * offset
	var end_point := finish - direction * 52.0 + side * offset
	_draw_segment(start_point, end_point, color, is_tunnel)
	_draw_arrow_head(end_point, direction, color)

func _draw_segment(start: Vector2, finish: Vector2, color: Color, dotted: bool) -> void:
	if not dotted:
		draw_line(start, finish, color, 2.0, true)
		return
	var length := start.distance_to(finish)
	var direction := (finish - start).normalized()
	var offset := 0.0
	while offset < length:
		var segment_end := minf(offset + 7.0, length)
		draw_line(start + direction * offset, start + direction * segment_end, color, 3.0, true)
		offset += 13.0

func _draw_arrow_head(point: Vector2, direction: Vector2, color: Color) -> void:
	var unit := direction.normalized()
	var side := Vector2(-unit.y, unit.x)
	draw_line(point, point - unit * 9.0 + side * 4.5, color, 2.0, true)
	draw_line(point, point - unit * 9.0 - side * 4.5, color, 2.0, true)

func _draw_node(area_id: String, center: Vector2) -> void:
	var rect := Rect2(center - CARD_SIZE * 0.5, CARD_SIZE)
	var active := area_id == current_area
	var fill := Color("#8c7548") if active else Color("#263b3d")
	var border := Color("#f1d28f") if active else Color("#879a81")
	draw_rect(rect, fill, true)
	draw_rect(rect, border, false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(center.x - 45.0, center.y - 1.0), "AREA " + area_id, HORIZONTAL_ALIGNMENT_CENTER, 90.0, 16, Color("#fff1d0"))
	draw_string(ThemeDB.fallback_font, Vector2(center.x - 45.0, center.y + 19.0), "LEVEL %d" % AREA_LEVEL[area_id], HORIZONTAL_ALIGNMENT_CENTER, 90.0, 11, Color("#cbd3c0"))
