extends Node
## Child of a pickable ball. When the ball has been lying on the floor for
## reset_delay seconds, it goes back to where it started on the table.

## Seconds on the floor before the ball resets.
@export var reset_delay: float = 3.0
## Height of the floor's top surface (the floor's collision plane).
@export var floor_height: float = -0.165
## How far above the floor the ball's bottom can be and still count as on it.
@export var floor_tolerance: float = 0.05

var _ball: XRToolsPickable
var _spawn: Transform3D
var _radius: float = 0.06
var _on_floor_time: float = 0.0


func _ready() -> void:
	_ball = get_parent() as XRToolsPickable
	_spawn = _ball.global_transform
	var shape := (_ball.get_node(^"CollisionShape3D") as CollisionShape3D).shape as SphereShape3D
	if shape != null:
		_radius = shape.radius


func _physics_process(delta: float) -> void:
	if _is_on_floor():
		_on_floor_time += delta
		if _on_floor_time >= reset_delay:
			reset()
	else:
		_on_floor_time = 0.0  # picked up or bounced off the floor: restart the 3 s


func _is_on_floor() -> bool:
	if _ball.is_picked_up():
		return false
	var bottom: float = _ball.global_position.y - _radius * _ball.global_basis.get_scale().y
	return bottom <= floor_height + floor_tolerance


## Puts the ball back on the table, at rest.
func reset() -> void:
	_on_floor_time = 0.0
	_ball.linear_velocity = Vector3.ZERO
	_ball.angular_velocity = Vector3.ZERO
	PhysicsServer3D.body_set_state(_ball.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, _spawn)
	_ball.global_transform = _spawn
