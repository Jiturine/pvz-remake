class_name TombstoneRise extends SaveableParticle
## 墓碑升起的粒子效果

@export var dirt_small: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(dirt_small, 1.2)

func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(dirt_small):
		queue_free()
