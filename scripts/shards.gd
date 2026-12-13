extends Node3D
## Little low-poly shards that burst out of hits and knockouts, tumble, fall
## and shrink away.

const GRAVITY := 7.0

var _mesh: Mesh
var _base: StandardMaterial3D
var _materials := {}
var _live: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func setup(shard_mesh: Mesh, base_material: StandardMaterial3D) -> void:
	_mesh = shard_mesh
	_base = base_material


## Throws count shards out of a point (in metres), mostly upward and outward.
func burst(at: Vector3, color: Color, count: int, speed: float, life: float, size: float = 1.0) -> void:
	if _mesh == null:
		return
	for _i in count:
		var shard := MeshInstance3D.new()
		shard.mesh = _mesh
		shard.material_override = _material(color)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.position = at
		shard.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
		add_child(shard)
		var angle := _rng.randf() * TAU
		var direction := Vector3(cos(angle), _rng.randf_range(0.6, 1.6), sin(angle)).normalized()
		_live.append({
			"node": shard,
			"velocity": direction * speed * _rng.randf_range(0.55, 1.0),
			"spin": Vector3(_rng.randf_range(-9.0, 9.0), _rng.randf_range(-9.0, 9.0), _rng.randf_range(-9.0, 9.0)),
			"age": 0.0,
			"life": life * _rng.randf_range(0.75, 1.15),
			"size": size * _rng.randf_range(0.7, 1.3),
		})


func _process(delta: float) -> void:
	for index in range(_live.size() - 1, -1, -1):
		var shard: Dictionary = _live[index]
		var node: MeshInstance3D = shard["node"]
		shard["age"] += delta
		var left: float = 1.0 - shard["age"] / shard["life"]
		if left <= 0.0:
			node.queue_free()
			_live.remove_at(index)
			continue
		shard["velocity"].y -= GRAVITY * delta
		node.position += shard["velocity"] * delta
		node.rotation += shard["spin"] * delta
		node.scale = Vector3.ONE * shard["size"] * sqrt(left)


func _material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _materials.has(key):
		var material: StandardMaterial3D = _base.duplicate()
		material.albedo_color = color
		_materials[key] = material
	return _materials[key]
