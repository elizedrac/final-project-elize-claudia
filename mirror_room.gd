class_name MirrorRoom
extends Node3D
## Turns the edges of the floor into mirror walls, like an infinity mirror room.
##
## Real-time mirror rendering is too slow for a headset (especially on the web),
## so instead this draws mirrored copies of every mesh in the scene behind each
## wall, tiled in a grid. Because the copies are real 3D geometry, each eye sees
## correct depth, and the room seems to repeat forever into the distance.
##
## Copies follow their source every frame (position, shape, color, visibility),
## so reflections of changing objects change too. Skinned meshes (the player
## avatar) are not copied. Add a node to the "no_reflection" group to keep it
## out of the mirrors.

## Center of the room on the floor (x, z), in meters. Matches the floor mesh.
@export var room_center: Vector2 = Vector2(-0.177, 0.248)
## Width of the square room, wall to wall, in meters. Matches the floor mesh.
@export var room_size: float = 15.3
## How many rooms of reflections to show in each direction. 2 shows a 5x5 grid
## (24 copies of the room). Lower this to 1 if the headset gets laggy.
@export_range(1, 4) var reflection_depth: int = 2
## Height of the mirror walls, in meters.
@export var wall_height: float = 8.0
## Height of the floor's top surface.
@export var floor_height: float = -0.165
## Tint of the mirror glass. Alpha is how visible the glass itself is.
@export var glass_color: Color = Color(0.75, 0.85, 1.0, 0.07)
## Color of the glowing strips along the bottom and top of each wall.
@export var strip_color: Color = Color(0.6, 0.9, 1.0)
## Add collision so balls bounce off the mirrors and the player can't walk through.
@export var solid_walls: bool = true

## Each source mesh -> its copies and the state they were last updated from.
var _entries: Dictionary = {}
var _cells: Array[Transform3D] = []
var _scenario: RID


func _ready() -> void:
	_scenario = get_world_3d().scenario
	_build_cells()
	_build_walls()
	# Wait for the rest of the scene (and ChangeableObject shape swaps) first.
	await get_tree().process_frame
	for node: Node in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		_add_source(node as MeshInstance3D)
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	for entry: Dictionary in _entries.values():
		_free_copies(entry)
	_entries.clear()


## One transform per reflected room: mirrored across x on odd columns and
## across z on odd rows, the way two facing mirrors repeat a room.
func _build_cells() -> void:
	var c := Vector3(room_center.x, 0, room_center.y)
	for i: int in range(-reflection_depth, reflection_depth + 1):
		for j: int in range(-reflection_depth, reflection_depth + 1):
			if i == 0 and j == 0:
				continue
			var flip := Vector3(1 if i % 2 == 0 else -1, 1, 1 if j % 2 == 0 else -1)
			var basis := Basis.from_scale(flip)
			var origin: Vector3 = c + Vector3(i * room_size, 0, j * room_size) - basis * c
			_cells.append(Transform3D(basis, origin))


func _build_walls() -> void:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = glass_color
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED

	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = strip_color

	var half: float = room_size * 0.5
	var mid_y: float = floor_height + wall_height * 0.5
	# Position and rotation (around y) of each wall, facing into the room.
	var walls: Array = [
		[Vector3(room_center.x, mid_y, room_center.y - half), 0.0],
		[Vector3(room_center.x, mid_y, room_center.y + half), PI],
		[Vector3(room_center.x - half, mid_y, room_center.y), PI * 0.5],
		[Vector3(room_center.x + half, mid_y, room_center.y), -PI * 0.5],
	]
	for w: Array in walls:
		var wall := Node3D.new()
		wall.name = "MirrorWall"
		add_child(wall)
		wall.position = w[0]
		wall.rotation.y = w[1]

		var pane := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(room_size, wall_height)
		pane.mesh = quad
		pane.material_override = glass
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.add_to_group(&"no_reflection")
		wall.add_child(pane)

		# Strips are reflected too, so they repeat into the distance.
		for strip_y: float in [-wall_height * 0.5 + 0.02, wall_height * 0.5 - 0.02]:
			var strip := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(room_size, 0.04, 0.04)
			strip.mesh = box
			strip.material_override = glow
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			strip.position.y = strip_y
			wall.add_child(strip)

		if solid_walls:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var boxshape := BoxShape3D.new()
			boxshape.size = Vector3(room_size, wall_height, 0.1)
			shape.shape = boxshape
			shape.position.z = -0.05  # just behind the glass
			body.add_child(shape)
			wall.add_child(body)


func _on_node_added(node: Node) -> void:
	if node is MeshInstance3D:
		_add_source.call_deferred(node)


func _add_source(mi: MeshInstance3D) -> void:
	if not is_instance_valid(mi) or not mi.is_inside_tree() or _entries.has(mi):
		return
	if mi.skin != null or mi.is_in_group(&"no_reflection") or _is_attached_to_camera(mi):
		return
	var copies: Array[RID] = []
	for cell: Transform3D in _cells:
		var rid: RID = RenderingServer.instance_create()
		RenderingServer.instance_set_scenario(rid, _scenario)
		RenderingServer.instance_geometry_set_cast_shadows_setting(rid, RenderingServer.SHADOW_CASTING_SETTING_OFF)
		copies.append(rid)
	_entries[mi] = {"copies": copies, "mesh": null, "xform": Transform3D(), "visible": null, "mat": null, "surf": []}
	_sync(mi, _entries[mi], true)


## Things parented to the head camera (like the score label) aren't reflected,
## since they'd float in front of your face in every reflection.
func _is_attached_to_camera(node: Node) -> bool:
	var p: Node = node.get_parent()
	while p != null:
		if p is Camera3D:
			return true
		p = p.get_parent()
	return false


func _process(_delta: float) -> void:
	for mi: Variant in _entries.keys():
		if not is_instance_valid(mi):
			_free_copies(_entries[mi])
			_entries.erase(mi)
			continue
		_sync(mi as MeshInstance3D, _entries[mi], false)


## Updates the copies of one mesh, but only what changed since last frame.
func _sync(mi: MeshInstance3D, entry: Dictionary, force: bool) -> void:
	var copies: Array[RID] = entry.copies

	if force or mi.mesh != entry.mesh:
		entry.mesh = mi.mesh
		var mesh_rid: RID = mi.mesh.get_rid() if mi.mesh != null else RID()
		for rid: RID in copies:
			RenderingServer.instance_set_base(rid, mesh_rid)
		entry.surf = []  # surface overrides must be re-applied to the new mesh

	var surf: Array = []
	if mi.mesh != null:
		for s: int in mi.mesh.get_surface_count():
			surf.append(mi.get_surface_override_material(s))
	if surf != entry.surf:
		entry.surf = surf
		for rid: RID in copies:
			for s: int in surf.size():
				var m: Material = surf[s]
				RenderingServer.instance_set_surface_override_material(rid, s, m.get_rid() if m else RID())

	if force or mi.material_override != entry.mat:
		entry.mat = mi.material_override
		var mat_rid: RID = mi.material_override.get_rid() if mi.material_override else RID()
		for rid: RID in copies:
			RenderingServer.instance_geometry_set_material_override(rid, mat_rid)

	var visible: bool = mi.is_visible_in_tree()
	if force or visible != entry.visible:
		entry.visible = visible
		for rid: RID in copies:
			RenderingServer.instance_set_visible(rid, visible)

	var xform: Transform3D = mi.global_transform
	if force or xform != entry.xform:
		entry.xform = xform
		for k: int in copies.size():
			RenderingServer.instance_set_transform(copies[k], _cells[k] * xform)


func _free_copies(entry: Dictionary) -> void:
	for rid: RID in entry.copies:
		RenderingServer.free_rid(rid)
