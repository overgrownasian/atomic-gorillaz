extends RefCounted

# Each finger owns one action. Releasing a second finger cannot release the first.
var fingers: Dictionary = {}
var regions: Dictionary = {}

func press(index: int, at: Vector2) -> void:
	fingers[index] = action_at(at)

func drag(index: int, at: Vector2) -> void:
	if not fingers.has(index):
		return
	if fingers[index] in ["left", "right", ""]:
		fingers[index] = action_at(at)

func release(index: int) -> void:
	fingers.erase(index)

func action_at(at: Vector2) -> String:
	for action in regions:
		if regions[action].has_point(at):
			return action
	return ""

func held(action: String) -> bool:
	return fingers.values().has(action)

func clear() -> void:
	fingers.clear()
