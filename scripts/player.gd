extends CharacterBody2D

# Normal horizontal movement speed.
const SPEED = 150.0
const CRAWL_SPEED = 100.0

# Move the crawl artwork and its collider left when crawling begins.
# Change this one value if the crawl needs more or less horizontal adjustment.
const CRAWL_X_OFFSET = -15.0

# Upward force applied when jumping.
# Negative Y moves upward in Godot.
const JUMP_VELOCITY = -350.0

# Initial horizontal speed of a slide.
const SLIDE_SPEED = 300.0

# How long a slide lasts, in seconds.
const SLIDE_DURATION = 0.5

# How quickly the player slows down while sliding.
const SLIDE_FRICTION = 500.0

# Allows the low collider a few frames to settle onto the floor without
# making the game mistake the player for being airborne.
const CRAWL_AIR_GRACE = 0.08

# Get the project's default 2D gravity value.
var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")

# Tracks whether the player is currently sliding.
var is_sliding = false

# True after a slide ends underneath a block.
var is_crawling = false

# Prevent the player from moving or dying more than once after entering a hazard.
var is_dead = false

# Counts down the remaining slide time.
var slide_timer = 0.0

# Tracks how long a crawling player has actually been away from the floor.
var crawl_air_time = 0.0

# Remember the editor positions so the crawl adjustment can be undone exactly.
var normal_sprite_position: Vector2
var normal_crawling_hitbox_position: Vector2

# Get the player's AnimatedSprite2D node when the scene starts.
@onready var animated_sprite = $AnimatedSprite2D
@onready var sliding_hitbox: CollisionShape2D = $slidingHitbox
@onready var crawling_hitbox: CollisionShape2D = $crawlingHitbox
@onready var mainHitbox: CollisionShape2D = $mainHitbox
@onready var ceiling_check: ShapeCast2D = get_node_or_null("ceilingCheck") as ShapeCast2D


func _ready():
	normal_sprite_position = animated_sprite.position
	normal_crawling_hitbox_position = crawling_hitbox.position
	ensure_ceiling_check()


# Stop player control and play the death animation.
func die():
	if is_dead:
		return

	is_dead = true
	velocity = Vector2.ZERO
	animated_sprite.play("dead")
	set_physics_process(false)


# Create the overhead sensor automatically if it was removed from the scene.
# This keeps the slide/crawl code from ever trying to use a null node.
func ensure_ceiling_check():
	if is_instance_valid(ceiling_check):
		return

	ceiling_check = ShapeCast2D.new()
	ceiling_check.name = "ceilingCheck"
	ceiling_check.position = Vector2(0, -29)
	ceiling_check.target_position = Vector2.ZERO
	ceiling_check.collision_mask = 1
	ceiling_check.enabled = true

	var standing_space = RectangleShape2D.new()
	standing_space.size = Vector2(14, 30)
	ceiling_check.shape = standing_space
	add_child(ceiling_check)


# Returns true when there is not enough room above the low slide collider
# for the normal standing collider.
func is_under_low_ceiling() -> bool:
	ensure_ceiling_check()
	ceiling_check.force_shapecast_update()
	return ceiling_check.is_colliding()


# Begin a slide in the supplied horizontal direction.
func start_slide(direction: float):
	is_sliding = true
	crawl_air_time = 0.0
	sliding_hitbox.disabled = false
	crawling_hitbox.disabled = true
	mainHitbox.disabled = true
	slide_timer = SLIDE_DURATION
	velocity.x = direction * SLIDE_SPEED


# Return to the normal standing/running collision shape.
func stand_up():
	is_crawling = false
	crawl_air_time = 0.0
	sliding_hitbox.disabled = true
	crawling_hitbox.disabled = true
	mainHitbox.disabled = false
	animated_sprite.position = normal_sprite_position
	crawling_hitbox.position = normal_crawling_hitbox_position


# Finish the timed slide. If a ceiling is overhead, keep the same low
# collider and switch to crawling instead of forcing the player to stand.
func finish_slide():
	is_sliding = false

	if is_under_low_ceiling():
		is_crawling = true
		crawl_air_time = 0.0
		sliding_hitbox.disabled = true
		crawling_hitbox.disabled = false
		mainHitbox.disabled = true
		animated_sprite.position = normal_sprite_position + Vector2(CRAWL_X_OFFSET, 0)
		crawling_hitbox.position = normal_crawling_hitbox_position + Vector2(CRAWL_X_OFFSET, 0)
		# Keep the new, shorter collider attached to the ground.
		apply_floor_snap()
	else:
		stand_up()



# Runs every physics frame.
func _physics_process(delta):
	# Apply gravity while the player is in the air.
	if not is_on_floor():
		velocity.y += gravity * delta

	# Read horizontal input.
	# Returns -1 when moving left, 1 when moving right, and 0 when idle.
	var direction = Input.get_axis("move_left", "move_right")

	# Face the correct direction during running, sliding, and crawling.
	if direction > 0:
		animated_sprite.flip_h = false
	elif direction < 0:
		animated_sprite.flip_h = true

	# Begin sliding when the slide button is pressed.
	# The player must be on the floor and moving in a direction.
	if Input.is_action_just_pressed("slide") \
			and is_on_floor() \
			and direction != 0 \
			and not is_sliding \
			and not is_crawling:
		start_slide(direction)
	# Handle the player differently while sliding.
	if is_sliding:
		# Reduce the remaining slide time.
		slide_timer -= delta

		# Play the slide animation.
		animated_sprite.play("slide")

		# Gradually slow the player down during the slide.
		velocity.x = move_toward(
			velocity.x,
			0,
			SLIDE_FRICTION * delta
		)

		# End the slide when its timer runs out. Changing to the low collider can
		# briefly clear is_on_floor(), so floor state must not cancel the slide.
		if slide_timer <= 0:
			finish_slide()

	# Crawl until the overhead ShapeCast reports that standing space is clear.
	elif is_crawling:
		# A collider swap can briefly clear is_on_floor(), so wait a tiny amount
		# before deciding the player really crawled off a ledge.
		if is_on_floor():
			crawl_air_time = 0.0
		else:
			crawl_air_time += delta

		if crawl_air_time >= CRAWL_AIR_GRACE:
			# Crawling is ground-only. Restore the normal collider and use the
			# falling animation as soon as the player truly leaves the floor.
			stand_up()
			animated_sprite.play("falling")
		else:
			if direction != 0:
				# Crawl responds exactly like normal walking, but uses its own animation.
				animated_sprite.play("crawl")
				velocity.x = direction * CRAWL_SPEED
			else:
				# Make sure crawl is selected, then freeze it on its current frame.
				if animated_sprite.animation != &"crawl":
					animated_sprite.play("crawl")
				animated_sprite.pause()
				velocity.x = move_toward(velocity.x, 0, SPEED)

			if not is_under_low_ceiling():
				stand_up()

	else:
		# Jump if the jump button was just pressed while on the floor.
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = JUMP_VELOCITY

		# Choose an animation based on movement and whether
		# the player is touching the floor.
		if is_on_floor():
			if direction == 0:
				animated_sprite.play("idle")
			else:
				animated_sprite.play("run")
		else:
			if velocity.y < 0:
				animated_sprite.play("jump")
			else:
				animated_sprite.play("falling")

		# Apply normal horizontal movement.
		if direction != 0:
			velocity.x = direction * SPEED
		else:
			# Gradually stop when no movement button is held.
			velocity.x = move_toward(velocity.x, 0, SPEED)

	# Move the CharacterBody2D and handle collisions.
	move_and_slide()
