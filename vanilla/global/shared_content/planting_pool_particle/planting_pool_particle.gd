class_name PlantingPoolParticle extends SaveableParticle
## 植物种植在水中的粒子效果

@export var splat_bits_particles: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(splat_bits_particles)

func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(splat_bits_particles):
		queue_free()
