class_name DiggerTunnel extends SaveableParticle
## 矿工行进过程中的泥土粒子

@export var dirt_splash: GPUParticles2D
@export var dirt_clumps: GPUParticles2D
@export var ground_spawn_rate: Curve

var _stopped := false
var _stopped_transform := Transform2D.IDENTITY

func _ready() -> void:
	super._ready()
	if _stopped:
		top_level = true
		global_transform = _stopped_transform
	_start_particle(dirt_splash)
	_start_particle(dirt_clumps)
	_update_emitters()

func _process(delta: float) -> void:
	super._process(delta)
	_update_emitters()
	if _stopped and is_particle_effect_finished(dirt_splash) and is_particle_effect_finished(dirt_clumps):
		queue_free()

func save() -> Dictionary:
	var data := super.save()
	data["stopped"] = _stopped
	data["stopped_transform"] = _stopped_transform
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	_stopped = data["stopped"]
	_stopped_transform = data["stopped_transform"]

func stop() -> void:
	if _stopped:
		return
	_stopped = true
	# 已扬起的泥土留在地表，不随宿主的出土高度上下移动。
	_stopped_transform = global_transform
	top_level = true
	global_transform = _stopped_transform
	_stop_particle(dirt_splash)
	_stop_particle(dirt_clumps)
	_update_emitters()

func _update_emitters() -> void:
	dirt_splash.emitting = not _stopped
	dirt_clumps.emitting = not _stopped
	dirt_clumps.amount_ratio = ground_spawn_rate.sample(fmod(age, 0.8) / 0.8) / 10.0
