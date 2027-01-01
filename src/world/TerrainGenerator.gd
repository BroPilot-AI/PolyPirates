class_name TerrainGenerator extends Node
@export var resolution: int = 64
@export var size: float = 200.0
@export var height_scale: float = 15.0
@export var noise_scale: float = 0.05
@export var noise_seed: int = 0
@export var beach_level: float = 1.0
@export_range(10.0, 150.0, 1.0) var seabed_margin: float = 65.0
@export_range(-30.0, -2.0, 0.5) var deep_seabed_height: float = -8.0
@export var settlement_center := Vector2.ZERO
@export var settlement_radius: float = 0.0
@export var settlement_height: float = 2.4
var _noise: FastNoiseLite
## Cached vertex heights matching generate_terrain_mesh so props sit on the
## actual triangle mesh instead of continuous noise peaks between samples.
var _height_cache: PackedFloat32Array = PackedFloat32Array()
var _half: float = 0.0
var _step: float = 1.0
var _cache_ready: bool = false
## Shared by the hull depth index and foundation builder for this voyage.
var surface_grid: RefCounted

func _ready() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = noise_seed
	_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 4
	_noise.fractal_lacunarity = 2.0
	_noise.fractal_gain = 0.5
	_noise.frequency = noise_scale

func get_height(x: float, z: float) -> float:
	var dist := Vector2(x, z).length()
	var radius := size * 0.45
	if dist >= radius:
		var shelf_blend := smoothstep(radius, radius + seabed_margin, dist)
		return lerpf(-0.5, deep_seabed_height, shelf_blend)
	var falloff := 1.0 - smoothstep(radius * 0.6, radius, dist)
	var noise_val := _noise.get_noise_2d(x, z) * height_scale
	var land_height := maxf(beach_level, falloff * noise_val)
	var shoreline_blend := smoothstep(radius * 0.82, radius, dist)
	var result := lerpf(land_height, -0.5, shoreline_blend)
	if settlement_radius > 0.0:
		var town_distance := Vector2(x, z).distance_to(settlement_center)
		var plateau_weight := 1.0 - smoothstep(settlement_radius * 0.72, settlement_radius, town_distance)
		result = lerpf(result, settlement_height, plateau_weight)
	return result

func smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Height of the authored terrain mesh at island-local (mesh_x, mesh_z).
## Mesh vertices are stored as (x, get_height(x, z_noise), -z_noise), so the
## mesh Z axis is inverted relative to the noise sample axis.
func sample_surface_height(mesh_x: float, mesh_z: float) -> float:
	if not _cache_ready or _height_cache.size() != resolution * resolution:
		_ensure_height_cache()
	if surface_grid != null:
		return surface_grid.height(mesh_x, mesh_z)
	var noise_x := mesh_x
	var noise_z := -mesh_z
	var fx := (noise_x + _half) / _step
	var fz := (noise_z + _half) / _step
	var ix0 := clampi(int(floor(fx)), 0, resolution - 1)
	var iz0 := clampi(int(floor(fz)), 0, resolution - 1)
	var ix1 := mini(ix0 + 1, resolution - 1)
	var iz1 := mini(iz0 + 1, resolution - 1)
	var tx := clampf(fx - float(ix0), 0.0, 1.0)
	var tz := clampf(fz - float(iz0), 0.0, 1.0)
	# Read only the three corners of the collision triangle under this point.
	var row0 := iz0 * resolution
	var row1 := iz1 * resolution
	var h10 := _height_cache[row0 + ix1]
	var h01 := _height_cache[row1 + ix0]
	# generate_terrain_mesh splits each cell into two flat triangles along the
	# (ix+1,iz)->(ix,iz+1) diagonal, and that mesh becomes the physics collider.
	# Bilinear interpolation does not lie on those triangles, so props placed by
	# this sample floated above or sank into the ground the player walks on.
	# Interpolate across the same triangle the collider actually presents.
	if tx + tz <= 1.0:
		var h00 := _height_cache[row0 + ix0]
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	var h11 := _height_cache[row1 + ix1]
	return (h01 + h10 - h11) + (h11 - h01) * tx + (h11 - h10) * tz


## Approximate surface slope (rise over ~1 m) for placement filters.
func sample_surface_slope(mesh_x: float, mesh_z: float, sample_span: float = 1.5) -> float:
	var h := sample_surface_height(mesh_x, mesh_z)
	var hx := sample_surface_height(mesh_x + sample_span, mesh_z)
	var hz := sample_surface_height(mesh_x, mesh_z + sample_span)
	return Vector2(hx - h, hz - h).length() / sample_span


func _height_at(ix: int, iz: int) -> float:
	return _height_cache[iz * resolution + ix]


func _configure_grid() -> void:
	_half = size * 0.45 + seabed_margin
	_step = (_half * 2.0) / float(maxi(resolution - 1, 1))


func restore_heights(heights: PackedFloat32Array) -> void:
	_configure_grid()
	_height_cache = heights
	_publish_heights()


func _publish_heights() -> void:
	_cache_ready = true
	if surface_grid == null and ClassDB.class_exists(&"IslandSurface"):
		surface_grid = ClassDB.instantiate(&"IslandSurface")
	if surface_grid != null and not surface_grid.configure(_height_cache, resolution, _half, _step):
		surface_grid = null


func _ensure_height_cache() -> void:
	if _cache_ready and _height_cache.size() == resolution * resolution:
		return
	if _noise == null:
		_ready()
	_configure_grid()
	_height_cache.resize(resolution * resolution)
	for iz in range(resolution):
		for ix in range(resolution):
			var x := -_half + float(ix) * _step
			var z := -_half + float(iz) * _step
			_height_cache[iz * resolution + ix] = get_height(x, z)
	_publish_heights()


func generate_terrain_mesh() -> ArrayMesh:
	_ensure_height_cache()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := _half
	var step := _step
	for iz in range(resolution):
		for ix in range(resolution):
			var x := -half + float(ix) * step
			var z := -half + float(iz) * step
			var y := _height_at(ix, iz)
			var u := float(ix) / float(resolution - 1)
			var v := float(iz) / float(resolution - 1)
			# Bake broad patches into the existing vertices. No extra texture,
			# terrain samples or random draws in the scatter stream.
			var patch := 0.5 + 0.28 * sin(x * 0.20 + z * 0.12) + 0.22 * cos(z * 0.36 - x * 0.09)
			var color := Color(0.085, 0.26, 0.075).lerp(Color(0.22, 0.39, 0.10), patch)
			if y < 0.0:
				var deep := Color(0.028, 0.095, 0.12).lerp(Color(0.08, 0.195, 0.17), patch)
				color = Color(0.45, 0.345, 0.19).lerp(deep, smoothstep(0.0, 3.0, -y))
			elif y <= beach_level + 0.5:
				var sand := Color(0.54, 0.405, 0.22).lerp(Color(0.66, 0.54, 0.32), patch)
				color = Color(0.45, 0.345, 0.19).lerp(sand, smoothstep(0.0, 0.85, y))
			st.set_uv(Vector2(u, v))
			st.set_color(color)
			st.set_normal(Vector3.UP)
			# Mesh Z is inverted vs noise Z so island content can keep +Z forward.
			st.add_vertex(Vector3(x, y, -z))
	for iz in range(resolution - 1):
		for ix in range(resolution - 1):
			var i0 := iz * resolution + ix
			var i1 := iz * resolution + ix + 1
			var i2 := (iz + 1) * resolution + ix
			var i3 := (iz + 1) * resolution + ix + 1
			st.add_index(i0); st.add_index(i1); st.add_index(i2)
			st.add_index(i1); st.add_index(i3); st.add_index(i2)
	st.generate_normals()
	return st.commit()
