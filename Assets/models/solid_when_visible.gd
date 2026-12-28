extends StaticBody3D

## Quest props stay in the world while hidden; a hidden one must not block the player.


func _ready() -> void:
	_follow(self)


## The same for every body of a stock model, which carries no script. Call it once
## the model is in the world.
static func apply(root: Node) -> void:
	for body: StaticBody3D in root.find_children("*", "StaticBody3D", true, false):
		if body.get_script() == null:
			_follow(body)


static func _follow(body: StaticBody3D) -> void:
	var sync := func() -> void:
		body.set_deferred("process_mode", PROCESS_MODE_INHERIT if body.is_visible_in_tree() else PROCESS_MODE_DISABLED)
	body.visibility_changed.connect(sync)
	sync.call()
