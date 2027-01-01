extends Node3D
## Wreckage and Whispers. New Game only, before the world owns the camera.
signal finished

const DURATION := 20.0
const SEA := preload("res://src/cinematic/Sea.gdshader")
const SKY := preload("res://src/cinematic/Sky.gdshader")
const COMPASS := preload("res://Assets/models/props/CastawayCompass.glb")
const VESSEL := preload("res://Assets/PolygonPirates/Prefabs/Vehicles/SM_Veh_Boat_Medium_01_Hull_Pirate.tscn")
const ROCK := preload("res://Assets/models/jungle/rocks_water/rock_large.glb")
const PALM := preload("res://Assets/models/jungle/vegetation/palmtree_bent.glb")
const WRECK := preload("res://Assets/models/props/broken_shipwreck_ribs.glb")
const WIND := preload("res://Assets/sfx/loop_wind.ogg")
const WAVES := preload("res://Assets/sfx/loop_sea.ogg")
const RAIN := preload("res://Assets/sfx/loop_rain.ogg")
const CUES := [
	[1.3, preload("res://Assets/sfx/creak_2.wav"), -9, 0.73],
	[4.4, preload("res://Assets/sfx/coin_1.wav"), -14, 0.71],
	[6.0, preload("res://Assets/sfx/creak_1.wav"), -9, 0.57],
	[7.72, preload("res://Assets/sfx/boom_3.wav"), -6, 0.65],
	[8.23, preload("res://Assets/sfx/wood_2.wav"), -4, 0.56],
	[9.31, preload("res://Assets/sfx/splash_4.wav"), -4, 0.58],
	[10.16, preload("res://Assets/sfx/splash_2.wav"), -12, 0.7],
	[15.1, preload("res://Assets/sfx/splash_1.wav"), -16, 0.76]
]

var camera := Camera3D.new()
var sky_mat := ShaderMaterial.new()
var sand_mat := ShaderMaterial.new()
var sea_mat := ShaderMaterial.new()
var env := Environment.new()
var key := DirectionalLight3D.new()
var sea := MeshInstance3D.new()
var storm := Node3D.new()
var ship := Node3D.new()
var deck := Node3D.new()
var beach := Node3D.new()
var depths := Node3D.new()
var compass := Node3D.new()
var crystal := ShaderMaterial.new()
var mast: Node3D
var needle: AnimationPlayer
var lightning := Node3D.new()
var flecks: Array[MeshInstance3D] = []
var spray: Array[MeshInstance3D] = []
var birds: Array[Node3D] = []
var rain_lines := MultiMeshInstance3D.new()
var overlay := CanvasLayer.new()
var black := ColorRect.new()
var hint := Label.new()
var location := Label.new()
var loops: Array[AudioStreamPlayer] = []
var elapsed := 0.0
var next_cue := 0
var leaving := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 423
	name = "Wreckage"
	camera.near = 0.012
	camera.far = 280.0
	for node in [camera, key, sea, storm, deck, beach, depths, compass, overlay]:
		add_child(node)
	camera.make_current()
	sky_mat.shader = SKY
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_energy = 0.88
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	camera.environment = env
	key.rotation_degrees = Vector3(-46, -36, 0)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 46.0
	var water := PlaneMesh.new()
	water.size = Vector2(182, 182)
	water.subdivide_width = 205
	water.subdivide_depth = 205
	sea.mesh = water
	sea_mat.shader = SEA
	sea.material_override = sea_mat
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var model := COMPASS.instantiate()
	compass.add_child(model)
	var cover := preload("res://Assets/models/props/CompassCrystal.glb").instantiate()
	compass.add_child(cover)
	var glass := cover.find_child("Crystal", true, false) as MeshInstance3D
	crystal.shader = preload("res://src/cinematic/CompassCrystal.gdshader")
	glass.material_override = crystal
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	needle = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	needle.play("Needle")
	needle.pause()
	_at_sea()
	_on_deck()
	_below()
	_on_land()
	_titles()
	for sound in [WIND, WAVES, RAIN]:
		loops.append(_sound(sound, -60.0, 1.0))
	compose(0.0)


func _sound(stream: AudioStream, db: float, pitch: float) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	add_child(voice)
	voice.stream = stream
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.bus = &"SFX"
	voice.play()
	return voice


func _paint(hex: String, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = 0.83
	if glow > 0:
		mat.emission_enabled = true
		mat.emission = Color(hex)
		mat.emission_energy_multiplier = glow
	return mat


func _part(parent: Node, mesh: Mesh, at: Vector3, mat: Material = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	parent.add_child(node)
	node.position = at
	if mat:
		node.material_override = mat
	return node


func _bar(parent: Node, a: Vector3, b: Vector3, width: float, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, a.distance_to(b), width)
	var line := _part(parent, mesh, (a+b)*0.5, mat)
	line.quaternion = Quaternion(Vector3.UP, (b-a).normalized())
	return line


func _model(parent: Node, asset: PackedScene, at: Vector3, size: float) -> Node3D:
	var model := asset.instantiate() as Node3D
	parent.add_child(model)
	model.position = at
	model.scale *= size
	return model


func _at_sea() -> void:
	storm.add_child(ship)
	var hull := _model(ship, VESSEL, Vector3.ZERO, 1.0)
	for body in hull.find_children("*", "StaticBody3D", true, false):
		body.free()
	mast = hull.find_child("*Mast*", true, false)
	var lamp := _paint("ffae40", 3.0)
	for side in [-1, 1]:
		for i in 6:
			var port := BoxMesh.new()
			port.size = Vector3(0.1,0.24,0.34)
			_part(ship,port,Vector3(2.15*side,3.1,i*1.2-3.4),lamp)
	storm.add_child(lightning)
	var arc := _paint("b7ebff", 4.0)
	var bolt := PackedVector3Array([Vector3(7,34,-10),Vector3(2,27,-8),Vector3(4,26,-7),Vector3(-1,21,-4),Vector3(0,19,-3),Vector3(0,17,0)])
	for i in range(1,bolt.size()):
		_bar(lightning,bolt[i-1],bolt[i],0.16,arc)
	_bar(lightning,bolt[3],Vector3(-7,19,-5),0.075,arc)
	_bar(lightning,Vector3(-7,19,-5),Vector3(-10,15,-8),0.04,arc)
	for i in 8:
		var spire := _model(storm,ROCK,Vector3(11+i*.95,-1,-4+sin(i*2.1)*3),1.5)
		spire.scale.y *= 1.0 + i*.21
		spire.rotation.y = i*1.8
	var spray_mesh := SphereMesh.new()
	spray_mesh.radial_segments = 5
	spray_mesh.rings = 2
	spray_mesh.material = _paint("9bd6d3",0.21)
	for i in 80:
		spray.append(_part(storm,spray_mesh,Vector3.ZERO))
	_rain()


func _rain() -> void:
	storm.add_child(rain_lines)
	var streak := BoxMesh.new()
	streak.size = Vector3(.016,.82,.016)
	var drops := _paint("85adc8",.28)
	drops.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drops.albedo_color.a = .45
	streak.material = drops
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = streak
	mm.instance_count = 1320
	for i in mm.instance_count:
		var at := Vector3(rng.randf_range(-32,32),rng.randf_range(-4,50),rng.randf_range(-12,31))
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.BACK,.32),at))
	rain_lines.multimesh = mm
	rain_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _on_deck() -> void:
	var nail := _paint("354249")
	var grain := _paint("502c21")
	for i in range(-6,7):
		var plank := BoxMesh.new()
		plank.size = Vector3(.093,.04,1.5)
		_part(deck,plank,Vector3(i*.095,-.02,0),_paint(["673517","733f27","854829"][absi(i)%3]))
		for j in [-1,1]:
			var pin := CylinderMesh.new()
			pin.top_radius = .005
			pin.bottom_radius = .005
			pin.height = .002
			pin.radial_segments = 8
			_part(deck,pin,Vector3(.095*i+.029*j,0,.104*j),nail)
		for j in 8:
			var offset := Vector3(i*.095+rng.randf_range(-.04,.04),.00025,rng.randf_range(-.22,.22))
			_bar(deck,offset,offset+Vector3.BACK*rng.randf_range(.015,.1),.00065,grain)
	var flame := OmniLight3D.new()
	flame.light_color = Color("ff9a48")
	flame.light_energy = .48
	flame.omni_range = .55
	flame.position = Vector3(-.17,.16,.035)
	deck.add_child(flame)


func _below() -> void:
	var mote := SphereMesh.new()
	mote.rings = 3
	mote.radial_segments = 6
	var glow := _paint("75ece5",.72)
	mote.material = glow
	for i in 90:
		flecks.append(_part(depths,mote,Vector3.ZERO))


func _on_land() -> void:
	var sand := BoxMesh.new()
	sand.size = Vector3(80,1,26)
	sand_mat.shader = preload("res://src/cinematic/Sand.gdshader")
	var dune := _part(beach,sand,Vector3(0,-.292,9),sand_mat)
	dune.rotation.x = -.023
	for i in 85:
		var pebble := SphereMesh.new()
		pebble.rings = 2
		pebble.radial_segments = 5
		var x := rng.randf_range(-2.4,2.4)
		var z := rng.randf_range(-2.9,.35)
		if Vector2(x,z).length()<.18:
			continue
		var f := _part(beach,pebble,Vector3(x,-.012+.023*z,z),_paint(["cb8d59","fff0c2","8a5737"][i%3]))
		f.scale = Vector3(.037,.013,.023)*rng.randf_range(.2,2.1)
		f.rotation.y = i
	for i in 13:
		var isle := _model(beach,ROCK,Vector3(-26+i*1.8,-.7,-36+cos(i)*2),2.5)
		isle.scale.y *= 1.+sin(i*.4)*.7
		isle.rotation.y = i
	for i in 3:
		_model(beach,PALM,Vector3(-3.65-i*1.15,-.39,-3.85+i*.41),.39+i*.14).rotation.y = 2.3+i
	var ribs := _model(beach,WRECK,Vector3(4.55,-.58,-5.2),.58)
	ribs.rotation = Vector3(.08,-.8,.15)
	for i in 6:
		var beam := BoxMesh.new()
		beam.size = Vector3(.17,.095,1.25)
		var wood := _part(beach,beam,Vector3(1.+i*.42,.005,-1.16+sin(i*2.4)),_paint("693e24"))
		wood.rotation = Vector3(-.015,i*.89,.08)
	for i in 4:
		var bird := Node3D.new()
		beach.add_child(bird)
		birds.append(bird)
		for side in [-1,1]:
			var wing := Node3D.new()
			bird.add_child(wing)
			var feathers := _paint("302435")
			_bar(wing,Vector3.ZERO,Vector3(.31*side,.106,0),.039,feathers)
			_bar(wing,Vector3(.31*side,.106,0),Vector3(.59*side,.035,.12),.027,feathers)


func _titles() -> void:
	overlay.layer = 8
	for bottom in [false,true]:
		var matte := ColorRect.new()
		matte.color = Color("030708")
		overlay.add_child(matte)
		matte.anchor_right = 1.
		matte.anchor_top = .906 if bottom else 0.
		matte.anchor_bottom = 1. if bottom else .094
	overlay.add_child(location)
	location.anchor_top = .66
	location.anchor_left = .12
	location.add_theme_color_override("font_color",Color("ffe2a2"))
	location.add_theme_color_override("font_outline_color", Color("281708"))
	location.add_theme_color_override("font_shadow_color",Color("281708"))
	location.add_theme_constant_override("shadow_offset_y",2)
	location.text = "P O R T   R O Y A L"
	overlay.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.anchor_top = .906
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.offset_right = -30
	_update_skip_hint()
	Input.joy_connection_changed.connect(_update_skip_hint)
	overlay.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.color = Color("030708")
	_resize()
	get_viewport().size_changed.connect(_resize)


func _update_skip_hint(_device := 0, _connected := false) -> void:
	hint.text = "Esc to skip" if Input.get_connected_joypads().is_empty() else "Start or Esc to skip"


func _resize() -> void:
	var h := get_viewport().get_visible_rect().size.y
	location.add_theme_font_size_override("font_size",clampi(roundi(h*.038),16,44))
	location.add_theme_constant_override("outline_size", clampi(roundi(h * .003), 2, 4))
	hint.add_theme_font_size_override("font_size", clampi(roundi(h * .023), 15, 25))


func _input(event: InputEvent) -> void:
	if leaving or not event.is_pressed() or event.is_echo():
		return
	if (event is InputEventKey and event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]) or (
			event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_START,JOY_BUTTON_A,JOY_BUTTON_B]) or (
			event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		# The menu activates in the GUI phase, after input dispatch. A new
		# press here is a distinct skip, even on the first frame.
		_finish()


func _finish() -> void:
	if leaving:
		return
	leaving = true
	set_process(false)
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
	black.modulate.a = 1.
	finished.emit()


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		_finish()
		return
	while next_cue < CUES.size() and elapsed >= CUES[next_cue][0]:
		var cue: Array = CUES[next_cue]
		_sound(cue[1],cue[2],cue[3])
		next_cue += 1
	compose(elapsed)


func _shot(eye: Vector3, target: Vector3, lens: float, roll := 0.0) -> void:
	camera.position = eye
	camera.look_at(target)
	camera.rotate_object_local(Vector3.BACK,roll)
	camera.fov = lens


## All transforms sample a common clock, including the baked Bob clip.
func compose(t: float) -> void:
	var close := t >= 3.65 and t < 7.25
	var under := t >= 10.0 and t < 14.20
	var land := t >= 14.20
	var dawn := 1.0 if land else 0.0
	sand_mat.set_shader_parameter("phase",t)
	sea.position.y = -.135 if land else 0.0
	var flash := smoothstep(7.46,7.69,t)*(1.0-smoothstep(7.74,8.36,t))
	var wreck := smoothstep(7.77,10.,t)
	var end := smoothstep(18.95,19.90,t)
	storm.visible = not (close or under or land)
	deck.visible = close
	depths.visible = under
	beach.visible = land
	sea.visible = storm.visible or land
	compass.visible = close or under or land
	# Sample the damage from the shot clock so replay and seeking agree.
	crystal.set_shader_parameter(&"damaged", under or land)
	for material in [sky_mat,sea_mat]:
		material.set_shader_parameter("phase",t)
		material.set_shader_parameter("flash",flash)
		material.set_shader_parameter("dawn",dawn)
	sky_mat.set_shader_parameter("dive",1.0 if under else 0.0)
	key.light_color = Color("ffda92") if land else (Color("5acedf") if under else Color("a4d9ff"))
	key.light_energy = 1.54 if land else 1.19+flash*2.7
	env.ambient_light_color = Color("ffd2aa") if land else (Color("4294ae") if under else Color("7692ab"))
	env.ambient_light_energy = .42 if land else .40
	env.fog_enabled = storm.visible or land
	env.fog_density = .007
	env.fog_light_color = Color("eeaa77") if land else Color("457193")
	env.fog_sky_affect = .08
	location.modulate.a = smoothstep(16.25,17.15,t)*(1.-smoothstep(18.52,19.48,t))
	black.color = Color("030708")
	black.modulate.a = maxf(1.-smoothstep(0.,.85,t),end)
	if t>9.45 and t<10.52:
		black.color = Color("9bcbd5")
		black.modulate.a = smoothstep(9.45,9.99,t)*(1.-smoothstep(10.,10.52,t))
	if t>13.33 and t<14.85:
		black.modulate.a = smoothstep(13.33,14.16,t)*(1.-smoothstep(14.20,14.85,t))
	loops[0].volume_db = -15.-smoothstep(9.45,10.1,t)*36.-end*25.
	loops[1].volume_db = -10.-smoothstep(9.9,10.6,t)*21.+smoothstep(13.6,14.9,t)*22.-end*44.
	loops[2].volume_db = -17.-smoothstep(9.3,10.,t)*53.
	if storm.visible:
		var approach := t if t<3.65 else 3.65+(t-7.25)*1.5
		ship.position = Vector3(-7.+approach*1.96,-2.05+.35*sin(t*2.3)-wreck*2.5,0.)
		ship.rotation = Vector3(.055*sin(t*2.3)+wreck*.45,1.38,.125*sin(t*1.74)+wreck*.58)
		mast.rotation.z = -1.16*pow(smoothstep(7.94,9.8,t),1.6)
		lightning.visible = t>=7.59 and t<7.96
		rain_lines.position = Vector3(4.,-10.,0.)*(t if t<4. else t-7.25)
		for i in spray.size():
			var u := t-8.37-(i%11)*.05
			var drop := spray[i]
			drop.visible = u>0.
			drop.position = Vector3(9.+sin(i*7.3)*u*6.,(5.+i%14)*u-8.*u*u,1.+u*cos(i*.8)*6.)
			drop.rotation.z = -(sin(i*7.3)+.13)*u
			drop.scale = Vector3(.55,1.,.48)*(.17+(i%6)*.095)
		if t<3.65:
			_shot(Vector3(-10.+t*2.6,4.+t*.52,39.-t*1.25),Vector3(-3.+t*1.56,9.35,0),44.,.036*sin(t*1.4))
		else:
			var k := t-7.25
			_shot(Vector3(16.-k*2.,3.65+sin(k*2.),26.-2.3*k),Vector3(3.5,9.2-wreck*5.,0.),48.,-.04-.085*wreck)
	elif close:
		var u := (t-3.65)/3.6
		compass.scale = Vector3.ONE
		compass.position = Vector3(.012*sin(t*3.),.001,.004*cos(t*3.))
		compass.rotation = Vector3(0.,-.28+.07*sin(t*4.),0.)
		needle.seek(u*4.0,true)
		_shot(Vector3(.067-.112*u,.205-.011*u,.141-.095*u),compass.position+Vector3.UP*.013,43.,-.1+.2*u)
	elif under:
		var u := (t-10.)/4.2
		compass.scale = Vector3.ONE
		compass.position = Vector3(.038*sin(5.*u),.11-.37*u,.035*sin(u*6.))
		compass.rotation = Vector3(1.15+.44*sin(u*6.),1.05*cos(u*3.5),0.)
		compass.rotate_object_local(Vector3.UP,u*4.1)
		needle.seek(3.999,true)
		_shot(Vector3(0,.075-.25*u,.25+.185*u),Vector3(0,.106-.34*u,0),44.,-.24*u)
		for i in flecks.size():
			var mote := flecks[i]
			mote.position = Vector3(sin(i*65.3)*.24+.025*sin(t*3.+i),fposmod(i*.037+u*(.42+.13*(i%4)),.70)-.46,cos(i*27.8)*.22-.09)
			mote.scale = Vector3.ONE*(.00065+.00067*(i%5))
	else:
		var u := smoothstep(14.45,19.55,t)
		compass.scale = Vector3.ONE
		compass.position = Vector3(0.,.001,0.)
		compass.rotation = Vector3(-.023,-.67,0.)
		needle.seek(3.999,true)
		_shot(Vector3(.046-.105*u,.16+.55*u,.126+1.04*u),Vector3(0,.012,.0).lerp(Vector3(.07,1.61,-3.),u*u),44.+9.*u)
		for i in birds.size():
			var bird := birds[i]
			bird.position = Vector3(-9.+(t-14.)*2.5-i*1.8,6.5+sin(i*2.+t*.6),-25.-i*1.8)
			for j in 2:
				bird.get_child(j).rotation.z = (.33*sin(t*4.2+i)+.09)*(-1. if j==0 else 1.)
