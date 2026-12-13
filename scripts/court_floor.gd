extends MeshInstance3D
## The court's floor: a dark, flat polygon cut into low-poly triangles. Each
## wall's slice of the floor is very faintly tinted with that player's colour.
## The shape changes when players are knocked out, so it is built in code.

const Palette = preload("res://scripts/palette.gd")

## How many rows of triangles each slice is cut into.
const ROWS := 3

var _points := PackedVector2Array()
var _colors: Array[Color] = []


## points are the polygon's corners in metres (x right, y toward the camera);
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

	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in count:
		var a := points[side]
		var b := points[(side + 1) % count]
		var tint: Color = colors[side] if side < colors.size() else Palette.FLOOR
		for row in ROWS:
			for step in row + 1:
				var shade := _floor_color(tint, row, side * 97 + row * 13 + step * 2)
				_triangle(tool, [_grid(middle, a, b, row, step), _grid(middle, a, b, row + 1, step), _grid(middle, a, b, row + 1, step + 1)], shade)
				if step < row:
					shade = _floor_color(tint, row, side * 97 + row * 13 + step * 2 + 1)
					_triangle(tool, [_grid(middle, a, b, row, step), _grid(middle, a, b, row + 1, step + 1), _grid(middle, a, b, row, step + 1)], shade)
	mesh = tool.commit()


## Corner of the triangle grid inside one slice: row 0 is the middle.
func _grid(middle: Vector2, a: Vector2, b: Vector2, row: int, step: int) -> Vector3:
	var point := middle + (a - middle) * (float(row) / ROWS) + (b - a) * (float(step) / ROWS)
	return Vector3(point.x, 0.0, point.y)


func _floor_color(tint: Color, row: int, key: int) -> Color:
	var toward_wall := (row + 0.5) / ROWS
	var color := Palette.FLOOR.lerp(tint, 0.01 + 0.035 * toward_wall * toward_wall)
	return _jitter(color, key, 0.07)


func _triangle(tool: SurfaceTool, corners: Array, color: Color) -> void:
	tool.set_color(Palette.mesh_color(color))
	tool.set_normal(Vector3.UP)
	for corner in corners:
		tool.add_vertex(corner)


## A small, fixed change in brightness so neighbouring triangles read apart.
static func _jitter(color: Color, key: int, amount: float) -> Color:
	var noise := fposmod(sin(float(key) * 12.9898 + 78.233) * 43758.5453, 1.0)
	var factor := 1.0 + (noise * 2.0 - 1.0) * amount
	return Color(color.r * factor, color.g * factor, color.b * factor, 1.0)
