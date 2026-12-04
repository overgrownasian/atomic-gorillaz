extends RefCounted

# Fingers keep their role; a movement thumb never becomes a weapon press.
# An action thumb can roll from Fire to Jump/Dash without losing its charge.
var fingers: Dictionary = {}
var origins: Dictionary = {}
var charging: Dictionary = {}
var regions: Dictionary = {}

func press(index: int, at: Vector2) -> void:
	release(index)
	fingers[index] = action_at(at)
	origins[index] = fingers[index]
	if fingers[index] == "fire":
		charging[index] = true

func drag(index: int, at: Vector2) -> void:
	if not fingers.has(index):
		return
	var action := action_at(at)
	if origins[index] in ["left", "right", ""]:
		fingers[index] = action if action in ["left", "right"] else ""
	elif origins[index] in ["fire", "jump", "dash"]:
		# Keep the current action through the small spaces between buttons.
		if action in ["fire", "jump", "dash"]:
			fingers[index] = action
			if action == "fire":
				charging[index] = true

func release(index: int) -> void:
	fingers.erase(index)
	origins.erase(index)
	charging.erase(index)

func action_at(at: Vector2) -> String:
	for action in regions:
		if regions[action].has_point(at):
			return action
	return ""

func held(action: String) -> bool:
	return fingers.values().has(action) or (action == "fire" and not charging.is_empty())

func clear() -> void:
	fingers.clear()
	origins.clear()
	charging.clear()
