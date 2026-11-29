class_name ZomboniTireParticle extends SaveableParticle
## 冰车僵尸爆胎时的粒子效果

@export var dirt: GPUParticles2D
@export var smoke: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(dirt)
	_start_particle(smoke)

func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(dirt) and is_particle_effect_finished(smoke):
		queue_free()
