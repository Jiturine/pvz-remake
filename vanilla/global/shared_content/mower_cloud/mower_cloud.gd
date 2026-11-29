class_name MowerCloud extends SaveableParticle
## 小推车碾压后散开的烟雾。

@export var small_clouds: GPUParticles2D
@export var big_clouds: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(small_clouds)
	_start_particle(big_clouds)
	_update_alpha()

func _process(delta: float) -> void:
	super._process(delta)
	_update_alpha()
	if is_particle_effect_finished(small_clouds) and is_particle_effect_finished(big_clouds):
		queue_free()

func _update_alpha() -> void:
	modulate.a = clampf(1.0 - age / 1.6, 0.0, 1.0)
