extends RefCounted

signal cue(kind: String, at: Vector2)
signal boss_entered
signal completed
signal died

const LENGTH := 2900.0
const GRAVITY := 760.0
const SPEED := 118.0
const JUMP := 294.0
const MAX_HP := 12
const FLUX_COST := 25.0
const CHARGE_TIME := 0.65

var stage := 0
var p := Vector2(160, 226)
var velocity := Vector2.ZERO
var facing := 1
var hp := MAX_HP
var flux := 75.0
var shards := 0
var rank := 1
var time := 0.0
var camera := 0.0
var grounded := false
var wall := 0
var coyote := 0.0
var jump_buffer := 0.0
var dash := 0.0
var dash_cooldown := 0.0
var invulnerable := 0.0
var charge := 0.0
var fire_cooldown := 0.0
var checkpoint := Vector2(160, 226)
var checkpoint_index := 0
var boss_announced := false
var finished := false
var dead := false
var weapon := 0
var weapons: Array = [0]
var platforms: Array[Rect2] = []
var enemies: Array[Dictionary] = []
var bullets: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var boss: Dictionary = {}
var previous: Dictionary = {}
var notice := "Dash through shots to collect flux. Hold FIRE, then release!"
var notice_time := 7.0

func start(index: int, unlocked: Array = []) -> void:
	stage = clampi(index, 0, 3)
	weapons = [0]
	for value in unlocked:
		if value in [0, 1, 2]:
			weapons.append(value + 1)
	weapon = 0
	p = Vector2(160, 226)
	velocity = Vector2.ZERO
	hp = MAX_HP
	flux = 75
	shards = 0
	rank = 1
	time = 0
	camera = 0
	dash = 0
	dash_cooldown = 0
	invulnerable = 0
	charge = 0
	fire_cooldown = 0
	grounded = false
	wall = 0
	coyote = 0
	jump_buffer = 0
	checkpoint = p
	checkpoint_index = 0
	boss_announced = false
	finished = false
	dead = false
	previous.clear()
	bullets.clear()
	particles.clear()
	_build_level()

func _build_level() -> void:
	platforms.clear()
	enemies.clear()
	pickups.clear()
	# Landmarks and rest platforms alternate; gaps stay within a buffered jump.
	var grounds := [[0, 520], [590, 420], [1090, 490], [1650, 400], [2140, 760]]
	for g in grounds:
		platforms.append(Rect2(g[0], 226, g[1], 100))
	var shelves := [[270, 176, 115], [680, 166, 130], [850, 119, 90], [1160, 177, 110], [1390, 136, 125], [1760, 172, 110], [1940, 123, 90], [2210, 174, 90]]
	for s in shelves:
		var lift := (stage % 2) * 10
		platforms.append(Rect2(s[0], s[1] - lift, s[2], 14))
	# Walls make the wall-jump route optional instead of blocking the main path.
	platforms.append(Rect2(1480, 196, 32, 30))
	platforms.append(Rect2(2010, 175, 30, 51))
	for x in [350, 740, 950, 1250, 1440, 1800, 1980, 2250]:
		var flying: bool = x in [740, 1440, 1980]
		enemies.append({"at": Vector2(x, 142 if flying else 226), "home": float(x), "hp": 3 + stage, "timer": 0.6 + float(x % 5) * 0.19, "flying": flying, "hit": 0.0, "frozen": 0.0})
	for plat in platforms:
		if plat.size.x < 50:
			continue
		var x: float = plat.position.x + 42
		while x < plat.end.x - 20:
			if x < 2380:
				pickups.append({"at": Vector2(x, plat.position.y - 22), "kind": "shard", "taken": false})
			x += 76
	for x in [650, 1320, 1730, 2310]:
		pickups.append({"at": Vector2(x, 207), "kind": "health", "taken": false})
	boss = {"at": Vector2(2730, 226), "hp": 40 + stage * 10, "max_hp": 40 + stage * 10, "phase": 0.0, "cycle": -1, "active": false, "hit": 0.0, "exposed": false, "frozen": 0.0}

func player_box() -> Rect2:
	return Rect2(p - Vector2(12, 34), Vector2(24, 34))

func step(dt: float, input: Dictionary) -> void:
	if dead or finished:
		return
	time += dt
	invulnerable = maxf(0, invulnerable - dt)
	dash_cooldown = maxf(0, dash_cooldown - dt)
	fire_cooldown = maxf(0, fire_cooldown - dt)
	notice_time = maxf(0, notice_time - dt)
	var axis := float(input.get("right", false)) - float(input.get("left", false))
	if axis != 0 and dash <= 0:
		facing = int(signf(axis))
	if grounded:
		coyote = 0.1
	else:
		coyote -= dt
	if _just(input, "jump"):
		jump_buffer = 0.12
	else:
		jump_buffer -= dt
	if jump_buffer > 0:
		if coyote > 0 or wall != 0:
			velocity.y = -JUMP
			if wall != 0 and not grounded:
				velocity.x = -wall * 195.0
				facing = -wall
				cue.emit("wall_jump", p)
			else:
				cue.emit("jump", p)
			coyote = 0
			jump_buffer = 0
			grounded = false
	if not input.get("jump", false) and velocity.y < -120:
		velocity.y += GRAVITY * dt
	if _just(input, "dash") and dash_cooldown <= 0:
		dash = 0.20
		dash_cooldown = 0.8
		cue.emit("dash", p)
	if dash > 0:
		dash -= dt
		velocity = Vector2(facing * 315, 0)
		if dash <= 0:
			velocity.x = facing * SPEED
		if int(time * 60) % 3 == 0:
			particles.append({"at": p, "life": 0.22, "type": "ghost", "velocity": Vector2.ZERO})
	else:
		velocity.x = move_toward(velocity.x, axis * SPEED, dt * 850)
		velocity.y = minf(velocity.y + GRAVITY * dt, 430)
		if wall != 0 and axis == wall and velocity.y > 65:
			velocity.y = 65
	_move(dt)
	if input.get("fire", false):
		if not previous.get("fire", false):
			_shoot(false)
		charge = minf(1.5, charge + dt)
	elif previous.get("fire", false):
		if charge >= CHARGE_TIME:
			_shoot(true)
		charge = 0
	if _just(input, "weapon"):
		weapon = (weapon + 1) % weapons.size()
		cue.emit("select", p)
	_update_enemies(dt)
	_update_boss(dt)
	_update_bullets(dt)
	_update_pickups()
	for i in range(particles.size() - 1, -1, -1):
		particles[i].life -= dt
		particles[i].at += particles[i].velocity * dt
		if particles[i].life <= 0:
			particles.remove_at(i)
	if p.y > 330:
		hp = 0
	if hp <= 0 and not dead and not finished:
		dead = true
		cue.emit("death", p)
		died.emit()
	for index in [1, 2]:
		var x := 1130 if index == 1 else 2370
		if p.x >= x and checkpoint_index < index:
			checkpoint_index = index
			checkpoint = Vector2(x, 226)
			hp = MAX_HP
			flux = maxf(flux, 75)
			notify("CHECKPOINT  /  Health and flux restored")
			cue.emit("checkpoint", p)
	if p.x >= 2480 and not boss_announced:
		boss_announced = true
		boss.active = true
		bullets.clear()
		boss_entered.emit()
	previous = input.duplicate()

func _just(input: Dictionary, action: String) -> bool:
	return input.get(action, false) and not previous.get(action, false)

func _move(dt: float) -> void:
	p.x += velocity.x * dt
	wall = 0
	for platform in platforms:
		if player_box().intersects(platform):
			if velocity.x > 0:
				p.x = platform.position.x - 12
				wall = 1
			elif velocity.x < 0:
				p.x = platform.end.x + 12
				wall = -1
			velocity.x = 0
	p.x = clampf(p.x, 14 if not boss.active else 2484, LENGTH - 20)
	p.y += velocity.y * dt
	grounded = false
	for platform in platforms:
		if player_box().intersects(platform):
			if velocity.y >= 0:
				p.y = platform.position.y
				grounded = true
			else:
				p.y = platform.end.y + 34
			velocity.y = 0

func _shoot(charged: bool) -> void:
	if fire_cooldown > 0:
		return
	if charged and flux < FLUX_COST:
		notify("Need 25 flux. Dash through a shot or collect shards!")
		charged = false
	if charged:
		flux -= FLUX_COST
	var origin := p + Vector2(facing * 27, -19)
	var kind: int = weapons[weapon] if charged else 0
	var angles := [-0.19, 0.0, 0.19] if kind == 1 else [0.0]
	for angle in angles:
		bullets.append({"at": origin, "velocity": Vector2(facing, 0).rotated(angle) * (280 if kind == 2 else (360 if charged else 310)), "friendly": true, "damage": 8 if kind == 2 else (6 if charged else 1), "radius": 13 if kind == 2 else (8 if charged else 3), "life": 1.7, "kind": kind})
	fire_cooldown = 0.14
	cue.emit("charge" if charged else "shoot", origin)

func _update_enemies(dt: float) -> void:
	for e in enemies:
		if e.hp <= 0:
			continue
		e.hit = maxf(0, e.hit - dt)
		e.frozen = maxf(0, e.frozen - dt)
		if e.frozen > 0:
			continue
		if absf(e.at.x - p.x) > 340:
			continue
		if e.flying:
			e.at.y = 142 + sin(time * 2.3 + e.home) * 19
		else:
			e.at.x = e.home + sin(time * 1.2) * 22
		e.timer -= dt
		if e.timer <= 0:
			var origin: Vector2 = e.at - Vector2(0, 16)
			var direction: Vector2 = (p - Vector2(0, 18) - origin).normalized()
			_hostile(origin, direction * (85 + stage * 13))
			e.timer = 2.0 - stage * 0.15
		if player_box().intersects(Rect2(e.at - Vector2(13, 27), Vector2(26, 27))):
			hurt(2, e.at)

func _hostile(at: Vector2, speed: Vector2) -> void:
	bullets.append({"at": at, "velocity": speed, "friendly": false, "damage": 2, "radius": 4, "life": 5.0, "kind": 0})

func _update_boss(dt: float) -> void:
	if not boss.active or boss.hp <= 0:
		return
	boss.hit = maxf(0, boss.hit - dt)
	boss.frozen = maxf(0, boss.frozen - dt)
	boss.phase += dt * (0.35 if boss.frozen > 0 else 1.0)
	var cycle := int(boss.phase / 3.2)
	var local := fmod(float(boss.phase), 3.2)
	boss.exposed = local > 1.1
	if cycle != boss.cycle:
		boss.cycle = cycle
		var origin: Vector2 = boss.at - Vector2(34, 30)
		var direction: Vector2 = (p - Vector2(0, 20) - origin).normalized()
		for i in range(-1 - stage / 2, 2 + stage / 2):
			_hostile(origin, direction.rotated(i * 0.18) * (110 + stage * 10))
		cue.emit("boss_shoot", origin)
	if stage == 1:
		boss.at.x = 2720 + sin(time * 1.6) * 75
	elif stage == 2:
		boss.at.y = 193 + sin(time * 2.0) * 33
	elif stage == 3:
		boss.at.x = 2720 + sin(time * 1.3) * 50
		boss.at.y = 200 + sin(time * 2.1) * 26
	if player_box().intersects(boss_box()):
		hurt(3, boss.at)

func boss_box() -> Rect2:
	return Rect2(boss.at - Vector2(32, 55), Vector2(64, 55))

func _update_bullets(dt: float) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var b := bullets[i]
		b.at += b.velocity * dt
		b.life -= dt
		var remove: bool = b.life <= 0
		var box := Rect2(b.at - Vector2.ONE * b.radius, Vector2.ONE * b.radius * 2)
		if b.friendly:
			for e in enemies:
				if e.hp > 0 and box.intersects(Rect2(e.at - Vector2(14, 28), Vector2(28, 28))):
					e.hp -= b.damage
					e.hit = 0.12
					if b.kind == 3:
						e.frozen = 2.5
					if b.kind == 2:
						for nearby in enemies:
							if nearby != e and nearby.hp > 0 and nearby.at.distance_to(b.at) < 70:
								nearby.hp -= 5
								burst(nearby.at, "hit")
					burst(b.at, "hit")
					remove = true
					if e.hp <= 0:
						shards += 5
						flux = minf(100, flux + 10)
						cue.emit("explode", e.at)
					break
			if not remove and boss.active and boss.hp > 0 and box.intersects(boss_box()):
				if boss.exposed:
					boss.hp -= b.damage + (2 if b.kind == stage and b.kind > 0 else 0)
					boss.hit = 0.14
					if b.kind == 3:
						boss.frozen = 1.5
					burst(b.at, "hit")
					if boss.hp <= 0:
						finished = true
						cue.emit("victory", boss.at)
						completed.emit()
						return
				else:
					cue.emit("shield", b.at)
				remove = true
		elif box.intersects(player_box().grow(3)):
			if dash > 0:
				flux = minf(100, flux + 25)
				burst(b.at, "absorb")
				cue.emit("absorb", p)
				notify("+25 FLUX  /  Overcharge ready")
			else:
				hurt(b.damage, b.at)
			remove = true
		for platform in platforms:
			if platform.has_point(b.at):
				remove = true
		if remove:
			bullets.remove_at(i)

func _update_pickups() -> void:
	for item in pickups:
		if not item.taken and player_box().grow(9).has_point(item.at):
			item.taken = true
			if item.kind == "health":
				hp = mini(MAX_HP, hp + 4)
				cue.emit("heal", item.at)
			else:
				shards += 1
				flux = minf(100, flux + 3)
				cue.emit("pickup", item.at)
	var new_rank := 1 + shards / 15
	if new_rank > rank:
		rank = new_rank
		hp = mini(MAX_HP, hp + 2)
		notify("RANK UP!  /  +2 health")
		cue.emit("level_up", p)

func hurt(amount: int, origin: Vector2) -> void:
	if invulnerable > 0:
		return
	hp -= amount
	invulnerable = 1.2
	velocity = Vector2(signf(p.x - origin.x) * 170, -100)
	charge = 0
	burst(p - Vector2(0, 16), "hurt")
	cue.emit("hurt", p)

func burst(at: Vector2, type: String) -> void:
	for i in 8:
		particles.append({"at": at, "life": 0.35, "type": type, "velocity": Vector2.from_angle(i * TAU / 8) * 65})

func notify(message: String) -> void:
	notice = message
	notice_time = 3.0

func respawn() -> void:
	p = checkpoint
	velocity = Vector2.ZERO
	hp = MAX_HP
	flux = 75
	dead = false
	finished = false
	invulnerable = 1.5
	dash = 0
	dash_cooldown = 0
	charge = 0
	grounded = false
	wall = 0
	coyote = 0
	jump_buffer = 0
	previous.clear()
	bullets.clear()
	boss.active = false
	boss_announced = false
	boss.hp = boss.max_hp
	boss.phase = 0.0
	boss.cycle = -1
	boss.frozen = 0.0
	notify("Back in the fight. You kept your shards!")
