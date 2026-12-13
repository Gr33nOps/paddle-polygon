extends MeshInstance3D
## The court's walls: one low, solid bar along each side of the polygon.
## Neighbouring walls are cut at an angle so they meet in a clean corner,
## with no posts needed between them.

const Palette = preload("res://scripts/palette.gd")

## How far each wall reaches outward from the court's edge, and its height.
const WIDTH := 0.1
const HEIGHT := 0.06
## Brightness of the top and of the sides (matches the Blender models).
const SIDE := 0.64

var _points := PackedVector2Array()
var _colors: Array[Color] = []


## points are the corners in metres (x right, y toward the camera);
## colors[i] is the colour of the wall from corner i to corner i + 1.
func build(points: PackedVector2Array, colors: Array[Color]) -> void:
	if points == _points and colors == _colors:
		return
	_points = points.duplicate()
	_colors = colors.duplicate()
	var count := points.size()
	if count < 3:
		mesh = null
		return
	var middle := Vector2.ZERO
	for point in points:
		middle += point
	middle /= count

	# Outward direction of each wall. A wall squeezed to nothing (while the
	# court folds) borrows the direction from the middle to its corner.
	var normals: Array[Vector2] = []
	for index in count:
		var a := points[index]
		var b := points[(index + 1) % count]
		var along := b - a
		var normal := Vector2(along.y, -along.x).normalized() if along.length() > 0.0001 else (a - middle).normalized()
		if normal.dot((a + b) * 0.5 - middle) < 0.0:
			normal = -normal
		normals.append(normal)
	# Where the outer edges of two neighbouring walls meet.
	var outer := PackedVector2Array()
	for index in count:
		var before := normals[posmod(index - 1, count)]
		var after := normals[index]
		var miter := (before + after).normalized()
		var reach := WIDTH / maxf(miter.dot(after), 0.35)
		outer.append(points[index] + miter * reach)

	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in count:
		var next := (index + 1) % count
		if points[index].distance_to(points[next]) < 0.0001:
			continue
		var color: Color = colors[index] if index < colors.size() else Color.WHITE
		var a := _at(points[index], HEIGHT)
		var b := _at(points[next], HEIGHT)
		var oa := _at(outer[index], HEIGHT)
		var ob := _at(outer[next], HEIGHT)
		var down := Vector3(0.0, -HEIGHT, 0.0)
		var side := Color(color.r * SIDE, color.g * SIDE, color.b * SIDE)
		_quad(tool, a, b, ob, oa, color)
		_quad(tool, a + down, b + down, b, a, side)
		_quad(tool, oa, ob, ob + down, oa + down, side)
	mesh = tool.commit()


func _at(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, height, point.y)


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	tool.set_color(Palette.mesh_color(color))
	tool.set_normal(Vector3.UP)
	for corner in [a, b, c, a, c, d]:
		tool.add_vertex(corner)
