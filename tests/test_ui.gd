extends SceneTree

const Main = preload("res://scripts/main.gd")
const Password = preload("res://scripts/password.gd")
var failures := 0
var checks := 0

class VolatileSave extends "res://scripts/save_data.gd":
	func load_file(_path := PATH) -> void:
		pass
	func write_file(_path := PATH) -> Error:
		return OK

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var main := Main.new()
	main.save = VolatileSave.new()
	root.add_child(main)
	await process_frame
	main.save.cleared = []
	main.save.intro_seen = false
	main._activate("begin")
	check(main.state == "map", "Title leads to district select")
	main._activate("deploy")
	check(main.state == "cutscene", "First district starts with prologue")
	main._activate("next_line")
	check(main.cut_index == 0 and main.cut_chars == 9999, "First continue reveals line without skipping it")
	main._activate("next_line")
	check(main.cut_index == 1, "Second continue advances dialogue")
	main._activate("skip")
	check(main.state == "play", "Skip enters playable game")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = true
	main._input(key)
	var start: float = main.world.p.x
	for i in 20:
		main._physics_process(1.0 / 60)
	check(main.world.p.x > start + 20, "Real keyboard handler moves player")
	main.keys.clear()
	key.physical_keycode = KEY_Z
	main._input(key)
	check(not main._actions().jump, "Z no longer jumps")
	key.physical_keycode = KEY_W
	main._input(key)
	main._physics_process(1.0 / 60)
	check(main.world.velocity.y < 0, "W jumps through the real keyboard handler")
	main.keys.clear()
	key.physical_keycode = KEY_CTRL
	key.location = KEY_LOCATION_RIGHT
	main._input(key)
	check(not main._actions().fire, "Right Control does not fire")
	key.location = KEY_LOCATION_LEFT
	main._input(key)
	main._physics_process(1.0 / 60)
	check(main._actions().fire and main.world.charge > 0, "Left Control fires and starts charging")
	key.location = KEY_LOCATION_RIGHT
	key.pressed = false
	main._input(key)
	check(main._actions().fire, "Releasing Right Control does not interrupt held Left Control")
	key.location = KEY_LOCATION_LEFT
	main._input(key)
	main._physics_process(1.0 / 60)
	check(not main._actions().fire and main.world.charge == 0, "Releasing Left Control ends the charge")
	key.location = KEY_LOCATION_UNSPECIFIED
	key.pressed = true
	main._focus_lost()
	check(main.state == "pause" and main.keys.is_empty(), "Focus loss pauses and releases keys")
	await process_frame
	await process_frame
	key.physical_keycode = KEY_TAB
	main._input(key)
	key.physical_keycode = KEY_ENTER
	main._input(key)
	check(main.state == "controls", "Pause menu opens keyboard controls with Tab and Enter")
	await process_frame
	await process_frame
	var paused_time: float = main.world.time
	var paused_position: Vector2 = main.world.p
	key.physical_keycode = KEY_D
	main._input(key)
	for i in 20:
		main._physics_process(1.0 / 60)
	check(main.world.time == paused_time and main.world.p == paused_position, "Controls screen keeps gameplay frozen")
	check(main.buttons[0].id == "pause", "Controls Back button leads to pause")
	main._activate(main.buttons[0].id)
	check(main.state == "pause" and main.keys.is_empty(), "Returning from controls stays paused and releases held keys")
	for back_key in [KEY_ESCAPE, KEY_P]:
		main._activate("controls")
		key.physical_keycode = back_key
		main._input(key)
		check(main.state == "pause", "Controls shortcut returns to pause without resuming")
	main._activate("help")
	await process_frame
	await process_frame
	check(main.buttons[0].id == "title", "Title-screen help still returns to the title")
	main._activate("resume")
	check(main.state == "play" and not main._actions().right, "Resume does not retain movement")
	main.touch.regions = main._control_positions(Vector2(960, 540))
	for pair in [[0, "right"], [1, "jump"], [2, "fire"]]:
		var event := InputEventScreenTouch.new()
		event.index = pair[0]
		event.position = main.touch.regions[pair[1]].get_center()
		event.pressed = true
		main._input(event)
	check(main._actions().right and main._actions().jump and main._actions().fire, "Game screen routes three simultaneous fingers")
	main._layout_changed()
	check(main.touch.fingers.is_empty(), "Rotation clears touches")
	main.world.start(0)
	for pair in [[0, "right"], [1, "fire"]]:
		var event := InputEventScreenTouch.new()
		event.index = pair[0]
		event.position = main.touch.regions[pair[1]].get_center()
		event.pressed = true
		main._input(event)
	for i in 42:
		main._physics_process(1.0 / 60)
	var slide := InputEventScreenDrag.new()
	slide.index = 1
	slide.position = main.touch.regions.jump.get_center()
	main._input(slide)
	main._physics_process(1.0 / 60)
	check(main.world.velocity.y < 0 and main.world.charge >= main.World.CHARGE_TIME, "Two-thumb slide jumps in-game while preserving Overcharge")
	slide.position = main.touch.regions.dash.get_center()
	main._input(slide)
	main._physics_process(1.0 / 60)
	check(main.world.dash > 0 and main._actions().fire, "Action thumb can roll onto Dash without losing charge")
	var lift := InputEventScreenTouch.new()
	lift.index = 1
	lift.pressed = false
	lift.position = slide.position
	main._input(lift)
	main._physics_process(1.0 / 60)
	check(main.world.charge == 0 and main.world.bullets.any(func(b): return b.friendly and b.damage >= 6), "Lifting the action thumb fires the charged shot")
	check(main._actions().right, "Lifting the action thumb keeps the movement thumb active")
	main._layout_changed()
	check(not main._actions().fire and not main._actions().right, "Rotation also releases latched charge and movement")
	# Use CSS-sized safe content areas, including small phones and notched landscape.
	for phone in [Vector2(320, 548), Vector2(390, 763), Vector2(430, 839), Vector2(568, 320), Vector2(667, 375), Vector2(750, 369), Vector2(838, 409), Vector2(1024, 748)]:
		var scale := minf(phone.x / 960, phone.y / 540)
		var logical: Vector2 = phone / scale
		var controls: Dictionary = main._control_positions(logical)
		for action in controls:
			var target: Rect2 = controls[action]
			check(Rect2(Vector2.ZERO, logical).grow(-24).encloses(target), "%s stays comfortably inside safe canvas %s" % [action, phone])
			check(target.size.x * scale >= 44 and target.size.y * scale >= 44, "%s has a 44 CSS-pixel touch target at %s" % [action, phone])
			for other in controls:
				if action < other:
					check(not target.intersects(controls[other]), "%s and %s do not overlap at %s" % [action, other, phone])
	main.world.p = Vector2(2490, 226)
	main._physics_process(1.0 / 60)
	check(main.state == "cutscene", "Guardian encounter opens boss cutscene")
	main._activate("skip")
	check(main.state == "play" and main.world.boss.active, "Skipping guardian dialogue keeps boss active")
	main._stage_complete()
	check(main.state == "clear" and main.save.cleared.has(0), "Victory saves cleared district")
	main._activate("password")
	check(Password.decode(main.matrix).cleared == [0], "Victory password represents earned progress")
	main._activate("enter_password")
	main.matrix = Password.encode([0, 1, 2])
	main._activate("restore")
	check(main.state == "map" and main.save.unlock_count() == 4, "Password restores stage and weapon unlocks")
	main.matrix = Password.encode([0])
	main._activate("restore")
	check(main.save.unlock_count() == 4, "Older password never erases newer progress")
	main.selected = 3
	main._stage_complete()
	main._activate("continue")
	check(main.state == "cutscene" and main.cut_next == "credits", "Final victory launches ending")
	main._activate("skip")
	check(main.state == "credits", "Ending reaches credits")
	main._activate("archive")
	main._activate("finale")
	check(main.state == "cutscene" and main.cut_next == "archive", "Unlocked ending replays from archive")
	# Verify every visible button remains inside a phone-sized logical viewport.
	for viewport_size in [Vector2i(960, 540), Vector2i(960, 1706), Vector2i(1169, 540)]:
		root.size = viewport_size
		await process_frame
		for screen in ["title", "map", "help", "controls", "settings", "archive", "password", "cutscene", "play", "pause", "dead", "clear", "credits"]:
			main._set_state(screen)
			await process_frame
			await process_frame
			for button in main.buttons:
				check(Rect2(Vector2.ZERO, Vector2(viewport_size)).encloses(button.box), "%s button %s fits %s" % [screen, button.id, viewport_size])
	print("UI flow: %d checks, %d failures" % [checks, failures])
	main.free()
	quit(1 if failures else 0)
