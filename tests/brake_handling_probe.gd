extends SceneTree
## Braking handling probe: scripted braking manoeuvres on a big flat test pad
## for every car, like a gamepad player would drive them (trigger fully in).
## - STRAIGHT: 200 km/h, full brake, wheel straight: metres to 60 km/h,
##   heading drift (deg) and peak body slip (deg).
## - TRAIL: 170 km/h, full brake with 35% stick for 2 s: turn achieved (deg
##   of heading), peak body slip.
## - TURN-IN: 150 km/h, full brake 0.6 s, then half brake with 60% stick for
##   1.4 s: turn achieved, peak body slip.
## - MID: steady 130 km/h corner on 30% stick, then full brake for 1.5 s:
##   extra body slip over the steady corner.
## Spin = body slip over 25 degrees. Prints one line per car.
##   Godot_console.exe --headless --fixed-fps 120 --path . -s res://tests/brake_handling_probe.gd -- [--cars=a,b] [--profile=0]

const PAD_Y := 400.0
var _profile := 0
var _scale := 1.0
var _yaw_peak := 0.0


func _init() -> void:
	GameSettings.use_defaults()
	_run.call_deferred()


func _run() -> void:
	var cars := CarRoster.ids()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--cars="):
			cars = arg.get_slice("=", 1).split(",")
		elif arg.begins_with("--profile="):
			_profile = int(arg.get_slice("=", 1))
		elif arg.begins_with("--scale="):
			_scale = float(arg.get_slice("=", 1))
	GameSettings.handling_profile = _profile
	GameSettings.damage = 0
	GameSettings.tyre_wear = 0
	print("brake_handling_probe  profile %s  speeds x%.2f" % [HandlingAssists.PROFILE_NAMES[_profile], _scale])
	print("%-11s %-2s %-3s | STRAIGHT m  drift slip | TRAIL turn slip | TURN-IN turn slip | MID +slip | FULL turn slip | LANE yaw after slip | spins" % ["car", "cl", "drv"])
	for id in cars:
		await _probe(String(id))
	quit()


func _probe(id: String) -> void:
	GameSettings.p1_car = id
	var scene := (load("res://scenes/modes/circuit_practice.tscn") as PackedScene).instantiate()
	var car := scene.get_node("Vehicle") as Vehicle
	var player := car.get_node("PlayerInput")
	car.remove_child(player)
	player.free()
	var inp := VehicleInput.new()
	car.add_child(inp)
	root.add_child(scene)
	current_scene = scene
	_add_pad(scene)
	await _ticks(30)
	car.input = inp
	car.set_handling_profile(_profile)
	var spins := 0
	# STRAIGHT
	await _settle(car, inp, 200.0 / 3.6 * _scale)
	var h0 := _heading(car)
	var p0 := car.global_position
	var dist := -1.0
	var peak := 0.0
	var drift := 0.0
	inp.throttle = 0.0
	inp.brake = 1.0
	inp.steer = 0.0
	for i in 600:
		await physics_frame
		peak = maxf(peak, _slip(car))
		drift = maxf(drift, absf(_turned(car, h0)))
		if car.forward_speed < 60.0 / 3.6:
			dist = car.global_position.distance_to(p0)
			break
	spins += int(peak > 25.0)
	var s_dist := dist
	var s_drift := drift
	var s_slip := peak
	# TRAIL
	await _settle(car, inp, 170.0 / 3.6 * _scale)
	var tr := await _hold(car, inp, [[0.35, 1.0, 2.0]])
	spins += int(tr.z)
	# TURN-IN
	await _settle(car, inp, 150.0 / 3.6 * _scale)
	var ti := await _hold(car, inp, [[0.0, 1.0, 0.6], [0.6, 0.5, 1.4]])
	spins += int(ti.z)
	# MID
	await _settle(car, inp, 130.0 / 3.6 * _scale)
	var steady := await _hold(car, inp, [[0.3, 0.0, 1.5]], true)
	var mid := await _hold(car, inp, [[0.3, 1.0, 1.5]])
	spins += int(mid.z)
	# FULL: full brake and full stick (the panic turn-in)
	await _settle(car, inp, 170.0 / 3.6 * _scale)
	var full := await _hold(car, inp, [[1.0, 1.0, 1.5]])
	spins += int(full.z)
	# LANE: a small, quick lane change at 250 km/h (12% stick each way)
	await _settle(car, inp, 250.0 / 3.6)
	_yaw_peak = 0.0
	await _hold(car, inp, [[0.12, 0.0, 0.5], [-0.12, 0.0, 0.5]], true)
	var lane_yaw := _yaw_peak
	_yaw_peak = 0.0
	var lane := await _hold(car, inp, [[0.0, 0.0, 1.5]], true)
	var settle_yaw := _yaw_peak
	spins += int(lane.z)
	var entry := CarRoster.entry(id)
	print("%-11s %-2s %-3s | %6.1f  %5.1f %5.1f | %5.1f %5.1f  | %6.1f  %5.1f  | %+6.1f   | %5.1f %5.1f | %5.2f %5.2f %4.1f | %d" % [id,
			CarRoster.TIER_NAMES[int(entry.tier)], ["FWD", "RWD", "AWD"][car.config.drive_type],
			s_dist, s_drift, s_slip, tr.x, tr.y, ti.x, ti.y, mid.y - steady.w, full.x, full.y, lane_yaw, settle_yaw, lane.y, spins])
	scene.queue_free()
	current_scene = null
	await _ticks(3)


## A big flat tarmac pad high above the circuit.
func _add_pad(scene: Node) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta(&"surface_grip", 1.0)
	body.set_meta(&"surface_drag", 0.0)
	body.set_meta(&"road", true)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000, 1, 4000)
	cs.shape = box
	body.add_child(cs)
	scene.add_child(body)
	body.global_position = Vector3(0, PAD_Y - 0.5, 0)


## Puts the car on the pad heading +X at `speed` and lets it run straight.
func _settle(car: Vehicle, inp: VehicleInput, speed: float) -> void:
	car.teleport(Transform3D(Basis.looking_at(Vector3.RIGHT, Vector3.UP), Vector3(-1500, PAD_Y + 0.6, 0)))
	inp.steer = 0.0
	inp.throttle = 0.0
	inp.brake = 0.0
	await _ticks(20)
	car.linear_velocity = Vector3.RIGHT * speed
	for w in car.wheels:
		w.omega = speed / w.radius
	for i in 120:
		inp.throttle = clampf((speed - car.forward_speed) * 0.5 + 0.35, 0.0, 1.0)
		await physics_frame


## Runs steps of [steer, brake, seconds] (throttle off). Returns (turn achieved
## in degrees of heading, peak |body slip| deg, spun 0/1, final slip deg).
## `hold_speed` keeps the speed with the throttle instead (steady corner).
func _hold(car: Vehicle, inp: VehicleInput, steps: Array, hold_speed: bool = false) -> Vector4:
	var h0 := _heading(car)
	var v0 := car.forward_speed
	var peak := 0.0
	var last := 0.0
	for s in steps:
		inp.steer = s[0]
		inp.brake = s[1]
		for i in int(float(s[2]) * 120.0):
			inp.throttle = clampf((v0 - car.forward_speed) * 0.5 + 0.3, 0.0, 1.0) if hold_speed else 0.0
			await physics_frame
			last = _slip(car)
			_yaw_peak = maxf(_yaw_peak, absf(car.angular_velocity.y))
			peak = maxf(peak, last)
			if OS.get_environment("PROBE_TRACE") != "" and i % 12 == 0:
				print("      v %5.1f slip %5.1f yaw %+.2f abs %s stab %s" % [car.forward_speed * 3.6, last, car.angular_velocity.y, car.abs_active, car.stability_active])
	inp.brake = 0.0
	return Vector4(absf(_turned(car, h0)), peak, 1.0 if peak > 25.0 else 0.0, last)


func _heading(car: Vehicle) -> float:
	var f := -car.global_basis.z
	return atan2(f.z, f.x)


func _turned(car: Vehicle, h0: float) -> float:
	return rad_to_deg(wrapf(_heading(car) - h0, -PI, PI))


func _slip(car: Vehicle) -> float:
	var v := car.linear_velocity
	if v.length() < 3.0:
		return 0.0
	return rad_to_deg(absf(atan2(v.dot(car.global_basis.x), maxf(v.dot(-car.global_basis.z), 0.5))))


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
