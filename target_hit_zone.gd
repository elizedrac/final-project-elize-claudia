extends Area3D
## Child of a target. When a thrown ball touches the board, adds a point to the
## score counter. Each ball scores at most once per throw: it can score again
## only after it has been picked up again, so bounces don't count twice.

## Print hits to the Output panel.
@export var debug_print: bool = true


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	var ball := body as XRToolsPickable
	if ball == null or ball.is_picked_up():
		return  # not a ball, or still in the player's hand
	if ball.has_meta(&"scored"):
		return  # this throw already scored
	ball.set_meta(&"scored", true)
	ball.picked_up.connect(_on_ball_picked_up, CONNECT_ONE_SHOT)
	get_tree().call_group(&"score_counter", &"add_point")
	if debug_print:
		print("%s: hit by %s" % [get_parent().name, ball.name])


func _on_ball_picked_up(ball: XRToolsPickable) -> void:
	ball.remove_meta(&"scored")
