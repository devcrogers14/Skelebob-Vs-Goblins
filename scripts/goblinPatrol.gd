extends CharacterBody2D

const playerScript = preload("res://scripts/player.gd")
const strikeFrame := 3
const recoveryDuration := 0.3
const blockKnockback := 125.0
const blockFriction := 540.0

@export var patrolDistance := 185.0
@export var speed := 110.0
@export var noticeDistance := 225.0
@export var attackReach := 39.0

var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity"))
var player: playerScript
var facing := 1.0
var patrolDirection := 1.0
var isAttacking := false
var isRecoveringFromBlock := false
var strikeResolved := false
var recoveryRemaining := 0.0

@onready var patrolStart := position.x
@onready var animatedSprite: AnimatedSprite2D = $animatedSprite2D
@onready var attackHitbox = $attackHitbox
@onready var groundProbe: RayCast2D = $groundProbe


func _physics_process(delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group(&"players") as playerScript
		if player != null:
			add_collision_exception_with(player)
			groundProbe.add_exception(player)

	if not is_on_floor():
		velocity.y += gravity * delta
	recoveryRemaining = maxf(0.0, recoveryRemaining - delta)

	if isRecoveringFromBlock:
		velocity.x = move_toward(velocity.x, 0.0, blockFriction * delta)
		groundProbe.force_raycast_update()
		if is_on_floor() and not groundProbe.is_colliding():
			velocity.x = 0.0
		if not animatedSprite.is_playing():
			isRecoveringFromBlock = false
			velocity.x = 0.0
		move_and_slide()
		return

	if isAttacking:
		resolveStrike()
		if not animatedSprite.is_playing():
			isAttacking = false
			recoveryRemaining = recoveryDuration
			animatedSprite.play(&"default")
			animatedSprite.pause()
		move_and_slide()
		return

	if recoveryRemaining > 0.0:
		move_and_slide()
		return

	var offset := Vector2.INF
	if player != null and not player.isDead:
		offset = player.global_position - global_position

	if absf(offset.x) <= noticeDistance and absf(offset.y) <= 54.0:
		if not is_zero_approx(offset.x):
			faceDirection(signf(offset.x))
		if is_on_floor() and absf(offset.x) <= attackReach and absf(offset.y) <= 24.0:
			velocity.x = 0.0
			isAttacking = true
			strikeResolved = false
			animatedSprite.play(&"slash")
		else:
			walk(facing)
	elif patrolDistance > 0.0:
		if position.x >= patrolStart + patrolDistance:
			patrolDirection = -1.0
		elif position.x <= patrolStart:
			patrolDirection = 1.0
		walk(patrolDirection)
		if is_on_floor() and is_zero_approx(velocity.x):
			patrolDirection *= -1.0
	else:
		velocity.x = 0.0
		animatedSprite.pause()

	move_and_slide()


func faceDirection(direction: float) -> void:
	facing = direction
	animatedSprite.flip_h = direction < 0.0
	attackHitbox.position.x = 23.0 * direction
	groundProbe.position.x = 19.0 * direction


func walk(direction: float) -> void:
	faceDirection(direction)
	groundProbe.force_raycast_update()
	var wallAhead := is_on_wall() and get_wall_normal().x * direction < 0.0
	if is_on_floor() and (not groundProbe.is_colliding() or wallAhead):
		velocity.x = 0.0
		animatedSprite.pause()
		return

	velocity.x = speed * direction
	animatedSprite.play(&"default")


func resolveStrike() -> void:
	if strikeResolved or animatedSprite.frame < strikeFrame:
		return

	strikeResolved = true
	if player == null or player.isDead or not attackHitbox.overlaps_body(player):
		return

	if player.blocksAttackFrom(global_position):
		player.playShieldBlockSound()
		isAttacking = false
		isRecoveringFromBlock = true
		groundProbe.position.x = -19.0 * facing
		groundProbe.force_raycast_update()
		if not is_on_floor() or groundProbe.is_colliding():
			velocity.x = -facing * blockKnockback
		animatedSprite.play(&"blockedRecovery")
	else:
		attackHitbox.onBodyEntered(player)
