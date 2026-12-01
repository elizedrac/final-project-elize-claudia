extends Label3D
## Shows the score. On start it attaches itself to the player's camera so it
## stays in view, near the top of the screen. Targets add points through the
## "score_counter" group (see target_hit_zone.gd).

## Where the label sits relative to the camera, in meters
## (x right, y up, negative z in front).
@export var offset_from_camera: Vector3 = Vector3(0, 0.35, -1.5)

var score: int = 0


func _ready() -> void:
	add_to_group(&"score_counter")
	_update_text()
	_attach_to_camera.call_deferred()


func add_point() -> void:
	score += 1
	_update_text()


func reset_score() -> void:
	score = 0
	_update_text()


func _attach_to_camera() -> void:
	var cameras: Array[Node] = get_tree().root.find_children("*", "XRCamera3D", true, false)
	if cameras.is_empty():
		return  # no camera found: the label stays where it was placed in the scene
	reparent(cameras[0], false)
	position = offset_from_camera
	rotation = Vector3.ZERO


func _update_text() -> void:
	text = "Score: %d" % score
