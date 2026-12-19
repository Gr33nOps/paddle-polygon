extends RefCounted
## Clean polygon shapes for the menus. Outlines are drawn as solid filled
## shapes with mitred corners (two edges meet in one sharp point, with no
## notch or overlap), and the darker band under a button or tag is a real
## solid side: the outline of the shape and the same shape moved down,
## wrapped together, so it joins the face at its widest points.


## Fills a solid shape with smooth edges: a 1 px antialiased line round the
## outside softens the stair steps on slanted edges (on every renderer, with
## no multisampling needed). Only for opaque colours.
static func fill(canvas: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	canvas.draw_colored_polygon(points, color)
	var loop := points.duplicate()
	loop.append(points[0])
	canvas.draw_polyline(loop, color, 1.0, true)


## The same, for a StyleBox drawing straight to the canvas item.
static func fill_rid(item: RID, points: PackedVector2Array, color: Color) -> void:
	RenderingServer.canvas_item_add_polygon(item, points, PackedColorArray([color]))
	var loop := points.duplicate()
	loop.append(points[0])
	RenderingServer.canvas_item_add_polyline(item, loop, PackedColorArray([color]), 1.0, true)


## A rectangle with its corners cut off by cut.
static func cut_rect(rect: Rect2, cut: float) -> PackedVector2Array:
	var p := rect.position
	var e := rect.end
	cut = minf(cut, minf(rect.size.x, rect.size.y) * 0.5)
	return PackedVector2Array([
		Vector2(p.x + cut, p.y), Vector2(e.x - cut, p.y), Vector2(e.x, p.y + cut), Vector2(e.x, e.y - cut),
		Vector2(e.x - cut, e.y), Vector2(p.x + cut, e.y), Vector2(p.x, e.y - cut), Vector2(p.x, p.y + cut)])


## A long hexagon: flat top and bottom, pointed ends. The shape of the
## paddles, the name tags, the text box and the line finale's hit zones.
static func pointed(rect: Rect2) -> PackedVector2Array:
	var p := rect.position
	var e := rect.end
	var cut := minf(rect.size.y, rect.size.x) * 0.5
	var middle := p.y + rect.size.y * 0.5
	return PackedVector2Array([
		Vector2(p.x + cut, p.y), Vector2(e.x - cut, p.y), Vector2(e.x, middle),
		Vector2(e.x - cut, e.y), Vector2(p.x + cut, e.y), Vector2(p.x, middle)])


## The solid side under a flat convex shape seen from slightly above: the
## shape and the shape moved down by depth, wrapped in one outline.
static func side(face: PackedVector2Array, depth: float) -> PackedVector2Array:
	var both := face.duplicate()
	for point in face:
		both.append(point + Vector2(0.0, depth))
	var hull := Geometry2D.convex_hull(both)
	hull.remove_at(hull.size() - 1)  # convex_hull repeats the first point
	return hull


## A convex shape grown outward by amount, keeping sharp (mitred) corners.
static func grow(face: PackedVector2Array, amount: float) -> PackedVector2Array:
	var grown := Geometry2D.offset_polygon(face, amount, Geometry2D.JOIN_MITER)
	return grown[0] if not grown.is_empty() else face


## Draws a line of the given width through points, closed into a loop or
## open, with mitred joints. Each piece is a quad that shares its ends with
## the next, so the corners meet exactly.
static func stroke(canvas: CanvasItem, points: PackedVector2Array, width: float, color: Color, closed: bool) -> void:
	var count := points.size()
	if count < 2:
		return
	var half := width * 0.5
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for index in count:
		var has_before := closed or index > 0
		var has_after := closed or index < count - 1
		var before := (points[index] - points[posmod(index - 1, count)]).normalized() if has_before else Vector2.ZERO
		var after := (points[(index + 1) % count] - points[index]).normalized() if has_after else Vector2.ZERO
		var along := (before + after).normalized() if has_before and has_after else (after if has_after else before)
		var normal := Vector2(-along.y, along.x)
		# Stretch the joint so the stroke keeps its width round the corner
		# (capped for very sharp corners).
		var edge := after if has_after else before
		var stretch := 1.0 / maxf(normal.dot(Vector2(-edge.y, edge.x)), 0.3)
		left.append(points[index] + normal * half * stretch)
		right.append(points[index] - normal * half * stretch)
	var pieces := count if closed else count - 1
	for index in pieces:
		var next := (index + 1) % count
		fill(canvas, PackedVector2Array([left[index], left[next], right[next], right[index]]), color)
