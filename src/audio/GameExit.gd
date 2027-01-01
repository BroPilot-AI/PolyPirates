extends RefCounted

## Scripts run with -s start before autoload identifiers are available.
## Even a broken autoload must let the launcher collect a failing result.
static func request(tree: SceneTree, exit_code: int = 0) -> void:
	var music := tree.root.get_node_or_null("MusicPlayer")
	if music != null and music.has_method(&"request_quit"):
		music.request_quit(exit_code)
		return
	push_error("MusicPlayer is unavailable. Cannot drain audio on exit.")
	tree.quit(exit_code if exit_code != 0 else 1)
