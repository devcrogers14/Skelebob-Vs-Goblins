extends CharacterBody2D

# Normal horizontal movement speed.
const speed = 175.0
const crawlSpeed = 100.0

# Move the crawl artwork and its collider left when crawling begins.
# Change this one value if the crawl needs more or less horizontal adjustment.
const crawlXOffset = -15.0

# Upward force applied when jumping.
# Negative Y moves upward in Godot.
const jumpVelocity = -350.0

# Initial horizontal speed of a slide.
const slideSpeed = 300.0

# How long a slide lasts, in seconds.
const slideDuration = 0.5

# How quickly the player slows down while sliding.
const slideFriction = 500.0

# Allows the low collider a few frames to settle onto the floor without
# making the game mistake the player for being airborne.
const crawlAirGrace = 0.08
const unarmedSpriteFrames = preload("res://assets/sprites/Skelebob/Skeleton_Crusader_2/PNG/unarmed/unarmedFrames.tres")

# Get the project's default 2D gravity value.
var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")

@export var startsWithShield := false
@export var grassLayer: TileMapLayer
var hasShield := false
var isPickingUpShield := false
var isBlocking := false

# Tracks whether the player is currently sliding.
var isSliding = false

# True after a slide ends underneath a block.
var isCrawling = false

# Prevent the player from moving or dying more than once after entering a hazard.
var isDead = false

# Counts down the remaining slide time.
var slideTimer = 0.0

# Tracks how long a crawling player has actually been away from the floor.
var crawlAirTime = 0.0

# Remember the editor positions so the crawl adjustment can be undone exactly.
var normalSpritePosition: Vector2
var normalCrawlingHitboxPosition: Vector2

# Get the player's AnimatedSprite2D node when the scene starts.
@onready var animatedSprite = $animatedSprite2D
@onready var slidingHitbox: CollisionShape2D = $slidingHitbox
@onready var crawlingHitbox: CollisionShape2D = $crawlingHitbox
@onready var mainHitbox: CollisionShape2D = $mainHitbox
@onready var ceilingCheck: ShapeCast2D = get_node_or_null("ceilingCheck") as ShapeCast2D
@onready var shieldBlockSound: AudioStreamPlayer2D = $shieldBlockSound
@onready var grassFootstepSound: AudioStreamPlayer2D = $grassFootstepSound
@onready var shieldSpriteFrames: SpriteFrames = animatedSprite.sprite_frames
@onready var shieldSpriteScale: Vector2 = animatedSprite.scale
@onready var deathSound: AudioStreamPlayer2D = $deathSound

func _ready():
	normalSpritePosition = animatedSprite.position
	normalCrawlingHitboxPosition = crawlingHitbox.position
	animatedSprite.frame_changed.connect(playGrassFootstep)
	ensureCeilingCheck()
	if not Music.playing:
		Music.play()
	if startsWithShield:
		equipShield()
	else:
		useUnarmedFrames()
		animatedSprite.play(&"idle")


func useUnarmedFrames() -> void:
	animatedSprite.sprite_frames = unarmedSpriteFrames
	animatedSprite.scale = shieldSpriteScale * 5.0


func equipShield() -> void:
	hasShield = true
	animatedSprite.sprite_frames = shieldSpriteFrames
	animatedSprite.scale = shieldSpriteScale


func playShieldPickup() -> void:
	isPickingUpShield = true
	isSliding = false
	velocity.x = 0.0
	standUp()
	useUnarmedFrames()
	animatedSprite.play(&"shieldPickup")
	await animatedSprite.animation_finished
	equipShield()
	animatedSprite.play(&"idle")


func updateBlock(shouldBlock: bool) -> void:
	if isBlocking == shouldBlock:
		return

	isBlocking = shouldBlock
	if isBlocking:
		animatedSprite.play(&"shieldBlock")
		animatedSprite.set_frame_and_progress(0, 0.0)


func blocksAttackFrom(attackOrigin: Vector2) -> bool:
	if not isBlocking or isDead:
		return false

	var attackSide := attackOrigin.x - global_position.x
	return attackSide <= 0.0 if animatedSprite.flip_h else attackSide >= 0.0


func playShieldBlockSound() -> void:
	if shieldBlockSound.stream != null:
		shieldBlockSound.play()


func playGrassFootstep() -> void:
	if animatedSprite.animation != &"run" or not is_on_floor() or absf(get_real_velocity().x) < 1.0:
		return

	var runFrame: int = animatedSprite.frame
	# Both run animations have twelve frames. Play a step on each half of the cycle.
	if runFrame != 2 and runFrame != 8:
		return

	if isRunningOnGrass():
		grassFootstepSound.play()


func isRunningOnGrass() -> bool:
	if not is_instance_valid(grassLayer):
		return false

	var minimumFloorDot := cos(floor_max_angle)
	for collisionIndex in get_slide_collision_count():
		var collision := get_slide_collision(collisionIndex)
		var contactNormal := collision.get_normal()
		if contactNormal.dot(up_direction) < minimumFloorDot:
			continue

		# Sample just inside the surface so a tile boundary resolves to the floor tile.
		var contactPoint := collision.get_position() - contactNormal
		var grassCell := grassLayer.local_to_map(grassLayer.to_local(contactPoint))
		if grassLayer.get_cell_source_id(grassCell) != -1:
			return true

	return false



# Stop player control and play the death animation.
func die():
	if isDead:
		return

	updateBlock(false)
	isDead = true
	velocity = Vector2.ZERO
	Music.stop()
	grassFootstepSound.stop()
	deathSound.play()
	animatedSprite.play("dead")
	set_physics_process(false)


# Create the overhead sensor automatically if it was removed from the scene.
# This keeps the slide/crawl code from ever trying to use a null node.
func ensureCeilingCheck():
	if is_instance_valid(ceilingCheck):
		return

	ceilingCheck = ShapeCast2D.new()
	ceilingCheck.name = "ceilingCheck"
	ceilingCheck.position = Vector2(0, -29)
	ceilingCheck.target_position = Vector2.ZERO
	ceilingCheck.collision_mask = 1
	ceilingCheck.enabled = true

	var standingSpace = RectangleShape2D.new()
	standingSpace.size = Vector2(14, 30)
	ceilingCheck.shape = standingSpace
	add_child(ceilingCheck)


# Returns true when there is not enough room above the low slide collider
# for the normal standing collider.
func isUnderLowCeiling() -> bool:
	ensureCeilingCheck()
	ceilingCheck.force_shapecast_update()
	return ceilingCheck.is_colliding()


# Begin a slide in the supplied horizontal direction.
func startSlide(direction: float):
	isSliding = true
	crawlAirTime = 0.0
	slidingHitbox.disabled = false
	crawlingHitbox.disabled = true
	mainHitbox.disabled = true
	slideTimer = slideDuration
	velocity.x = direction * slideSpeed


# Return to the normal standing/running collision shape.
func standUp():
	isCrawling = false
	crawlAirTime = 0.0
	slidingHitbox.disabled = true
	crawlingHitbox.disabled = true
	mainHitbox.disabled = false
	animatedSprite.position = normalSpritePosition
	crawlingHitbox.position = normalCrawlingHitboxPosition


# Finish the timed slide. If a ceiling is overhead, keep the same low
# collider and switch to crawling instead of forcing the player to stand.
func finishSlide():
	isSliding = false

	if isUnderLowCeiling():
		isCrawling = true
		crawlAirTime = 0.0
		slidingHitbox.disabled = true
		crawlingHitbox.disabled = false
		mainHitbox.disabled = true
		animatedSprite.position = normalSpritePosition + Vector2(crawlXOffset, 0)
		crawlingHitbox.position = normalCrawlingHitboxPosition + Vector2(crawlXOffset, 0)
		# Keep the new, shorter collider attached to the ground.
		apply_floor_snap()
	else:
		standUp()



# Runs every physics frame.
func _physics_process(delta):
	# Apply gravity while the player is in the air.
	if not is_on_floor():
		velocity.y += gravity * delta

	if isPickingUpShield:
		move_and_slide()
		return

	# Read horizontal input.
	# Returns -1 when moving left, 1 when moving right, and 0 when idle.
	var direction = Input.get_axis("moveLeft", "moveRight")

	# Face the correct direction during running, sliding, and crawling.
	if direction > 0:
		animatedSprite.flip_h = false
	elif direction < 0:
		animatedSprite.flip_h = true

	var shouldBlock := hasShield and Input.is_action_pressed(&"block") and is_on_floor() and not isSliding and not isCrawling
	updateBlock(shouldBlock)
	if isBlocking:
		velocity.x = 0.0
		move_and_slide()
		return

	# Begin sliding when the slide button is pressed.
	# The player must be on the floor and moving in a direction.
	if Input.is_action_just_pressed("slide") \
			and is_on_floor() \
			and direction != 0 \
			and not isSliding \
			and not isCrawling:
		startSlide(direction)
	# Handle the player differently while sliding.
	if isSliding:
		# Reduce the remaining slide time.
		slideTimer -= delta

		# Play the slide animation.
		animatedSprite.play("slide")

		# Gradually slow the player down during the slide.
		velocity.x = move_toward(
			velocity.x,
			0,
			slideFriction * delta
		)

		# End the slide when its timer runs out. Changing to the low collider can
		# briefly clear is_on_floor(), so floor state must not cancel the slide.
		if slideTimer <= 0:
			finishSlide()

	# Crawl until the overhead ShapeCast reports that standing space is clear.
	elif isCrawling:
		# A collider swap can briefly clear is_on_floor(), so wait a tiny amount
		# before deciding the player really crawled off a ledge.
		if is_on_floor():
			crawlAirTime = 0.0
		else:
			crawlAirTime += delta

		if crawlAirTime >= crawlAirGrace:
			# Crawling is ground-only. Restore the normal collider and use the
			# falling animation as soon as the player truly leaves the floor.
			standUp()
			animatedSprite.play("falling")
		else:
			if direction != 0:
				# Crawl responds exactly like normal walking, but uses its own animation.
				animatedSprite.play("crawl")
				velocity.x = direction * crawlSpeed
			else:
				# Make sure crawl is selected, then freeze it on its current frame.
				if animatedSprite.animation != &"crawl":
					animatedSprite.play("crawl")
				animatedSprite.pause()
				velocity.x = move_toward(velocity.x, 0, speed)

			if not isUnderLowCeiling():
				standUp()

	else:
		# Jump if the jump button was just pressed while on the floor.
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jumpVelocity
			$jump.play()

		# Choose an animation based on movement and whether
		# the player is touching the floor.
		if is_on_floor():
			if direction == 0:
				animatedSprite.play("idle")
			else:
				animatedSprite.play("run")
		else:
			if velocity.y < 0:
				animatedSprite.play("jump")
			else:
				animatedSprite.play("falling")

		# Apply normal horizontal movement.
		if direction != 0:
			velocity.x = direction * speed
		else:
			# Gradually stop when no movement button is held.
			velocity.x = move_toward(velocity.x, 0, speed)

	# Move the CharacterBody2D and handle collisions.
	move_and_slide()
