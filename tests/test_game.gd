extends SceneTree

const World = preload("res://scripts/world.gd")
const Password = preload("res://scripts/password.gd")
const Save = preload("res://scripts/save_data.gd")
const Touch = preload("res://scripts/touch_input.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_passwords()
	_touch()
	_saves()
	_movement()
	_combat()
	_campaign()
	print("Atomic GorillaZ: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func tick(world: RefCounted, frames: int, input: Dictionary = {}) -> void:
	for i in frames:
		world.step(1.0 / 60, input)

func fresh() -> RefCounted:
	var w := World.new()
	w.start(0)
	w.enemies.clear()
	tick(w, 2)
	return w

func _passwords() -> void:
	for count in 5:
		var progress: Array = []
		for stage in count:
			progress.append(stage)
		var matrix := Password.encode(progress)
		var result := Password.decode(matrix)
		check(result.valid and result.cleared == progress, "Password restores campaign tier %d" % count)
		check(Password.parse_code(Password.code(matrix)) == matrix, "Text password roundtrip")
		for bit in 16:
			check(not Password.decode(matrix ^ (1 << bit)).valid, "Single changed dot must be rejected")
	check(not Password.decode(Password.encode([2])).valid, "Impossible campaign progress rejected")
	check(Password.parse_code("AGZ-zzzz") == -1, "Invalid pasted text rejected")
	check(Password.parse_code("12345") == -1, "Oversized pasted text rejected")

func _touch() -> void:
	var input := Touch.new()
	input.regions = {"left": Rect2(0, 0, 50, 50), "right": Rect2(60, 0, 50, 50), "jump": Rect2(120, 0, 50, 50), "fire": Rect2(180, 0, 50, 50)}
	input.press(0, Vector2(70, 20))
	input.press(1, Vector2(130, 20))
	input.press(2, Vector2(190, 20))
	check(input.held("right") and input.held("jump") and input.held("fire"), "Three simultaneous touch controls")
	input.release(1)
	check(not input.held("jump") and input.held("right") and input.held("fire"), "Finger release is independent")
	input.drag(0, Vector2(20, 20))
	check(input.held("left") and not input.held("right"), "Direction finger can slide between arrows")
	input.drag(2, Vector2(130, 20))
	check(input.held("left") and input.held("fire") and input.held("jump"), "Two thumbs can move, charge and jump by rolling Fire to Jump")
	input.drag(2, Vector2(175, 60))
	check(input.held("fire") and input.held("jump"), "Small gaps between action buttons do not drop the charge")
	input.drag(2, Vector2(190, 20))
	check(input.held("fire") and not input.held("jump"), "Rolling back to Fire releases Jump for variable jump height")
	input.release(2)
	check(not input.held("fire") and input.held("left"), "Lifting the action thumb releases charge without stopping movement")
	input.drag(0, Vector2(190, 20))
	check(not input.held("left") and not input.held("fire"), "Movement thumb cannot accidentally fire when leaving its pad")
	input.drag(0, Vector2(70, 20))
	check(input.held("right"), "Movement thumb can return to its pad after drifting outside")
	input.press(1, Vector2(190, 20))
	input.press(2, Vector2(190, 20))
	input.release(1)
	check(input.held("fire"), "Two action fingers retain independent charge ownership")
	input.clear()
	check(input.fingers.is_empty() and input.charging.is_empty() and input.origins.is_empty(), "Focus loss clears all touch owners and latched actions")
	input.press(3, Vector2(190, 20))
	input.press(3, Vector2(130, 20))
	check(input.held("jump") and not input.held("fire"), "A reused touch ID never inherits a previous charge")

func _saves() -> void:
	var path := "user://test-save.json"
	var s := Save.new()
	s.cleared = [0, 1]
	s.muted = true
	check(s.write_file(path) == OK, "Atomic save write succeeds")
	var read := Save.new()
	read.load_file(path)
	check(read.cleared == [0, 1] and read.muted and read.unlock_count() == 3, "Save retains progress and settings")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"version":1,"cleared":["bad",9,0,0,1.5],"best_shards":{}}')
	f.close()
	read.load_file(path)
	check(read.cleared == [0] and read.best_shards == 0, "Corrupt fields are validated")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("incomplete{")
	f.close()
	var broken := Save.new()
	broken.load_file(path)
	check(broken.unlock_count() == 1, "Malformed JSON starts safely")
	DirAccess.remove_absolute(path)

func _movement() -> void:
	var w := fresh()
	check(w.grounded and is_equal_approx(w.p.y, 226), "Player lands on first roof")
	var start_x: float = w.p.x
	tick(w, 30, {"right": true})
	check(w.p.x > start_x + 40, "Player moves with acceleration")
	w.step(1.0 / 60, {"jump": true})
	check(w.velocity.y < -200 and not w.grounded, "Jump leaves floor")
	tick(w, 10, {"jump": true})
	var held_y: float = w.p.y
	var short := fresh()
	short.step(1.0 / 60, {"jump": true})
	tick(short, 10)
	check(held_y < short.p.y, "Holding jump reaches higher than a tap")
	w = fresh()
	w.p = Vector2(255, 210)
	w.velocity = Vector2(110, 0)
	tick(w, 6, {"right": true})
	check(w.p.x <= 258.1, "Shelf side collision does not tunnel")
	w.p = Vector2(258, 206)
	w.wall = 1
	w.grounded = false
	w.coyote = 0
	w.previous.clear()
	w.step(1.0 / 60, {"jump": true, "right": true})
	check(w.velocity.y < 0 and w.velocity.x < 0, "Wall jump kicks away from wall")
	w = fresh()
	w.step(1.0 / 60, {"dash": true})
	check(w.dash > 0 and w.velocity.x > 300, "Dash provides a burst of speed")
	tick(w, 15)
	check(w.p.x < 245, "Dash brakes promptly instead of coasting into a boss")
	w.step(1.0 / 60, {"dash": true})
	check(w.dash <= 0, "Dash cooldown prevents immediate reuse")
	w.p = Vector2(1140, 220)
	w.hp = 3
	w.step(1.0 / 60, {})
	check(w.checkpoint_index == 1 and w.hp == 12, "Checkpoint heals and stores location")
	w.p.y = 400
	w.step(1.0 / 60, {})
	check(w.dead, "Falling off a roof kills player")
	w.respawn()
	check(w.p == w.checkpoint and w.hp == 12 and not w.dead, "Retry restores checkpoint")

func _combat() -> void:
	var w := fresh()
	w.flux = 0
	w._hostile(w.p - Vector2(0, 18), Vector2.ZERO)
	w.step(1.0 / 60, {"dash": true})
	check(w.hp == 12 and w.flux == 25 and w.bullets.is_empty(), "Dash absorbs shot and awards flux without damage")
	w = fresh()
	w._hostile(w.p - Vector2(0, 18), Vector2.ZERO)
	w.step(1.0 / 60, {})
	check(w.hp == 10 and w.invulnerable > 0, "Hostile hit damages player")
	w.hurt(3, w.p)
	check(w.hp == 10, "Damage grace period prevents instant multi-hit death")
	w = fresh()
	w.flux = 75
	tick(w, 45, {"fire": true})
	w.step(1.0 / 60, {})
	check(w.flux == 50, "Charged shot spends exactly 25 flux")
	check(w.bullets.any(func(b): return b.friendly and b.damage == 6), "Charged shot deals increased damage")
	w = fresh()
	w.flux = 0
	tick(w, 45, {"fire": true})
	w.step(1.0 / 60, {})
	check(w.flux == 0 and not w.bullets.any(func(b): return b.damage > 1), "No flux cannot produce a free charged blast")
	w = fresh()
	w.start(1, [0])
	w.weapon = 1
	w._shoot(true)
	check(w.bullets.size() == 3, "Earned Split Shot fires three projectiles")
	w.start(2, [0, 1])
	w.weapon = 2
	w._shoot(true)
	check(w.bullets[0].radius == 13 and w.bullets[0].damage == 8, "Quake creates a heavy, larger pulse")
	w.start(3, [0, 1, 2])
	w.weapon = 3
	w.p = w.enemies[0].at - Vector2(29, 0)
	w._shoot(true)
	w._update_bullets(1.0 / 60)
	check(w.enemies[0].frozen > 0, "Frost Lance freezes its target")

func _campaign() -> void:
	for stage in 4:
		var w := World.new()
		w.start(stage)
		w.enemies.clear()
		w.p = Vector2(2490, 226)
		w.step(1.0 / 60, {})
		check(w.boss.active and w.boss_announced, "Each district triggers its guardian")
		w.bullets.clear()
		w.boss.exposed = false
		var hp: int = w.boss.hp
		w.bullets.append({"at": w.boss.at - Vector2(0, 25), "velocity": Vector2.ZERO, "friendly": true, "damage": 6, "radius": 8, "life": 1.0, "kind": 0})
		w._update_bullets(1.0 / 60)
		check(w.boss.hp == hp, "Guardian shield blocks damage")
		w.boss.exposed = true
		w.boss.hp = 6
		w.bullets.append({"at": w.boss.at - Vector2(0, 25), "velocity": Vector2.ZERO, "friendly": true, "damage": 6, "radius": 8, "life": 1.0, "kind": 0})
		w._update_bullets(1.0 / 60)
		check(w.finished and w.boss.hp <= 0, "Exposed guardian can be defeated")
		w.hp = 0
		w.step(1.0 / 60, {})
		check(w.finished and not w.dead, "Victory takes precedence over simultaneous damage")
		w.respawn()
		check(not w.boss_announced and not w.boss.active and w.boss.hp == w.boss.max_hp, "Retry resets guardian state")
