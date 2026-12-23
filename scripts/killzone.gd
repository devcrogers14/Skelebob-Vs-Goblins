extends Area2D

@onready var timer = $timer
var hasKilledPlayer = false


func onBodyEntered(body):
	if hasKilledPlayer or not body.has_method("die") or body.get("isDead") == true:
		return

	hasKilledPlayer = true
	body.die()
	Engine.time_scale = 0.5
	timer.start()


func onTimerTimeout():
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
