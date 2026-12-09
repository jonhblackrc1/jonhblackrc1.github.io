extends Node
## Lógica del tour visual (vive en /root, fuera de la escena actual).
## Uso: godot --path . --rendering-driver opengl3 res://tests/visual_tour.tscn -- --out=/ruta

var out_dir := "user://screens"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.pending_notice = ""
	await _shot("splash", 1.2)
	await _shot("menu", 1.0)
	Game.mode = Game.Mode.LOCAL
	await _shot("select", 1.0)
	await _shot("settings", 0.8)
	Game.autoplay = true
	Game.cpu_skill = 0.7
	Game.start_local_match("criss")
	await _wait(1.0)
	_save("arena_countdown")
	await _wait(4.5)
	_save("arena_fight_1")
	await _wait(3.0)
	_save("arena_fight_2")
	await _wait(5.0)
	_save("arena_fight_3")
	# Espera al final del combate y a la pantalla de resultado.
	var t := 0.0
	while t < 90.0 and not get_tree().current_scene.scene_file_path.ends_with("result.tscn"):
		await _wait(0.5)
		t += 0.5
	await _wait(1.5)
	_save("result")
	print("TOUR_OK")
	get_tree().quit()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(key: String, delay: float) -> void:
	Game.goto(key)
	await _wait(delay)
	_save(key)


func _save(shot_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join(shot_name + ".png")
	img.save_png(path)
	print("captura: ", path)
