## The order of the boot screens and the cursor through them.
## Plain logic with no nodes, so it can be unit tested.
class_name BootFlow
extends RefCounted

enum Step { DISCLAIMER, STUDIO_LOGO, TITLE, DONE }

const ORDER: Array[Step] = [Step.DISCLAIMER, Step.STUDIO_LOGO, Step.TITLE]

var _steps: Array[Step] = []
var _index: int = 0


## [param skip] lists screens left out of the flow (e.g. a hidden disclaimer).
func _init(skip: Array[Step] = []) -> void:
	for s in ORDER:
		if s not in skip:
			_steps.append(s)


## Starts the flow at [param step] instead of the first screen (dev shortcut).
func start_at(step: Step) -> void:
	var i := _steps.find(step)
	_index = i if i >= 0 else _steps.size()


## The screen to show now, or [constant DONE] after the last one.
func current() -> Step:
	return _steps[_index] if _index < _steps.size() else Step.DONE


## Moves to the next screen and returns it.
func advance() -> Step:
	if _index < _steps.size():
		_index += 1
	return current()


## Parses a step name such as "title" (case-insensitive). Unknown names give
## the first screen.
static func step_from_name(step_name: String) -> Step:
	match step_name.to_lower():
		"studio", "studio_logo":
			return Step.STUDIO_LOGO
		"title":
			return Step.TITLE
		_:
			return Step.DISCLAIMER
