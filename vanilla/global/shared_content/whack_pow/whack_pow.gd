class_name WhackPow extends SaveableParticle
## 锤中普通僵尸时显示的短暂 POW

@export var particles: GPUParticles2D

var _shake_rng := RandomNumberGenerator.new()

func _ready() -> void:
	super._ready()
	_start_particle(particles)
	_apply_shake()

func _process(delta: float) -> void:
	super._process(delta)
	_apply_shake()
	if is_particle_effect_finished(particles):
		queue_free()

## 震动不累加位移，按实例种子与 100Hz 时间定位，读档后仍能复现。
func _apply_shake() -> void:
	var strength := maxf(1.0 - age / (particles.lifetime * 0.5), 0.0)
	var tick := floori(age * 100.0)
	_shake_rng.seed = seed ^ (tick * 0x9e3779b9)
	particles.position = Vector2(_shake_rng.randf_range(-1.0, 1.0),
		_shake_rng.randf_range(-1.0, 1.0)) * strength
