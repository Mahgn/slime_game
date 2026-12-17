extends RefCounted

## Fixed-step tests can exit before the mixer releases the last Ogg stream.
## The game normally drains it during the menu's real-time quit delay.
static func dispose(game) -> void:
	var tree: SceneTree = game.get_tree()
	game._stop_effects()
	game.queue_free()
	await tree.process_frame
	OS.delay_msec(210)
	for i in 8:
		await tree.process_frame
