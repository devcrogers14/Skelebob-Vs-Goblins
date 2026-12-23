extends Node

@export_file("*.tscn") var nextLevelPath := ""

var score = 0

@onready var scoreLabel = $scoreLabel

func addPoint():
	score += 1
	scoreLabel.text = "You collected " + str(score) + " coins."


func completeLevel(player) -> void:
	if nextLevelPath.is_empty():
		$completion/message.show()
		return

	await get_tree().process_frame
	if player.isDead:
		return

	await player.playShieldPickup()
	var levelHud = get_node("../levelHud")
	await levelHud.fadeTo(1.0)
	var result := get_tree().change_scene_to_file(nextLevelPath)
	if result != OK:
		push_error("Could not open the next level: %s" % error_string(result))
		player.isPickingUpShield = false
		await levelHud.fadeTo(0.0)
