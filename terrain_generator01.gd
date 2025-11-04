@tool
extends MeshInstance3D

@export_tool_button("Generate", "Callable") var gen_terrain_action = generate

@export var terrain_size: int = 100 # Grid resolution (vertices per side)
@export var terrain_scale: float = 2.0 # Distance between vertices in world units
@export var height_multiplier: float = 15 # terrain height
@export var noise_scale: float = 0.05 # (smaller = larger features)
@export var noise: FastNoiseLite

# Stored data for queries
var heightmap: PackedFloat32Array
var normalmap: PackedVector3Array


func generate():
	print("generating")
	
	# Initialize storage
	var total_vertices = terrain_size * terrain_size
	heightmap = PackedFloat32Array()
	normalmap = PackedVector3Array()
	heightmap.resize(total_vertices)
	normalmap.resize(total_vertices)
	
	# Arrays for mesh generation
	var vertices = PackedVector3Array()
	var indices = PackedInt32Array()
	var uvs = PackedVector2Array()
	
	# Step 1. Generate vertices and store heightmap
	print("Generating heightmap...")
	for z in range(terrain_size):
		for x in range(terrain_size):
			# world position
			var world_x = x * terrain_scale
			var world_z = z * terrain_scale
			
			# sample noise
			# TODO: why world_x * noise_scale? does it work for all noise types?
			var height = noise.get_noise_2d(world_x * noise_scale, world_z * noise_scale)
			height *= height_multiplier
			
			# store in heightmap
			var idx = z * terrain_size + x
			heightmap[idx] = height
			
			# create vertex
			vertices.append(Vector3(world_x, height, world_z))
			
			# UV coords (for texturing later)
			# UV coords map 0-1 across the terrain for texturing
			# Dividing by (terrain_size - 1) ensures corners are exactly 0 and 1
			uvs.append(Vector2(float(x) / (terrain_size - 1), float(z) / (terrain_size - 1)))

	# Step 2: Generate triangle indices
	print("Generating triangles...")
	for z in range(terrain_size - 1):
		for x in range(terrain_size - 1):
			var top_left = z * terrain_size + x
			var top_right = top_left + 1
			var bottom_left = (z+1) * terrain_size + x
			var bottom_right = bottom_left + 1
			
			# First triangle: tl, bl, tr
			indices.append(top_left)
			indices.append(bottom_right)
			indices.append(bottom_left)
			
			# Second triangle: tr, bl, br
			indices.append(top_left)
			indices.append(top_right)
			indices.append(bottom_right)
			
	# Step 3: Calculate normals
	print("Calculating normals...")
	calculate_normals()
	
	# Step 4: Build mesh
	print("Building mesh")
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(normalmap)
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var array_mesh = ArrayMesh.new()
	
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	self.mesh = array_mesh
	
	# Add basic material
	var material = StandardMaterial3D.new()
	material.albedo_color = Color.BISQUE
	material.metallic = 0.0
	material.roughness = 0.9
	
	self.set_surface_override_material(0, material)
	#self.create_trimesh_collision()
	
func calculate_normals():
	for z in range(terrain_size):
		for x in range(terrain_size):
			var idx = z * terrain_size + x
			
			# get neighboring heights (with edge clamping)
			var h_left = get_height_at_grid(max(x - 1, 0), z)
			var h_right = get_height_at_grid(min(x+1, terrain_size - 1), z)
			var h_down = get_height_at_grid(x, max(z-1, 0))
			var h_up = get_height_at_grid(x, min(z+1, terrain_size - 1))
			
			# Calculate tangent vectors
			# Tangent along X: goes from left to right neighbor
			# Y component is the height difference, X component is the distance traveled
			var tangent_x = Vector3(terrain_scale * 2, h_right - h_left, 0)
			# Tangent along Z: goes from down to up neighbor
			var tangent_z = Vector3(0, h_up - h_down, terrain_scale * 2)
			
			# Normal is perpendicular to both tangents (cross product)
			var normal = tangent_z.cross(tangent_x).normalized()
			normalmap[idx] = normal
	
func get_height_at_grid(grid_x: int, grid_z: int):
	if grid_x < 0 or grid_x >= terrain_size or grid_z < 0 or grid_z >= terrain_size:
		return 0.0
	return heightmap[grid_z * terrain_size + grid_x]
	
func get_normal_at_grid(grid_x: int, grid_z: int):
	if grid_x < 0 or grid_x >= terrain_size or grid_z < 0 or grid_z >= terrain_size:
		return Vector3.UP
	return normalmap[grid_z * terrain_size + grid_x]
	
func get_height_at_world(world_x: float, world_z: float):
	"""Get interpolated height at world position"""
	# convert world coords to grid coords
	var grid_x = world_x / terrain_scale
	var grid_z = world_z / terrain_scale
	
	# check bounds
	if grid_x < 0 or grid_x >= terrain_size - 1 or grid_z < 0 or grid_z >= terrain_size - 1:
		return 0.0
		
	# get integer grid positions
	var x0 = int(grid_x)
	var z0 = int(grid_z)
	var x1 = x0 + 1
	var z1 = z0 + 1
	
	# Get fractional parts for interpolation
	var fx = grid_x - x0
	var fz = grid_z - z0
	
	# Get heights at 4 corners
	var h00 = get_height_at_grid(x0, z0)
	var h10 = get_height_at_grid(x1, z0)
	var h01 = get_height_at_grid(x0, z1)
	var h11 = get_height_at_grid(x1, z1)
	
	# Bilinear interpolation
	var h0 = lerp(h00, h10, fx)
	var h1 = lerp(h01, h11, fx)
	return lerp(h0, h1, fz)
	
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
