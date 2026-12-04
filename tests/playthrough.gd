extends SceneTree

const World = preload("res://scripts/world.gd")

func _initialize() -> void:
	var failures := 0
	for stage in 4:
		var w := World.new()
		var cleared: Array = []
		for previous_stage in stage:
			cleared.append(previous_stage)
		w.start(stage, cleared)
		var jump_frames := 0
		var retries := 0
		for frame in 24000:
			if w.finished:
				break
			if w.dead:
				retries += 1
				if retries > 5:
					break
				w.respawn()
			var floor_ahead := false
			var obstacle := false
			for platform in w.platforms:
				if platform.has_point(w.p + Vector2(24, 4)):
					floor_ahead = true
				if platform.has_point(w.p + Vector2(20, -20)):
					obstacle = true
			if w.grounded and (not floor_ahead or obstacle) and jump_frames <= 0:
				jump_frames = 34
			if w.boss.active and w.grounded and w.boss.at.y < 205 and jump_frames <= 0:
				jump_frames = 34
			jump_frames -= 1
			var danger := false
			for shot in w.bullets:
				if not shot.friendly and shot.at.distance_to(w.p - Vector2(0, 18)) < 29 and shot.at.x > w.p.x - 7:
					danger = true
			var over_gap := true
			for platform in w.platforms:
				if platform.has_point(Vector2(w.p.x, 230)):
					over_gap = false
			var dash: bool = w.dash_cooldown <= 0 and (danger or (over_gap and w.velocity.y > 10))
			var input := {"right": not w.boss.active or w.p.x < 2540, "jump": jump_frames > 0, "fire": frame % 47 < 45, "dash": dash}
			input.weapon = frame < stage * 2 and frame % 2 == 0
			if w.boss.active:
				input.right = false
				if w.p.x > 2540:
					input.left = true
				elif w.p.x < 2510 or w.facing < 0:
					input.right = true
				input.dash = dash and w.facing > 0 and w.p.x < 2560
			w.step(1.0 / 60, input)
		print("District %d: complete=%s retries=%d position=%s hp=%d boss=%d flux=%d" % [stage + 1, w.finished, retries, w.p, w.hp, w.boss.hp, w.flux])
		if not w.finished:
			failures += 1
	quit(1 if failures else 0)
