extends Node2D

const Campaign = preload("res://scripts/campaign.gd")
const World = preload("res://scripts/world.gd")
const Save = preload("res://scripts/save_data.gd")
const Password = preload("res://scripts/password.gd")
const Touch = preload("res://scripts/touch_input.gd")
const Sound = preload("res://scripts/sound.gd")
const DISPLAY = preload("res://assets/display.ttf")
const UI = preload("res://assets/ui.ttf")
const PIXEL = preload("res://assets/pixel.ttf")
const CYAN_ART = preload("res://assets/cyan.webp")
const CHARGE_SHADER = preload("res://assets/charge.gdshader")
const PINK_ART = preload("res://assets/pink.webp")
const MASCOT = preload("res://assets/mascot.webp")
const NIB_ART = preload("res://assets/nib.tres")
const BACKGROUNDS = [preload("res://assets/reactor.webp"), preload("res://assets/flats.webp"), preload("res://assets/port.webp"), preload("res://assets/city.webp")]
const INK := Color("100e24")
const CREAM := Color("fff2d5")
const GOLD := Color("ffda45")
const PINK := Color("ff318e")
const CYAN := Color("54efeb")
const MUTED := Color("a49cb7")
const TERRAIN_PALETTES := [
	[Color("0b1824"), Color("20333e"), Color("3c5760"), Color("8aa6a4"), Color("9dcc69")],
	[Color("211923"), Color("493b3a"), Color("746051"), Color("bba17d"), Color("e8ad66")],
	[Color("0d1b31"), Color("263d56"), Color("46647d"), Color("9ac9db"), Color("93e1f0")],
	[Color("18162c"), Color("39314d"), Color("62536e"), Color("ad98b9"), Color("ed72b3")]
]

var save := Save.new()
var world := World.new()
var touch := Touch.new()
var sound: Node
var state := "title"
var selected := 0
var clock := 0.0
var cut_lines: Array = []
var cut_index := 0
var cut_chars := 0.0
var cut_next := "play"
var cut_label := "PROLOGUE / BORROWED THUNDER"
var buttons: Array[Dictionary] = []
var focus := 0
var hover := ""
var keys: Dictionary = {}
var pressed_button := ""
var matrix := 0
var password_edit := false
var message := ""
var message_time := 0.0
var shake := 0.0
var clear_time := 0.0
var capture_path := ""
var capture_ticks := 0
var code_entry: LineEdit
var charge_viewport: SubViewport
var charge_material: ShaderMaterial

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	save.load_file()
	sound = Sound.new()
	add_child(sound)
	_sync_sound()
	world.cue.connect(_cue)
	world.boss_entered.connect(_boss_intro)
	world.completed.connect(_stage_complete)
	world.died.connect(func(): _set_state("dead"))
	get_window().focus_exited.connect(_focus_lost)
	get_viewport().size_changed.connect(_layout_changed)
	code_entry = LineEdit.new()
	code_entry.placeholder_text = "AGZ-1234"
	code_entry.max_length = 8
	code_entry.add_theme_font_override("font", UI)
	code_entry.add_theme_font_size_override("font_size", 26)
	code_entry.text_submitted.connect(func(_text): _load_typed_code())
	add_child(code_entry)
	code_entry.hide()
	_setup_charge_effect()
	_web_status()
	# Scripted captures exercise the same game scene with real rendering.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture_path = arg.trim_prefix("--capture=")
		if arg == "--show-game":
			world.start(0)
			state = "play"
		if arg == "--show-cutscene":
			_cutscene(Campaign.INTRO, "title", "PROLOGUE / BORROWED THUNDER")

func _physics_process(dt: float) -> void:
	if state == "play":
		world.step(dt, _actions())

func _process(dt: float) -> void:
	clock += dt
	cut_chars += dt * 42
	shake = maxf(0, shake - dt)
	message_time = maxf(0, message_time - dt)
	clear_time += dt
	_update_charge_effect()
	queue_redraw()
	if not capture_path.is_empty():
		capture_ticks += 1
		if capture_ticks == 30:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(capture_path)
			get_tree().quit()

func _setup_charge_effect() -> void:
	charge_viewport = SubViewport.new()
	charge_viewport.size = Vector2i(118, 89)
	charge_viewport.transparent_bg = true
	charge_viewport.disable_3d = true
	charge_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(charge_viewport)
	var sprite := Sprite2D.new()
	sprite.texture = CYAN_ART
	sprite.position = Vector2(59, 44.5)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	charge_material = ShaderMaterial.new()
	charge_material.shader = CHARGE_SHADER
	charge_material.set_shader_parameter("charge_art", CYAN_ART)
	sprite.material = charge_material
	charge_viewport.add_child(sprite)

func _update_charge_effect() -> void:
	var visible_charge := world.charge > 0 and state in ["play", "pause", "dead", "clear"]
	charge_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible_charge else SubViewport.UPDATE_DISABLED
	if visible_charge:
		charge_material.set_shader_parameter("charge", minf(1.0, world.charge / World.CHARGE_TIME))
		charge_material.set_shader_parameter("effect_time", world.time)
		charge_material.set_shader_parameter("animate", not save.reduced_motion)
		charge_material.set_shader_parameter("charge_color", CYAN if world.flux >= World.FLUX_COST else Color("bd9875"))

func _actions() -> Dictionary:
	return {
		"left": _held("left", [KEY_A, KEY_LEFT]),
		"right": _held("right", [KEY_D, KEY_RIGHT]),
		"jump": _held("jump", [KEY_W, KEY_SPACE, KEY_UP]),
		"fire": _held("fire", [KEY_CTRL]),
		"dash": _held("dash", [KEY_K, KEY_SHIFT]),
		"weapon": _held("weapon", [KEY_Q, KEY_C])
	}

func _held(action: String, codes: Array) -> bool:
	if touch.held(action):
		return true
	for code in codes:
		if keys.get(code, false):
			return true
	return false

func _input(event: InputEvent) -> void:
	if is_instance_valid(code_entry) and code_entry.has_focus() and event is InputEventKey:
		if event.keycode != KEY_ESCAPE:
			return
		code_entry.release_focus()
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		if code == KEY_CTRL and event.location == KEY_LOCATION_RIGHT:
			return
		keys[code] = event.pressed
		if not event.pressed or event.echo:
			return
		if code in [KEY_ESCAPE, KEY_P] and state == "controls":
			_set_state("pause")
			return
		if code in [KEY_ESCAPE, KEY_P] and state in ["play", "pause"]:
			_set_state("pause" if state == "play" else "play")
			return
		if state == "play":
			return
		if state == "cutscene" and code in [KEY_ENTER, KEY_SPACE]:
			_next_line()
			return
		if code == KEY_ESCAPE:
			if state == "cutscene":
				_end_cutscene()
			else:
				_set_state("title")
			return
		if buttons.is_empty():
			return
		if code in [KEY_TAB, KEY_DOWN, KEY_RIGHT, KEY_UP, KEY_LEFT]:
			var direction := -1 if code in [KEY_UP, KEY_LEFT] or event.shift_pressed else 1
			focus = posmod(focus + direction, buttons.size())
			sound.play("select")
		elif code in [KEY_ENTER, KEY_SPACE]:
			_activate(buttons[clampi(focus, 0, buttons.size() - 1)].id)
	elif event is InputEventScreenTouch:
		if event.pressed:
			if state == "play" and touch.action_at(event.position) != "":
				touch.press(event.index, event.position)
			else:
				pressed_button = _button_at(event.position)
		else:
			touch.release(event.index)
			var id := _button_at(event.position)
			if id == pressed_button and id != "":
				_activate(id)
			pressed_button = ""
	elif event is InputEventScreenDrag:
		touch.drag(event.index, event.position)
	elif event is InputEventMouseMotion:
		hover = _button_at(event.position)
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hover != "" else Input.CURSOR_ARROW)
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			touch.drag(-1, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if state == "play" and touch.action_at(event.position) != "":
				touch.press(-1, event.position)
			else:
				pressed_button = _button_at(event.position)
		else:
			touch.release(-1)
			var id := _button_at(event.position)
			if id == pressed_button and id != "":
				_activate(id)
			pressed_button = ""

func _focus_lost() -> void:
	keys.clear()
	touch.clear()
	if state == "play":
		_set_state("pause")

func _layout_changed() -> void:
	touch.clear()
	buttons.clear()
	queue_redraw()
	_web_status()

func _web_status() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.getElementById('canvas').dataset.screen = %s; document.getElementById('canvas').dataset.progress = %s; document.getElementById('canvas').setAttribute('aria-label', %s);" % [JSON.stringify(state), JSON.stringify(str(save.cleared)), JSON.stringify("Atomic GorillaZ: " + state + ". Use Tab and Enter for menus. Move A/D, jump W or Space, fire Left Ctrl, dash K, weapon Q, pause Escape.")])

func _button_at(at: Vector2) -> String:
	for button in buttons:
		if button.box.has_point(at) and not button.get("disabled", false):
			return button.id
	return ""

func _set_state(next: String) -> void:
	state = next
	_web_status()
	if is_instance_valid(code_entry):
		code_entry.visible = next == "password" and password_edit
		if not code_entry.visible:
			code_entry.release_focus()
	focus = 0
	keys.clear()
	touch.clear()
	pressed_button = ""
	buttons.clear()
	queue_redraw()

func _activate(id: String) -> void:
	sound.play("select")
	sound.sync()
	if id.begins_with("district_"):
		selected = int(id.trim_prefix("district_"))
		return
	if id.begins_with("dot_"):
		matrix ^= 1 << int(id.trim_prefix("dot_"))
		return
	match id:
		"begin":
			selected = mini(save.unlock_count() - 1, 3)
			_set_state("map")
		"deploy":
			if selected >= save.unlock_count():
				return
			world.start(selected, save.cleared)
			if selected == 0 and not save.intro_seen:
				save.intro_seen = true
				_persist()
				_cutscene(Campaign.INTRO + Campaign.BRIEFINGS[0], "play", "PROLOGUE / BORROWED THUNDER")
			else:
				_cutscene(Campaign.BRIEFINGS[selected], "play", Campaign.STAGES[selected].name)
		"title": _set_state("title")
		"map": _set_state("map")
		"help": _set_state("help")
		"controls": _set_state("controls")
		"settings": _set_state("settings")
		"archive": _set_state("archive")
		"prologue": _cutscene(Campaign.INTRO, "archive", "PROLOGUE / BORROWED THUNDER")
		"finale":
			if save.cleared.has(3):
				_cutscene(Campaign.ENDING, "archive", "EPILOGUE / SHARED CIRCUIT")
		"next_line": _next_line()
		"skip": _end_cutscene()
		"pause": _set_state("pause")
		"resume": _set_state("play")
		"retry":
			world.respawn()
			_set_state("play")
		"continue":
			if selected == 3:
				_cutscene(Campaign.ENDING, "credits", "EPILOGUE / SHARED CIRCUIT")
			else:
				selected += 1
				_set_state("map")
		"mute":
			save.muted = not save.muted
			_sync_sound()
			_persist()
		"music":
			save.music = not save.music
			_sync_sound()
			_persist()
		"touch":
			save.touch = not save.touch
			_persist()
		"motion":
			save.reduced_motion = not save.reduced_motion
			_persist()
		"password":
			matrix = Password.encode(save.cleared)
			password_edit = false
			_set_state("password")
		"enter_password":
			matrix = 0
			code_entry.text = ""
			password_edit = true
			_set_state("password")
		"copy_password":
			DisplayServer.clipboard_set(Password.code(matrix))
			_toast("Password copied: " + Password.code(matrix))
		"paste_password": _load_typed_code()
		"restore":
			var result := Password.decode(matrix)
			if not result.valid:
				_toast("Grid not recognized. Check the four rows and try again.")
			else:
				# Restoring merges progress so an older password cannot erase a newer run.
				for stage in result.cleared:
					if not save.cleared.has(stage):
						save.cleared.append(stage)
				_persist()
				selected = mini(save.unlock_count() - 1, 3)
				_set_state("map")
				_toast("Progress restored. Your guardian weapons are ready.")

func _load_typed_code() -> void:
	var parsed := Password.parse_code(code_entry.text)
	if parsed >= 0:
		matrix = parsed
		code_entry.release_focus()
		_toast("Code loaded into the grid. Choose Restore adventure.")
	else:
		_toast("Enter four characters after AGZ-, or recreate your dot grid.")

func _persist() -> void:
	if save.write_file() != OK:
		_toast("Save unavailable. Keep your password grid to restore progress.")

func _sync_sound() -> void:
	sound.muted = save.muted
	sound.music_enabled = save.music
	sound.sync()

func _toast(text: String) -> void:
	message = text
	message_time = 4

func _cutscene(lines: Array, next: String, label: String) -> void:
	cut_lines = lines
	cut_index = 0
	cut_chars = 0
	cut_next = next
	cut_label = label
	_set_state("cutscene")

func _next_line() -> void:
	if cut_chars < str(cut_lines[cut_index][1]).length():
		cut_chars = 9999
		return
	cut_index += 1
	cut_chars = 0
	if cut_index >= cut_lines.size():
		_end_cutscene()

func _end_cutscene() -> void:
	_set_state(cut_next)
	world.previous.clear()

func _boss_intro() -> void:
	_cutscene(Campaign.BOSS_INTROS[selected], "play", "WARNING / " + Campaign.STAGES[selected].boss)

func _stage_complete() -> void:
	if not save.cleared.has(selected):
		save.cleared.append(selected)
	save.best_shards = maxi(save.best_shards, world.shards)
	_persist()
	clear_time = 0
	_set_state("clear")

func _cue(kind: String, _at: Vector2) -> void:
	sound.play(kind)
	if kind in ["hurt", "charge", "explode"] and not save.reduced_motion:
		shake = 0.12

func _draw() -> void:
	buttons.clear()
	var size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	match state:
		"title": _draw_title(size)
		"map": _draw_map(size)
		"play", "pause", "dead", "clear":
			_draw_game(size)
			if state != "play":
				_draw_overlay(size)
		"cutscene": _draw_cutscene(size)
		"password": _draw_password(size)
		"help", "controls": _draw_help(size, state == "controls")
		"settings": _draw_settings(size)
		"archive": _draw_archive(size)
		"credits": _draw_credits(size)
	if message_time > 0:
		var box := Rect2(24, size.y - 64, size.x - 48, 48)
		draw_rect(box, Color("25223c"))
		draw_rect(Rect2(box.position, Vector2(4, box.size.y)), GOLD)
		_center(message, box.position + Vector2(box.size.x / 2, 30), 20, CREAM, UI)

func _text(text: String, at: Vector2, size := 24, color := CREAM, font: Font = UI) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _center(text: String, at: Vector2, size := 24, color := CREAM, font: Font = UI) -> void:
	_text(text, at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2, 0), size, color, font)

func _wrapped(text: String, at: Vector2, width: float, font_size := 24, color := CREAM, font: Font = UI) -> float:
	var y := at.y
	var line := ""
	for word in text.split(" "):
		var candidate := word if line == "" else line + " " + word
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width and line != "":
			_text(line, Vector2(at.x, y), font_size, color, font)
			y += font_size * 1.35
			line = word
		else:
			line = candidate
	_text(line, Vector2(at.x, y), font_size, color, font)
	return y + font_size * 1.35

func _button(id: String, label: String, box: Rect2, primary := false, disabled := false) -> void:
	var active: bool = hover == id or focus == buttons.size()
	buttons.append({"id": id, "box": box, "disabled": disabled})
	var color := GOLD if primary else Color("26213e")
	if disabled:
		color = Color("191627")
	draw_rect(Rect2(box.position + Vector2(0, 4), box.size), Color("080711"))
	draw_rect(box, color.lightened(0.12) if active and not disabled else color)
	if active and not disabled:
		draw_rect(box.grow(3), CREAM, false, 2)
	var font_size := 44 if get_viewport_rect().size.y > get_viewport_rect().size.x else 25
	_center(label, box.get_center() + Vector2(0, font_size * 0.3), font_size, MUTED if disabled else (INK if primary else CREAM), DISPLAY)

func _cover(texture: Texture2D, box: Rect2, tint := Color.WHITE) -> void:
	var source := Vector2(texture.get_width(), texture.get_height())
	var factor := maxf(box.size.x / source.x, box.size.y / source.y)
	var region := Rect2((source - box.size / factor) / 2, box.size / factor)
	draw_texture_rect_region(texture, box, region, tint)

func _stripes(at: Vector2, count: int) -> void:
	for i in count:
		draw_colored_polygon(PackedVector2Array([at + Vector2(i * 18, 0), at + Vector2(i * 18 + 10, 0), at + Vector2(i * 18 + 2, 12), at + Vector2(i * 18 - 8, 12)]), GOLD)

func _header(title: String, subtitle: String, size: Vector2, back_action := "title") -> void:
	var portrait := size.y > size.x
	_text(title, Vector2(44, 88 if portrait else 72), 65 if portrait else 48, CREAM, DISPLAY)
	_wrapped(subtitle, Vector2(46, 153 if portrait else 104), size.x - 88, 31 if portrait else 21, MUTED)
	_button(back_action, "Back", Rect2(size.x - 224, 35, 180, 85) if portrait else Rect2(size.x - 144, 35, 100, 48))
	draw_line(Vector2(44, 200 if portrait else 125), Vector2(size.x - 44, 200 if portrait else 125), Color("443450"), 2)

func _draw_title(size: Vector2) -> void:
	var portrait := size.y > size.x
	_cover(BACKGROUNDS[3], Rect2(Vector2.ZERO, size), Color(0.55, 0.5, 0.72))
	for i in 16:
		draw_rect(Rect2(size.x * i / 16.0, 0, size.x / 16 + 1, size.y), Color(0.035, 0.025, 0.085, 0.9 - i * 0.033))
	var art_w := size.x * (0.80 if portrait else 0.49)
	var art_pos := Vector2(size.x * (0.15 if portrait else 0.49), size.y * (0.26 if portrait else 0.16))
	if not save.reduced_motion:
		art_pos.y += sin(clock * 1.6) * 4
	draw_texture_rect(MASCOT, Rect2(art_pos + Vector2(9, 12), Vector2(art_w, art_w * 176 / 246)), false, Color(0, 0, 0, 0.5))
	draw_texture_rect(MASCOT, Rect2(art_pos, Vector2(art_w, art_w * 176 / 246)), false)
	var x := 54.0
	var title_y := size.y * (0.12 if portrait else 0.25)
	_text("ATOMIC", Vector2(x, title_y), 103 if portrait else 94, CREAM, DISPLAY)
	_text("GORILLAZ", Vector2(x - 3, title_y + 99), 122 if portrait else 111, GOLD, DISPLAY)
	_text("BORROWED THUNDER", Vector2(x + 3, title_y + 132), 13, CYAN, PIXEL)
	_stripes(Vector2(size.x - 207, 28), 10)
	var menu_y := size.y * (0.63 if portrait else 0.64)
	_text("Catch lightning. Bring your city home.", Vector2(x, menu_y - 30), 38 if portrait else 24, CREAM, UI)
	_button("begin", "Continue adventure" if not save.cleared.is_empty() else "Begin adventure", Rect2(x, menu_y, size.x - 108 if portrait else 300, 120 if portrait else 60), true)
	_button("enter_password", "Enter password", Rect2(x, menu_y + (150 if portrait else 76), 530 if portrait else 190, 110 if portrait else 48))
	_button("archive", "Story", Rect2(x + (560 if portrait else 206), menu_y + (150 if portrait else 76), size.x - 668 if portrait else 94, 110 if portrait else 48))
	var footer_y := size.y - 50
	_button("help", "How to play", Rect2(x, size.y - 220, 410, 100) if portrait else Rect2(x, footer_y - 9, 144, 42))
	_button("settings", "Options", Rect2(x + 440, size.y - 220, size.x - 548, 100) if portrait else Rect2(x + 160, footer_y - 9, 115, 42))
	_text("OVERGROWNASIAN STUDIOS", Vector2(54 if portrait else size.x - 293, size.y - (55 if portrait else 25)), 17 if portrait else 10, CREAM, PIXEL)

func _draw_map(size: Vector2) -> void:
	_header("Choose your district", "Free the guardians. Take back the skyline.", size)
	var portrait := size.y > size.x
	var card_w := (size.x - 108) / (2 if portrait else 4)
	var card_h := 220.0 if portrait else 130.0
	for i in 4:
		var x := 44 + (i % (2 if portrait else 4)) * (card_w + 7)
		var y := (235 if portrait else 150) + (i / 2 if portrait else 0) * (card_h + 20)
		var box := Rect2(x, y, card_w, card_h)
		var locked := i >= save.unlock_count()
		_cover(BACKGROUNDS[i], box, Color(0.35, 0.35, 0.4) if locked else Color.WHITE)
		draw_rect(Rect2(x, y + card_h - 44, card_w, 44), Color(0.04, 0.03, 0.08, 0.92))
		_text("%02d  %s" % [i + 1, Campaign.STAGES[i].name], Vector2(x + 12, y + card_h - 12), 33 if portrait else 21, CREAM if not locked else MUTED, DISPLAY)
		if save.cleared.has(i):
			_text("CLEAR", Vector2(x + 12, y + 25), 10, CYAN, PIXEL)
		elif locked:
			_text("LOCKED", Vector2(x + 12, y + 25), 10, MUTED, PIXEL)
		buttons.append({"id": "district_%d" % i, "box": box})
		if i == selected:
			draw_rect(box.grow(3), GOLD, false, 3)
		elif focus == buttons.size() - 1 or hover == "district_%d" % i:
			draw_rect(box, CREAM, false, 2)
	var info_y := 780.0 if portrait else 325.0
	var stage: Dictionary = Campaign.STAGES[selected]
	_text(stage.name, Vector2(46, info_y), 64 if portrait else 45, Color(stage.color), DISPLAY)
	_wrapped(stage.brief, Vector2(47, info_y + (64 if portrait else 36)), size.x - 94 if portrait else size.x * 0.58, 36 if portrait else 22)
	_text("Guardian: " + stage.boss, Vector2(47, info_y + (200 if portrait else 100)), 34 if portrait else 20, MUTED)
	_text("Earn: " + stage.reward, Vector2(47, info_y + (250 if portrait else 127)), 34 if portrait else 20, CYAN)
	var action_y := size.y - (320 if portrait else 67)
	_button("deploy", "Enter district" if selected < save.unlock_count() else "Clear the previous district", Rect2(44, action_y, size.x - 88 if portrait else 310, 115 if portrait else 52), true, selected >= save.unlock_count())
	_button("password", "Your password", Rect2(44, action_y + 145, size.x - 88, 105) if portrait else Rect2(size.x - 249, action_y, 205, 52))
	if not portrait:
		draw_texture_rect(PINK_ART, Rect2(size.x - 280, info_y - 23, 215, 154), false, Color(stage.color))

func _draw_game(size: Vector2) -> void:
	var portrait := size.y > size.x
	var scale_factor := size.x / 360 if portrait else size.y / 270
	var top := 240.0 if portrait else 0.0
	var view_width := size.x / scale_factor
	var camera := clampf(world.p.x - view_width * 0.34, 0, World.LENGTH - view_width)
	if world.boss.active:
		camera = World.LENGTH - view_width
	world.camera = camera
	var art: Texture2D = BACKGROUNDS[world.stage]
	var bg_width := 270.0 * art.get_width() / art.get_height()
	draw_set_transform(Vector2(0, top), 0, Vector2.ONE * scale_factor)
	var offset := fmod(camera * 0.18, bg_width)
	for i in range(-1, int(view_width / bg_width) + 2):
		draw_texture_rect(art, Rect2(i * bg_width - offset, 0, bg_width + 1, 270), false, Color(0.66, 0.66, 0.78))
	var jitter := Vector2(sin(clock * 97), cos(clock * 83)) * shake * 12
	draw_set_transform(Vector2(-camera, 0) * scale_factor + Vector2(0, top) + jitter, 0, Vector2.ONE * scale_factor)
	var accent := Color(Campaign.STAGES[world.stage].color)
	var terrain: Array = TERRAIN_PALETTES[world.stage]
	for platform in world.platforms:
		if platform.size.y == 14 and platform.end.x >= camera and platform.position.x <= camera + view_width:
			_draw_platform_supports(platform, terrain)
	for platform in world.platforms:
		if platform.end.x < camera or platform.position.x > camera + view_width:
			continue
		_draw_platform(platform, terrain, camera, view_width)
	for x in [1130, 2370]:
		draw_rect(Rect2(x - 4, 178, 8, 48), Color("374658"))
		draw_circle(Vector2(x, 182), 8, CYAN if world.checkpoint.x >= x else GOLD)
		draw_circle(Vector2(x, 182), 4, CREAM)
	for item in world.pickups:
		if item.taken or absf(item.at.x - camera - view_width / 2) > view_width:
			continue
		var at: Vector2 = item.at + Vector2(0, 0 if save.reduced_motion else sin(clock * 3 + item.at.x) * 2)
		if item.kind == "health":
			draw_rect(Rect2(at - Vector2(6, 6), Vector2(12, 12)), Color("173c41"))
			draw_rect(Rect2(at - Vector2(4, 1), Vector2(8, 3)), CYAN)
			draw_rect(Rect2(at - Vector2(1, 4), Vector2(3, 8)), CYAN)
		else:
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -5), at + Vector2(4, 0), at + Vector2(0, 5), at + Vector2(-4, 0)]), GOLD)
	for e in world.enemies:
		if e.hp <= 0 or absf(e.at.x - camera - view_width / 2) > view_width:
			continue
		_draw_robot(e.at, e.flying, CREAM if e.hit > 0 else (CYAN if e.frozen > 0 else PINK))
	if world.boss.active and world.boss.hp > 0:
		var at: Vector2 = world.boss.at
		draw_texture_rect(PINK_ART, Rect2(at - Vector2(48, 68), Vector2(96, 69)), false, CREAM if world.boss.hit > 0 else Color.WHITE)
		if not world.boss.exposed:
			draw_arc(at - Vector2(0, 30), 46, 0, TAU, 32, Color(0.4, 0.9, 1, 0.7), 2)
		else:
			draw_circle(at - Vector2(0, 30), 6, GOLD)
		draw_rect(Rect2(2472, 100, 3, 126), PINK)
	for b in world.bullets:
		var color := CYAN if b.friendly else PINK
		if b.friendly and b.damage > 1:
			color = GOLD
			draw_circle(b.at, b.radius + 3, Color(color, 0.18))
		draw_rect(Rect2(b.at - Vector2(b.radius, b.radius), Vector2.ONE * b.radius * 2), color)
		draw_rect(Rect2(b.at - Vector2.ONE, Vector2.ONE * 2), CREAM)
	for particle in world.particles:
		if particle.type == "ghost":
			draw_texture_rect(CYAN_ART, Rect2(particle.at - Vector2(27, 38), Vector2(54, 39)), false, Color(0.3, 1, 1, particle.life * 1.8))
		else:
			draw_rect(Rect2(particle.at, Vector2.ONE * 3), CYAN if particle.type == "absorb" else GOLD)
	var bob := 0.0
	if world.grounded and absf(world.velocity.x) > 20 and not save.reduced_motion:
		bob = sin(clock * 26) * 1.4
	var visible_player := world.invulnerable <= 0 or int(clock * 12) % 2 == 0
	if visible_player:
		var pos := world.p + Vector2(0, bob)
		var rect := Rect2(pos - Vector2(27, 38), Vector2(54, 39))
		var art_texture: Texture2D = CYAN_ART
		if world.charge > 0:
			# Keep the original sprite aligned inside the eight-pixel render margin.
			var margin := Vector2(8.0 * 54 / 102, 8.0 * 39 / 73)
			rect.position -= margin
			rect.size += margin * 2
			art_texture = charge_viewport.get_texture()
		if world.facing > 0:
			# draw_texture_rect flips a negative width within the same rectangle.
			rect.size.x *= -1
		draw_texture_rect(art_texture, rect, false)
	# Nib follows a little above Zed, a visible party member from the prologue.
	_draw_nib(world.p + Vector2(-world.facing * 33, -54 + sin(clock * 4) * 2), 0.7)
	draw_set_transform(Vector2.ZERO)
	if portrait:
		draw_rect(Rect2(0, top + 270 * scale_factor, size.x, size.y), INK)
		_text(Campaign.STAGES[selected].name, Vector2(44, top + 270 * scale_factor + 74), 56, accent, DISPLAY)
		_wrapped("Slide the left pad to move. Hold FIRE, slide that thumb to JUMP or DASH, then lift to shoot. Catch enemy shots with a dash to refill flux.", Vector2(44, top + 270 * scale_factor + 132), size.x - 88, 36, MUTED)
	_draw_hud(size, portrait)
	if state == "play":
		if save.touch or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
			_draw_controls(size)
		else:
			touch.regions.clear()
			_center("A/D  MOVE     W/SPACE  JUMP     LEFT CTRL  FIRE     K  DASH     Q  WEAPON", Vector2(size.x / 2, size.y - 17), 16, CREAM)

func _draw_platform_supports(platform: Rect2, palette: Array) -> void:
	var left := platform.position.x + 15
	var right := platform.end.x - 15
	var top := platform.end.y
	var bottom := 226.0
	var shadow: Color = palette[0]
	var steel: Color = palette[2].darkened(0.35)
	# These recessed braces sit behind the playable platform, like background girders.
	for x in [left, right]:
		draw_rect(Rect2(x - 4, top, 8, bottom - top), shadow)
		draw_rect(Rect2(x - 2, top, 3, bottom - top), steel)
		for y in range(int(top) + 6, int(bottom), 18):
			draw_rect(Rect2(x - 4, y, 8, 3), palette[1])
			draw_rect(Rect2(x - 1, y, 1, 1), palette[3])
	var cross_y := top + 6
	while cross_y + 24 < bottom:
		draw_line(Vector2(left, cross_y), Vector2(right, cross_y + 24), shadow, 4)
		draw_line(Vector2(left, cross_y), Vector2(right, cross_y + 24), steel, 1)
		draw_line(Vector2(right, cross_y), Vector2(left, cross_y + 24), shadow, 3)
		cross_y += 28
	if world.stage in [0, 2]:
		var pipe_x := left + 11
		draw_rect(Rect2(pipe_x, top, 5, bottom - top), shadow)
		draw_rect(Rect2(pipe_x + 1, top, 2, bottom - top), palette[4].darkened(0.45))

func _draw_platform(platform: Rect2, palette: Array, camera: float, view_width: float) -> void:
	var x := platform.position.x
	var y := platform.position.y
	var width := platform.size.x
	var height := minf(platform.size.y, 270 - y)
	var shadow: Color = palette[0]
	var base: Color = palette[1]
	var mid: Color = palette[2]
	var light: Color = palette[3]
	var trim: Color = palette[4]
	draw_rect(Rect2(x, y, width, height), shadow)
	# Three stepped shades make a readable, precisely aligned walkable lip.
	draw_rect(Rect2(x, y, width, 1), light.lightened(0.15))
	draw_rect(Rect2(x, y + 1, width, 2), mid)
	draw_rect(Rect2(x, y + 3, width, 3), base)
	draw_rect(Rect2(x, y + 6, width, 1), light.darkened(0.3))
	var first := maxi(0, int((camera - x) / 48))
	var last := mini(int(ceil(width / 48)), int(ceil((camera + view_width - x) / 48)) + 1)
	for index in range(first, last):
		var at := x + index * 48
		var span := minf(48, platform.end.x - at)
		if span < 8:
			continue
		# Cap joints, recessed bolts and a small indicator strip break up repetition.
		draw_rect(Rect2(at + 2, y + 1, 1, 5), shadow)
		draw_rect(Rect2(at + 4, y + 2, 2, 2), light)
		draw_rect(Rect2(at + span - 5, y + 2, 2, 2), light)
		draw_rect(Rect2(at + 9, y + 3, minf(18, span - 15), 1), trim.darkened(0.18))
		if height <= 14:
			draw_rect(Rect2(at + 2, y + 8, span - 4, 4), mid)
			for vent_x in range(int(at) + 6, int(at + span) - 5, 7):
				draw_rect(Rect2(vent_x, y + 8, 3, 4), shadow)
			continue
		var panel := Rect2(at + 3, y + 10, span - 5, minf(30, height - 12))
		draw_rect(panel, base)
		draw_line(panel.position, Vector2(panel.end.x - 1, panel.position.y), mid, 1)
		draw_line(panel.position, Vector2(panel.position.x, panel.end.y), mid, 1)
		draw_line(Vector2(panel.end.x, panel.position.y), panel.end, shadow, 2)
		var pattern := (index + world.stage) % 3
		if span >= 34 and panel.size.y >= 22:
			if pattern == 0:
				# Slatted ventilation with light catching each metal vane.
				draw_rect(Rect2(at + 10, y + 14, span - 17, 19), shadow)
				for vent_y in [16, 21, 26]:
					draw_rect(Rect2(at + 11, y + vent_y, span - 19, 2), mid)
					draw_rect(Rect2(at + 11, y + vent_y, span - 19, 1), light.darkened(0.35))
			elif pattern == 1:
				# Armored access hatch, chamfered inset and a tiny status light.
				draw_rect(Rect2(at + 10, y + 14, span - 18, 18), shadow)
				draw_rect(Rect2(at + 12, y + 16, span - 22, 14), mid)
				draw_rect(Rect2(at + 13, y + 17, span - 24, 11), base)
				draw_rect(Rect2(at + span - 17, y + 19, 4, 2), trim)
				draw_line(Vector2(at + 15, y + 26), Vector2(at + span - 22, y + 19), mid, 1)
			else:
				# Exposed conduit with clamp rings, highlight and a ribbed socket.
				draw_rect(Rect2(at + 7, y + 19, span - 10, 8), shadow)
				draw_rect(Rect2(at + 8, y + 20, span - 12, 5), trim.darkened(0.55))
				draw_rect(Rect2(at + 8, y + 20, span - 12, 1), trim.darkened(0.1))
				for clamp_x in [at + 14, at + span - 13]:
					draw_rect(Rect2(clamp_x, y + 17, 4, 12), mid)
					draw_rect(Rect2(clamp_x, y + 17, 1, 12), light)
			for bolt in [panel.position + Vector2(2, 2), panel.end - Vector2(4, 4)]:
				draw_rect(Rect2(bolt, Vector2(2, 2)), light.darkened(0.2))
		if height > 40:
			draw_rect(Rect2(at, y + 41, span, 2), mid)
			draw_rect(Rect2(at + 5, y + 43, span - 9, 1), shadow)
	# Exposed platform ends carry dark diagonal safety stripes and a steel end cap.
	for end_x in [x, x + width - 20]:
		if width < 40:
			break
		draw_rect(Rect2(end_x, y + 7, 20, 5), GOLD.darkened(0.18))
		for step in [0, 7, 14]:
			draw_line(Vector2(end_x + step, y + 11), Vector2(end_x + step + 4, y + 7), shadow, 3)
	for edge_x in [x, x + width - 3]:
		draw_rect(Rect2(edge_x, y + 12, 3, maxf(0, height - 12)), mid)
	if world.stage == 2:
		# Frozen pipes have short icicles tucked under the ledge, not on the landing edge.
		for ice_x in range(int(maxf(x, camera)) + 12, int(minf(x + width - 5, camera + view_width)), 32):
			draw_colored_polygon(PackedVector2Array([Vector2(ice_x, y + 7), Vector2(ice_x + 4, y + 7), Vector2(ice_x + 1, y + 14)]), Color("b2e1e5"))

func _draw_robot(at: Vector2, flying: bool, color: Color) -> void:
	draw_rect(Rect2(at - Vector2(13, 23), Vector2(26, 19)), Color("352744"))
	draw_rect(Rect2(at - Vector2(10, 20), Vector2(20, 11)), color)
	draw_rect(Rect2(at - Vector2(6, 17), Vector2(12, 4)), INK)
	draw_rect(Rect2(at - Vector2(3, 17), Vector2(6, 3)), GOLD)
	if flying:
		draw_line(at + Vector2(-19, -27), at + Vector2(19, -27), color, 3)
		draw_rect(Rect2(at - Vector2(3, 28), Vector2(6, 5)), Color("677d8d"))
	else:
		draw_rect(Rect2(at - Vector2(16, 7), Vector2(32, 7)), Color("687482"))
		for x in [-10, 0, 10]:
			draw_rect(Rect2(at + Vector2(x - 2, -5), Vector2(4, 4)), INK)

func _draw_nib(at: Vector2, factor := 1.0) -> void:
	var size := Vector2(36, 24) * factor
	draw_texture_rect(NIB_ART, Rect2(at - size / 2, size), false)

func _draw_hud(size: Vector2, portrait: bool) -> void:
	var notice: String = world.notice
	if not touch.regions.is_empty() and notice.begins_with("Dash through shots"):
		notice = "Hold FIRE, slide to JUMP or DASH, lift to shoot."
	if portrait:
		draw_rect(Rect2(0, 0, size.x, 200), INK)
		_text("ZED", Vector2(30, 42), 22, CYAN, PIXEL)
		for i in World.MAX_HP:
			draw_rect(Rect2(30 + i * 25, 62, 19, 30), CYAN if i < world.hp else Color("342d45"))
		_text("FLUX %03d" % int(world.flux), Vector2(370, 42), 19, GOLD, PIXEL)
		draw_rect(Rect2(370, 64, 240, 23), Color("342d45"))
		draw_rect(Rect2(373, 67, world.flux * 2.34, 17), GOLD)
		_text("RANK %02d  /  %02d SHARDS" % [world.rank, world.shards], Vector2(30, 140), 18, CREAM, PIXEL)
		var names := ["BUSTER", "SPLIT", "QUAKE", "FROST"]
		_text(names[world.weapons[world.weapon]], Vector2(630, 140), 18, CYAN, PIXEL)
		if state == "play":
			_button("pause", "II", Rect2(size.x - 164, 22, 132, 132))
		if world.boss.active:
			draw_rect(Rect2(30, 172, size.x - 60, 17), Color("342d45"))
			draw_rect(Rect2(30, 172, (size.x - 60) * maxf(0, float(world.boss.hp) / world.boss.max_hp), 17), PINK)
			_center(Campaign.STAGES[selected].boss + (" / EXPOSED" if world.boss.exposed else " / SHIELDED"), Vector2(size.x / 2, 229), 28, CREAM)
		elif world.notice_time > 0:
			_center(notice, Vector2(size.x / 2, 220), 27, CREAM)
		return
	draw_rect(Rect2(0, 0, size.x, 77 if not portrait else 137), Color(0.045, 0.035, 0.09, 0.94))
	_text("ZED", Vector2(24, 26), 12, CYAN, PIXEL)
	for i in World.MAX_HP:
		draw_rect(Rect2(24 + i * 14, 37, 10, 18), CYAN if i < world.hp else Color("342d45"))
	_text("FLUX", Vector2(214, 26), 10, GOLD, PIXEL)
	draw_rect(Rect2(214, 39, 127, 12), Color("342d45"))
	draw_rect(Rect2(216, 41, world.flux * 1.23, 8), GOLD)
	_text("%03d" % int(world.flux), Vector2(351, 52), 12, GOLD, PIXEL)
	var weapon_names := ["BUSTER", "SPLIT", "QUAKE", "FROST"]
	_text("RANK %02d" % world.rank, Vector2(420, 26), 10, CREAM, PIXEL)
	_text("%02d SHARDS" % world.shards, Vector2(420, 53), 10, GOLD, PIXEL)
	_text(weapon_names[world.weapons[world.weapon]], Vector2(588, 27), 11, CYAN, PIXEL)
	_text("Hold fire to charge", Vector2(588, 53), 17, MUTED)
	if state == "play":
		_button("pause", "II", Rect2(size.x - 100, 8, 80, 80))
	if world.boss.active:
		var width := minf(size.x - 80, 430)
		var x := (size.x - width) / 2
		var y := 156.0 if portrait else 92.0
		draw_rect(Rect2(x, y, width, 32), INK)
		draw_rect(Rect2(x + 4, y + 4, (width - 8) * maxf(0, float(world.boss.hp) / world.boss.max_hp), 7), PINK)
		_center(Campaign.STAGES[selected].boss + (" / EXPOSED" if world.boss.exposed else " / SHIELDED"), Vector2(size.x / 2, y + 26), 15, CREAM)
	elif world.notice_time > 0:
		var y := 115.0 if portrait else 102.0
		_center(notice, Vector2(size.x / 2, y), 20 if portrait else 18, CREAM)

func _control_positions(size: Vector2) -> Dictionary:
	var unit := 1.5 if size.y > size.x else 1.0
	var edge := 32 * unit
	var bottom := size.y - edge
	var right := size.x - edge
	# A continuous left rocker and a close right-thumb cluster. Every target is
	# inset from the safe canvas; the browser has already removed notch/home areas.
	return {
		"left": Rect2(edge, bottom - 112 * unit, 112 * unit, 112 * unit),
		"right": Rect2(edge + 112 * unit, bottom - 112 * unit, 112 * unit, 112 * unit),
		"fire": Rect2(right - 244 * unit, bottom - 148 * unit, 116 * unit, 116 * unit),
		"jump": Rect2(right - 112 * unit, bottom - 112 * unit, 112 * unit, 112 * unit),
		"dash": Rect2(right - 100 * unit, bottom - 230 * unit, 100 * unit, 100 * unit),
		"weapon": Rect2(right - 244 * unit, bottom - 256 * unit, 116 * unit, 90 * unit)
	}

func _touch_pill(box: Rect2, color: Color) -> void:
	var radius := box.size.y / 2
	var outline := PackedVector2Array()
	# One polygon avoids darker overlap seams in translucent rounded controls.
	for side in [1, -1]:
		var center := Vector2(box.end.x - radius if side == 1 else box.position.x + radius, box.position.y + radius)
		for step in 17:
			var angle := -PI / 2 + step * PI / 16 + (PI if side == -1 else 0.0)
			outline.append(center + Vector2.from_angle(angle) * radius)
	draw_colored_polygon(outline, color)

func _draw_controls(size: Vector2) -> void:
	touch.regions = _control_positions(size)
	var names := {"left": "<", "right": ">", "dash": "DASH", "fire": "FIRE", "jump": "JUMP", "weapon": "WEAPON"}
	var unit := 1.5 if size.y > size.x else 1.0
	var pad: Rect2 = touch.regions.left.merge(touch.regions.right)
	_touch_pill(pad, Color(CREAM, 0.5))
	_touch_pill(pad.grow(-2 * unit), Color("17162be6"))
	draw_line(pad.get_center() - Vector2(0, 30 * unit), pad.get_center() + Vector2(0, 30 * unit), Color(CREAM, 0.25), 2 * unit)
	var actions := _actions()
	for action in touch.regions:
		var box: Rect2 = touch.regions[action]
		var held: bool = actions[action]
		var color := GOLD if action == "fire" else (CYAN if action == "jump" else CREAM)
		var center := box.get_center()
		var radius := box.size.y / 2 - 2 * unit
		if action in ["left", "right"]:
			if held:
				draw_circle(center, radius - 6 * unit, Color(CYAN, 0.3))
		elif action == "weapon":
			_touch_pill(box, Color(color, 0.85 if held else 0.45))
			_touch_pill(box.grow(-2 * unit), Color("17162be6"))
		else:
			draw_circle(center + Vector2(0, 4 * unit), radius, Color(INK, 0.65))
			draw_circle(center, radius, Color("17162bd9"))
			if held:
				draw_circle(center, radius - 3 * unit, Color(color, 0.22))
			draw_arc(center, radius, 0, TAU, 48, Color(color, 0.95 if held else 0.65), (3 if held else 2) * unit)
		var label_size := int((44 if action in ["left", "right"] else (20 if action == "weapon" else 26)) * unit)
		_center(names[action], box.get_center() + Vector2(0, label_size * 0.3), label_size, color, DISPLAY)
		if action == "fire" and world.charge > 0:
			draw_arc(center, radius - 7 * unit, -PI / 2, -PI / 2 + TAU * minf(1, world.charge / World.CHARGE_TIME), 48, GOLD, 3 * unit)
		if action == "dash" and world.dash_cooldown > 0:
			draw_arc(center, radius - 7 * unit, -PI / 2, -PI / 2 + TAU * minf(1, world.dash_cooldown / 0.8), 40, MUTED, 3 * unit)

func _draw_overlay(size: Vector2) -> void:
	buttons.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.018, 0.065, 0.88))
	var cx := size.x / 2
	if size.y > size.x:
		var y := size.y / 2 - 390
		var title := "TAKE A BREATHER" if state == "pause" else ("CIRCUIT INTERRUPTED" if state == "dead" else "DISTRICT LIBERATED")
		_center(title, Vector2(cx, y), 77, GOLD if state == "clear" else CREAM, DISPLAY)
		var desc: String = "The city can wait a minute." if state == "pause" else ("Your shards are safe. Retry at the last checkpoint." if state == "dead" else Campaign.STAGES[selected].quote)
		_wrapped(desc, Vector2(60, y + 80), size.x - 120, 40)
		if state == "clear":
			_center("NEW: " + Campaign.STAGES[selected].reward, Vector2(cx, y + 220), 45, CYAN, DISPLAY)
			_button("continue", "See the ending" if selected == 3 else "Next district", Rect2(60, y + 300, size.x - 120, 115), true)
			_button("password", "Save password grid", Rect2(60, y + 445, size.x - 120, 110))
		else:
			_button("resume" if state == "pause" else "retry", "Resume" if state == "pause" else "Back in the fight", Rect2(60, y + 220, size.x - 120, 115), true)
			if state == "pause":
				_button("controls", "Keyboard controls", Rect2(60, y + 365, size.x - 120, 110))
			var offset := 140 if state == "pause" else 0
			_button("retry" if state == "pause" else "map", "Restart checkpoint" if state == "pause" else "District select", Rect2(60, y + 365 + offset, size.x - 120, 110))
			_button("map" if state == "pause" else "title", "District select" if state == "pause" else "Title screen", Rect2(60, y + 505 + offset, size.x - 120, 110))
		return
	var y := size.y / 2 - 175
	if state == "clear":
		_center("DISTRICT LIBERATED", Vector2(cx, y + 24), 54, GOLD, DISPLAY)
		_center(Campaign.STAGES[selected].name, Vector2(cx, y + 64), 13, CREAM, PIXEL)
		draw_texture_rect(PINK_ART, Rect2(cx - 53, y + 84, 106, 76), false)
		_center("NEW ABILITY: " + Campaign.STAGES[selected].reward, Vector2(cx, y + 191), 26, CYAN, DISPLAY)
		_center(Campaign.STAGES[selected].quote, Vector2(cx, y + 227), 22, CREAM)
		_button("continue", "See the ending" if selected == 3 else "Next district", Rect2(cx - 155, y + 255, 310, 54), true)
		_button("password", "Save password grid", Rect2(cx - 155, y + 325, 310, 48))
	elif state == "dead":
		_center("CIRCUIT INTERRUPTED", Vector2(cx, y + 70), 51, PINK, DISPLAY)
		_center("A setback. Not the end of your story.", Vector2(cx, y + 113), 24, CREAM)
		_center("Your shards are safe. Restart at the last checkpoint.", Vector2(cx, y + 151), 21, MUTED)
		_button("retry", "Back in the fight", Rect2(cx - 160, y + 205, 320, 58), true)
		_button("map", "District select", Rect2(cx - 160, y + 280, 320, 48))
	else:
		_center("TAKE A BREATHER", Vector2(cx, y + 55), 50, CREAM, DISPLAY)
		_center("The city can wait a minute.", Vector2(cx, y + 97), 24, MUTED)
		_button("resume", "Resume", Rect2(cx - 150, y + 125, 300, 52), true)
		_button("controls", "Keyboard controls", Rect2(cx - 150, y + 190, 300, 48))
		_button("retry", "Restart checkpoint", Rect2(cx - 150, y + 250, 300, 48))
		_button("map", "District select", Rect2(cx - 150, y + 310, 300, 48))
		_button("title", "Title screen", Rect2(cx - 150, y + 370, 300, 48))

func _draw_cutscene(size: Vector2) -> void:
	var portrait := size.y > size.x
	var line: Array = cut_lines[mini(cut_index, cut_lines.size() - 1)]
	var art_height := size.y * (0.56 if portrait else 0.62)
	_cover(BACKGROUNDS[selected], Rect2(0, 0, size.x, art_height), Color(0.7, 0.65, 0.85))
	draw_rect(Rect2(0, 0, size.x, 62), INK)
	_text(cut_label, Vector2(34, 38), 15 if portrait else 11, GOLD, PIXEL)
	_button("skip", "Skip scene", Rect2(size.x - 300, 75, 260, 95) if portrait else Rect2(size.x - 166, 12, 140, 42))
	var drift := 0.0 if save.reduced_motion else sin(clock * 1.7) * 5
	var hero_size := Vector2(art_height * 0.81, art_height * 0.58)
	if portrait:
		hero_size = Vector2(size.x * 0.82, size.x * 0.82 * 176 / 246)
	var speaker: String = line[2]
	if speaker == "nib":
		_draw_nib(Vector2(size.x / 2, art_height * 0.62 + drift), 14 if portrait else 10)
	else:
		var texture: Texture2D = MASCOT if speaker in ["pink", "enemy", "city"] else CYAN_ART
		var position := Vector2(size.x / 2, art_height * 0.55 + drift) - hero_size / 2 if portrait else Vector2(size.x * 0.56, art_height * 0.33 + drift) - hero_size * 0.25
		draw_texture_rect(texture, Rect2(position, hero_size), false, Color(0.65, 0.35, 0.8) if speaker == "enemy" else Color.WHITE)
	for i in range(64, int(art_height), 4):
		draw_line(Vector2(0, i), Vector2(size.x, i), Color(0, 0, 0, 0.09))
	draw_rect(Rect2(0, art_height, size.x, size.y - art_height), Color("17132a"))
	draw_line(Vector2(0, art_height), Vector2(size.x, art_height), GOLD, 3)
	var portrait_box := Rect2(35, art_height + 30, 210, 195) if portrait else Rect2(35, art_height + 30, 128, 118)
	draw_rect(portrait_box, Color("30203f"))
	draw_rect(portrait_box, Color("725570"), false, 2)
	if speaker == "nib":
		_draw_nib(portrait_box.get_center(), 5 if portrait else 3)
	else:
		draw_texture_rect(CYAN_ART if speaker == "cyan" else PINK_ART, Rect2(portrait_box.position + Vector2(6, 17), Vector2(198, 142) if portrait else Vector2(116, 83)), false)
	var text_x := 280.0 if portrait else 190.0
	_text(line[0], Vector2(text_x, art_height + 58), 24 if portrait else 13, CYAN if speaker in ["cyan", "nib"] else PINK, PIXEL)
	_wrapped(str(line[1]).left(int(cut_chars)), Vector2(text_x, art_height + (120 if portrait else 85)), size.x - text_x - 50, 44 if portrait else 26)
	_text("%02d / %02d" % [cut_index + 1, cut_lines.size()], Vector2(38, size.y - (75 if portrait else 28)), 22 if portrait else 11, MUTED, PIXEL)
	_button("next_line", "Continue  >", Rect2(size.x - 400, size.y - 150, 360, 110) if portrait else Rect2(size.x - 221, size.y - 67, 183, 46), true)

func _draw_password(size: Vector2) -> void:
	_header("Enter password" if password_edit else "Your password", "A little piece of paper. A whole adventure saved.", size)
	var portrait := size.y > size.x
	var origin := Vector2(size.x / 2 - 246, 295) if portrait else Vector2(120, 209)
	var cell := 130.0 if portrait else 60.0
	for col in 4:
		_center(str(col + 1), origin + Vector2(col * cell + (56 if portrait else 24), -20), 25 if portrait else 13, MUTED, PIXEL)
	for row in 4:
		_text(String.chr(65 + row), origin + Vector2(-50 if portrait else -34, row * cell + (64 if portrait else 30)), 25 if portrait else 13, MUTED, PIXEL)
		for col in 4:
			var index := row * 4 + col
			var box := Rect2(origin + Vector2(col, row) * cell, Vector2.ONE * (112 if portrait else 48))
			draw_rect(box, Color("29223b"))
			var on := matrix & (1 << index) != 0
			draw_circle(box.get_center(), 30 if portrait else 13, PINK if on else Color("44394f"))
			if on:
				draw_rect(Rect2(box.get_center() - Vector2(5, 7), Vector2(6, 4)), CREAM)
			if password_edit:
				buttons.append({"id": "dot_%d" % index, "box": box})
				if focus == buttons.size() - 1 or hover == "dot_%d" % index:
					draw_rect(box.grow(3), GOLD, false, 2)
	var x := 44.0 if portrait else 438.0
	var y := 920.0 if portrait else 207.0
	if password_edit:
		code_entry.position = Vector2(x, y - (70 if portrait else 32))
		code_entry.size = Vector2(500, 100) if portrait else Vector2(260, 44)
		code_entry.add_theme_font_size_override("font_size", 48 if portrait else 26)
	else:
		_text(Password.code(matrix), Vector2(x, y), 60 if portrait else 32, GOLD, DISPLAY)
	var desc := "Tap the cells to match your saved grid. Pink dots are on; dark dots are off. Restore adds your saved districts and weapons without removing newer progress." if password_edit else "Keep this grid or copy the code. It restores cleared districts and earned weapons on any device. Your current stage, health and shards are not included."
	_wrapped(desc, Vector2(x, y + (95 if portrait else 43)), size.x - x - 60, 36 if portrait else 23)
	var by := size.y - (310 if portrait else 82)
	_button("restore" if password_edit else "copy_password", "Restore adventure" if password_edit else "Copy password", Rect2(x, by, size.x - 88 if portrait else 248, 115 if portrait else 53), true)
	if password_edit:
		_button("paste_password", "Use typed code", Rect2(x, by + 145, size.x - 88, 110) if portrait else Rect2(x + 265, by, 168, 53))
	else:
		_button("map", "Districts", Rect2(x, by + 145, size.x - 88, 110) if portrait else Rect2(x + 265, by, 168, 53))

func _draw_settings(size: Vector2) -> void:
	_header("Options", "Tune your own arcade.", size)
	if size.y > size.x:
		var labels := ["Sound: " + ("off" if save.muted else "on"), "Music: " + ("on" if save.music else "off"), "Desktop touch buttons: " + ("on" if save.touch else "off"), "Reduced motion: " + ("on" if save.reduced_motion else "off")]
		var ids := ["mute", "music", "touch", "motion"]
		for i in 4:
			_button(ids[i], labels[i], Rect2(44, 270 + i * 150, size.x - 88, 120))
		_wrapped("Touch controls stay available on phones. Options save on this device.", Vector2(44, 960), size.x - 88, 38, MUTED)
		return
	var x := size.x / 2 - 210
	var y := 166.0
	_button("mute", "Sound: " + ("off" if save.muted else "on"), Rect2(x, y, 420, 55))
	_button("music", "Music: " + ("on" if save.music else "off"), Rect2(x, y + 75, 420, 55))
	_button("touch", "Desktop touch buttons: " + ("on" if save.touch else "off"), Rect2(x, y + 150, 420, 55))
	_button("motion", "Reduced motion: " + ("on" if save.reduced_motion else "off"), Rect2(x, y + 225, 420, 55))
	_center("Touch controls stay available on phones. Options save on this device.", Vector2(size.x / 2, y + 319), 20, MUTED)

func _draw_help(size: Vector2, from_pause := false) -> void:
	if from_pause:
		_header("Keyboard controls", "Game paused. Press Escape or Back to return.", size, "pause")
	else:
		_header("How to play", "Simple moves. A little timing. A lot of borrowed thunder.", size)
	var portrait := size.y > size.x
	var rows := [["MOVE", "A / D or arrows", "Move left or right."], ["JUMP", "W / Space / Up", "Hold for height. Jump against walls to climb."], ["FIRE", "Left Ctrl", "Tap for a bolt. Hold and release for Overcharge."], ["DASH", "K / Shift", "Catch enemy shots to gain 25 flux. Watch the cooldown."], ["WEAPON", "Q / C", "Switch earned weapons. Charged attacks cost 25 flux."], ["PAUSE", "P / Escape", "Take a break or restart your checkpoint."]]
	var y := 260.0 if portrait else 165.0
	for row in rows:
		_text(row[0], Vector2(44, y + 12), 20 if portrait else 11, CYAN, PIXEL)
		_text(row[1], Vector2(270 if portrait else 195, y + 12), 38 if portrait else 22, GOLD)
		if portrait:
			_wrapped(row[2], Vector2(270, y + 62), size.x - 314, 36)
		else:
			_text(row[2], Vector2(401, y + 12), 19, CREAM)
		y += 180 if portrait else 49
	_wrapped("Collect gold shards for flux and rank-ups. Cyan packs heal. Checkpoints refill health. Guardians lower their shields after firing: that's your opening.", Vector2(44, y + 20), size.x - 88, 34 if portrait else 22, MUTED)

func _draw_archive(size: Vector2) -> void:
	_header("The story so far", "Borrowed Thunder / an Atomic GorillaZ adventure", size)
	var portrait := size.y > size.x
	var width := size.x - 88 if portrait else minf(680, size.x - 88)
	var y := _wrapped("The Crown has turned the city's guardians into jailers. Zed heads across four broken districts to rescue his sister Nova, with a tiny drone named Nib riding shotgun. The system rewards strength. Their party is about to teach it a better rule.", Vector2(44, 275 if portrait else 176), width, 44 if portrait else 27)
	_button("prologue", "Replay prologue", Rect2(44, y + 35, size.x - 88, 115) if portrait else Rect2(44, y + 22, 270, 56), true)
	_button("finale", "Replay ending" if save.cleared.has(3) else "Ending: clear Gamma City", Rect2(44, y + 180, size.x - 88, 110) if portrait else Rect2(44, y + 96, 340, 52), false, not save.cleared.has(3))
	_wrapped("Original story and world. A small friend's kindness changes everything.", Vector2(44, y + (390 if portrait else 198)), size.x - 88, 34 if portrait else 20, MUTED)

func _draw_credits(size: Vector2) -> void:
	_cover(BACKGROUNDS[3], Rect2(Vector2.ZERO, size), Color(0.3, 0.25, 0.4))
	var cx := size.x / 2
	var y := size.y / 2 - 160
	_center("EVERYBODY GETS HOME.", Vector2(cx, y), 55, GOLD, DISPLAY)
	_center("ATOMIC GORILLAZ", Vector2(cx, y + 62), 18, CREAM, PIXEL)
	draw_texture_rect(CYAN_ART, Rect2(cx - 140, y + 95, 120, 86), false)
	draw_texture_rect(PINK_ART, Rect2(cx + 20, y + 95, 120, 86), false)
	_draw_nib(Vector2(cx, y + 130), 1.6)
	_center("Overgrownasian Studios", Vector2(cx, y + 225), 29, CREAM, DISPLAY)
	_center("Original Atomic Gorillas artwork. Built with Godot.", Vector2(cx, y + 259), 22, MUTED)
	_button("map", "Play the districts again", Rect2(44, y + 330, size.x - 88, 115) if size.y > size.x else Rect2(cx - 165, y + 293, 330, 56), true)
