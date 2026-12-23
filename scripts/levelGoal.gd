extends Area2D

signal collected(player: CharacterBody2D)

const playerScript = preload("res://scripts/player.gd")


func onBodyEntered(body: Node2D) -> void:
	var player := body as playerScript
	if player == null or player.isDead or is_queued_for_deletion():
		return

	queue_free()
	collected.emit(player)
