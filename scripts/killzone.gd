extends Area2D

@onready var timer = $Timer
var has_killed_player = false


func _on_body_entered(body):
	if has_killed_player or not body.has_method("die"):
		return

	has_killed_player = true
	body.die()
	Engine.time_scale = 0.5
	timer.start()


func _on_timer_timeout():
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
