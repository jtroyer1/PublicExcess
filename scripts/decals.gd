extends Node2D
## Draws queued stains into a never-cleared viewport. The floor shader lights them (and makes the red ones wet).

var queue: Array = []


func _draw() -> void:
	for s in queue:
		var p: Vector2 = s[1]
		var r: float = s[2]
		var col: Color = s[3]
		match s[0]:
			0:  # scorch
				for i in 12:
					var o := Vector2.from_angle(randf() * TAU) * r * randf() * 0.6
					_blot(p + o, r * randf_range(0.2, 0.5), Color(0.03, 0.026, 0.022, 0.17))
				for i in 12:
					var a := randf() * TAU
					draw_line(p + Vector2.from_angle(a) * r * 0.25, p + Vector2.from_angle(a) * r * randf_range(0.6, 1.25), Color(0.03, 0.026, 0.022, 0.2), randf_range(1, 6))
			1:  # splat, with cast-off
				var a0 := randf() * TAU
				for i in 7:
					_blot(p + Vector2.from_angle(randf() * TAU) * r * 0.3 * randf(), r * randf_range(0.12, 0.36), Color(col, 0.7))
				for i in 14:
					var a := a0 + randf_range(-0.9, 0.9)
					var d := r * randf_range(0.5, 2.1)
					var q := p + Vector2.from_angle(a) * d
					draw_line(q, q + Vector2.from_angle(a) * r * randf_range(0.02, 0.25), Color(col, 0.75), randf_range(1.2, 4.5))
			2:  # litter
				for i in 10:
					draw_set_transform(p + Vector2.from_angle(randf() * TAU) * r * sqrt(randf()), randf() * TAU)
					draw_rect(Rect2(-4, -3, 8, 5), Color(0.62, 0.59, 0.5, 0.6))
				draw_set_transform(Vector2.ZERO)
			3:  # a pool, still spreading
				for i in 12:
					_blot(p + Vector2.from_angle(randf() * TAU) * r * 0.55 * randf() * Vector2(1.25, 0.8), r * randf_range(0.25, 0.55), Color(col, 0.6))
	queue.clear()


func _blot(p: Vector2, r: float, c: Color) -> void:
	var pts := PackedVector2Array()
	var o := randf() * 9.0
	for i in 11:
		pts.append(p + Vector2.from_angle(i * TAU / 11.0) * r * (0.78 + 0.22 * sin(i * 2.3 + o) + randf_range(-0.08, 0.08)))
	draw_colored_polygon(pts, c)
