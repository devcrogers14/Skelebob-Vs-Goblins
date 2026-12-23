extends Area2D

@onready var gameManager = %gameManager
@onready var animationPlayer = $animationPlayer

@warning_ignore("unused_parameter")
func onBodyEntered(unusedBody):
	gameManager.addPoint()
	animationPlayer.play("pickup")
