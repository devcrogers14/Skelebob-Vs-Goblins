extends CanvasLayer

@export var levelNumber := 1
@export var fadeInOnReady := false

@onready var fade: ColorRect = $fade


func _ready() -> void:
	$levelLabel.text = "Level %d" % levelNumber
	if fadeInOnReady:
		fade.color.a = 1.0
		fadeTo(0.0)


func fadeTo(opacity: float) -> void:
	var fadeTween := create_tween()
	fadeTween.tween_property(fade, "color:a", opacity, 0.35)
	await fadeTween.finished
