extends SceneTree
## Films one shot of the Steam trailer: an AI race (or the split-screen race)
## with a scripted camera, no HUD unless the shot asks for it, no music (the
## trailer's music is added in the edit). Use with Godot's movie maker:
##   Godot.exe --path . --resolution 1920x1080 --write-movie launch.avi --fixed-fps 60 \
##       -s res://tests/record_trailer.gd -- --shot=launch
## (windowed, override.cfg with window/size/no_focus=true). Prints
## "TRAILER_CUT <first frame> <last frame>": the frames of the movie that hold
## the shot. tools/make_trailer.py runs every shot in SHOTS and edits them.

## Each shot: scene ("race" or "split"), track, car, time (0 morning … 3
## night), weather (0 clear, 1 hazy, 2 fog), cam, at (seconds after loading
## when the shot starts; the countdown ends about 4 s in), len (seconds).
## Cameras: grid (trackside ahead of the leader at the start, panning),
## chase (the game's chase camera), front (moving with the car, straight
## ahead of it), trackside (fixed beside the track ahead of the car, panning as it passes),
## orbit (circling the car), looks (front, switching PS1 / PS2 every 1.5 s),
## split (the split-screen race with its HUD).
const SHOTS := {
	"launch": {"scene": "race", "track": "spa", "car": "atmaca", "time": 2, "weather": 0,
			"cam": "grid", "at": 4.4, "len": 5.0},
	"chase": {"scene": "race", "track": "monza", "car": "ashford", "time": 1, "weather": 0,
			"cam": "chase", "at": 12.0, "len": 5.0},
	"gravel": {"scene": "race", "track": "holjes", "car": "dingo", "time": 1, "weather": 0,
			"cam": "trackside", "at": 16.0, "len": 5.0},
	"night": {"scene": "race", "track": "spa", "car": "atmaca", "time": 3, "weather": 0,
			"cam": "front", "at": 14.0, "len": 5.0},
	"fog": {"scene": "race", "track": "montalegre", "car": "mammoth", "time": 2, "weather": 2,
			"cam": "chase", "at": 18.0, "len": 4.5},
	"looks": {"scene": "race", "track": "silverstone", "car": "bavaro", "time": 0, "weather": 0,
			"cam": "looks", "at": 14.0, "len": 6.0},
	"split": {"scene": "split", "track": "lydden", "car": "e30", "time": 1, "weather": 0,
			"cam": "split", "at": 10.0, "len": 5.0},
	"finale": {"scene": "race", "track": "silverstone", "car": "hanlong", "time": 2, "weather": 0,
			"cam": "orbit", "at": 15.0, "len": 6.0},
}

const FPS := 60.0
## Seconds between PS1 / PS2 switches in the "looks" shot (PS1 first).
## tools/make_trailer.py flips its PS1 / PS2 label on the same beat.
const LOOK_SWITCH := 1.5

var _shot: Dictionary = {}
var _hero: Vehicle
var _race: RaceDirector
var _circuit: Circuit
var _cam: Camera3D
var _frame := 0
var _fixed_pos := Vector3.ZERO


func _init() -> void:
	var shot_name := "launch"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot_name = arg.get_slice("=", 1)
	_shot = SHOTS[shot_name]
	GameSettings.use_defaults()
	GameSettings.music_volume = 0
	GameSettings.p1_livery = true
	GameSettings.track = _shot.track
	GameSettings.p1_car = _shot.car
	GameSettings.p2_car = "kaze"
	GameSettings.time_of_day = _shot.time
	GameSettings.weather = _shot.weather
	GameSettings.ai_count = 7
	GameSettings.ai_tiers = 15
	GameSettings.laps = 3
	_run.call_deferred()


func _run() -> void:
	GameSettings.apply_volume()
	var path := "res://scenes/modes/versus_race.tscn" if _shot.scene == "split" \
			else "res://scenes/modes/circuit_race.tscn"
	var scene := (load(path) as PackedScene).instantiate()
	for node in scene.get_children():
		if node is Vehicle and node.get_node_or_null("PlayerInput"):
			if _hero == null:
				_hero = node
			var player := node.get_node("PlayerInput")
			node.remove_child(player)
			player.free()
			var ai := AIDriver.new()
			ai.name = "AIDriver"
			ai.skill = 0.9
			node.add_child(ai)
	root.add_child(scene)
	current_scene = scene
	_race = scene.find_children("*", "RaceDirector", true, false)[0] as RaceDirector
	_circuit = scene.find_children("*", "Circuit", true, false)[0] as Circuit
	if _shot.cam != "split":
		for layer in scene.find_children("*", "CanvasLayer", true, false):
			if not (layer is RetroLook):  # keep the PS1 screen effect, hide the HUD
				(layer as CanvasLayer).visible = false
	_cam = Camera3D.new()
	_cam.fov = 50.0
	scene.add_child(_cam)
	var first := int(_shot.at * FPS)
	var last := first + int(_shot.len * FPS)
	while _frame <= last:
		await process_frame
		_frame += 1
		if _frame == first:
			_start()
		if _frame >= first:
			_update(float(_frame - first) / FPS)
	print("TRAILER_CUT %d %d" % [first, last])
	quit()


## Sets up the camera when the shot begins.
func _start() -> void:
	match _shot.cam:
		"chase", "split":
			return
		"grid":
			var leader := _race.vehicle_at(_race.standings()[0])
			_fixed_pos = _trackside_point(leader.global_position, 30.0, 9.0)
		"trackside":
			_fixed_pos = _trackside_point(_hero.global_position, 45.0, 8.0)
	_cam.make_current()


## Moves the camera for the time t (s) since the shot began.
func _update(t: float) -> void:
	var xf := _hero.global_transform
	var fwd := -xf.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var car := xf.origin + Vector3.UP * 0.6
	match _shot.cam:
		"grid":
			var leader := _race.vehicle_at(_race.standings()[0])
			_cam.global_position = _fixed_pos
			_cam.look_at(leader.global_position + Vector3.UP * 0.6, Vector3.UP)
		"trackside":
			_cam.global_position = _fixed_pos
			_cam.look_at(car, Vector3.UP)
		"front", "looks":
			_cam.global_position = xf.origin + fwd * 6.5 + Vector3.UP * 1.1
			_cam.look_at(car, Vector3.UP)
			if _shot.cam == "looks":
				var ps2 := int(t / LOOK_SWITCH) % 2 == 1
				for node in get_nodes_in_group("retro_look"):
					node.set_level(RetroLook.Level.PS2 if ps2 else RetroLook.Level.PS1)
		"orbit":
			var angle := deg_to_rad(20.0 + t * 22.0)  # from in front, swinging round to the side
			var dir := fwd.rotated(Vector3.UP, angle)
			_cam.global_position = xf.origin + dir * 7.0 + Vector3.UP * 1.4
			_cam.look_at(car, Vector3.UP)


## A point beside the track `ahead` m further along from `pos`, `side` m out
## on the outside of the bend, 1.5 m above the ground.
func _trackside_point(pos: Vector3, ahead: float, side: float) -> Vector3:
	var off := _circuit.progress_at(pos) + ahead
	var out := 1.0 if _circuit.curvature_at(off) < 0.0 else -1.0
	var p := _circuit.point_at(off) + _circuit.right_at(off) * out * side
	p.y = _circuit.surface_height(p.x, p.z) + 1.5
	return p
