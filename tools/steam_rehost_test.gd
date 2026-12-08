extends Node
## Test: host on Steam, leave Online (Steam shut down), host again, and the
## same with "Leave" (Steam kept up). Prints what happened. Run windowed
## (Steam is skipped headless):  godot --path . res://tools/steam_rehost_test.tscn


func _ready() -> void:
	Online.failed.connect(func(why: String) -> void: print("[test] failed: ", why))
	for round_n in 3:
		print("[test] round %d: host" % round_n)
		Online.host()
		var t := 0.0
		while Online.is_busy() and t < 15.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		print("[test] round %d: busy=%s online=%s transport=%s lobby=%d after %.1f s" % [round_n, Online.is_busy(), Online.is_online(), Online.transport, SteamService.lobby_id, t])
		if round_n == 0:
			Online.exit_online()   # (Back: leaves Online, Steam shut down)
			print("[test] exit_online")
		else:
			Online.leave()         # (Leave: back to the Online menu, Steam stays)
			print("[test] leave")
		await get_tree().create_timer(1.0).timeout
	Online.exit_online()
	get_tree().quit()
