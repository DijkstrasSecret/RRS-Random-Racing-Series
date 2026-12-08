extends SceneTree
## Steam store screenshots: an AI race with the chosen car, track, time of day
## and weather, filmed from the chase camera and from a low "TV" camera beside
## the car. The player's car is driven by an AI, so no input is needed.
## Saves user://screenshots/store/<name>_chase_<n>.png and <name>_tv_<n>.png.
## Run windowed at 1920 × 1080 with an override.cfg containing
## window/size/no_focus=true:
##   Godot.exe --path . --resolution 1920x1080 -s res://tests/screenshot_store.gd -- \
##       --name=spa_night --track=spa --car=atmaca --time=3 --weather=0 --hud=1 --at=8,12,16
## Options: --name (file prefix), --track (TrackList id), --car (CarRoster id),
## --time (0 morning, 1 noon, 2 sunset, 3 night), --weather (0 clear, 1 hazy,
## 2 fog), --hud (1 shows the race HUD on the chase shots, 0 hides it),
## --at (seconds after the scene loads, comma-separated; the countdown takes
## about 4 s), --view (tv: the low side camera, the default; front: straight
## ahead of the car, looking back at its nose, centred), --compare (1 also
## saves <name>_tv_ps2_<n>.png: the same frozen
## TV frame in the PS2 look, next to the PS1 one, for the look comparison).
## tools/make_store_art.py builds the store capsules from these.

const OUT := "user://screenshots/store"

var _name := "store"
var _at: Array[float] = [8.0, 12.0, 16.0]
var _hud := true
var _compare := false
var _front := false
var _start_ms := -1


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	GameSettings.use_defaults()
	GameSettings.p1_livery = true
	GameSettings.ai_count = 7
	GameSettings.ai_tiers = 15
	GameSettings.laps = 3
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		if arg.begins_with("--name="):
			_name = value
		elif arg.begins_with("--track="):
			GameSettings.track = value
		elif arg.begins_with("--car="):
			GameSettings.p1_car = value
		elif arg.begins_with("--time="):
			GameSettings.time_of_day = int(value)
		elif arg.begins_with("--weather="):
			GameSettings.weather = int(value)
		elif arg.begins_with("--hud="):
			_hud = value == "1"
		elif arg.begins_with("--view="):
			_front = value == "front"
		elif arg.begins_with("--compare="):
			_compare = value == "1"
		elif arg.begins_with("--at="):
			_at.clear()
			for part in value.split(","):
				_at.append(float(part))
	_run.call_deferred()


func _run() -> void:
	var scene := (load("res://scenes/modes/circuit_race.tscn") as PackedScene).instantiate()
	var hero: Vehicle = null
	for node in scene.get_children():
		if node is Vehicle and node.get_node_or_null("PlayerInput"):
			hero = node
			var player := node.get_node("PlayerInput")
			node.remove_child(player)
			player.free()
			var ai := AIDriver.new()
			ai.name = "AIDriver"
			ai.skill = 0.9
			node.add_child(ai)
	root.add_child(scene)
	current_scene = scene
	var layers: Array[CanvasLayer] = []
	for layer in scene.find_children("*", "CanvasLayer", true, false):
		# The PS1 screen effect always stays on; hidden layers (the pause menu) stay hidden.
		if not (layer is RetroLook) and (layer as CanvasLayer).visible:
			layers.append(layer as CanvasLayer)
	var cam := Camera3D.new()
	cam.fov = 50.0
	scene.add_child(cam)
	var chase := root.get_viewport().get_camera_3d()
	for shot in _at.size():
		await _until(_at[shot])
		_show(layers, _hud)
		await _save("%s_chase_%d" % [_name, shot])
		if _compare:
			_freeze(true)  # place the camera on the frozen car, so both looks match it
		_place_tv_camera(cam, hero, shot)
		cam.make_current()
		_show(layers, false)
		await _save("%s_tv_%d" % [_name, shot])
		if _compare:
			await _save_ps2("%s_tv_ps2_%d" % [_name, shot])
			_freeze(false)
		chase.make_current()
	quit()


## Even shots: low, ahead and to one side, looking back at the car. Odd
## shots: behind and to one side, looking past the car at the pack ahead.
## Tries the other side, then a higher spot, if a wall or another car is in the way.
func _place_tv_camera(cam: Camera3D, hero: Vehicle, shot: int) -> void:
	var xf := hero.global_transform
	var fwd := -xf.basis.z
	var car := xf.origin + Vector3.UP * 0.7
	var space := hero.get_world_3d().direct_space_state
	if _front:
		# Straight ahead on the car's centre line, a little above the bonnet;
		# closer in if another car is in the way.
		for dist: float in [7.0, 6.0, 5.0]:
			var front := xf.origin + fwd * dist + Vector3.UP * 1.0
			var probe := PhysicsRayQueryParameters3D.create(car, front, 3, [hero.get_rid()])
			if space.intersect_ray(probe).is_empty() or dist == 5.0:
				cam.global_position = front
				cam.look_at(xf.origin + Vector3.UP * 0.6, Vector3.UP)
				return
	var ahead := shot % 2 == 0
	for attempt in 3:
		var side := (1.0 if shot % 4 < 2 else -1.0) * (-1.0 if attempt == 1 else 1.0)
		var lift := 1.6 if attempt == 2 else 0.0
		var pos: Vector3
		var target: Vector3
		if ahead:
			pos = xf.origin + fwd * 7.5 + xf.basis.x * side * 3.2 + Vector3.UP * (0.9 + lift)
			target = car - fwd * 2.0
		else:
			pos = xf.origin - fwd * 6.0 + xf.basis.x * side * 2.6 + Vector3.UP * (1.3 + lift)
			target = car + fwd * 12.0
		var ray := PhysicsRayQueryParameters3D.create(car, pos, 3, [hero.get_rid()])  # world and other cars
		if space.intersect_ray(ray).is_empty():
			cam.global_position = pos
			cam.look_at(target, Vector3.UP)
			return
	cam.global_position = xf.origin - fwd * 6.0 + Vector3.UP * 3.0
	cam.look_at(car + fwd * 8.0, Vector3.UP)


## Stops (true) or restarts (false) the race: the tree and the physics.
func _freeze(on: bool) -> void:
	paused = on
	PhysicsServer3D.set_active(not on)  # Jolt keeps stepping through a tree pause


## Saves the current (frozen) frame in the PS2 look, then goes back to PS1.
func _save_ps2(shot_name: String) -> void:
	for node in get_nodes_in_group("retro_look"):
		node.set_level(RetroLook.Level.PS2)
	for i in 3:
		await process_frame
	await _save(shot_name)
	for node in get_nodes_in_group("retro_look"):
		node.set_level(RetroLook.Level.PS1)


func _show(layers: Array[CanvasLayer], on: bool) -> void:
	for layer in layers:
		layer.visible = on


func _until(seconds: float) -> void:
	if _start_ms < 0:
		_start_ms = Time.get_ticks_msec()
	while (Time.get_ticks_msec() - _start_ms) / 1000.0 < seconds:
		await process_frame


func _save(shot_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OUT, shot_name])
	print("saved ", shot_name)
