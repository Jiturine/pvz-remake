class_name PlantingParticle extends SaveableParticle
## 植物种植在泥土上时的粒子效果

@export var splat_bits_particles: GPUParticles2D

func _ready():
	super._ready()
	_start_particle(splat_bits_particles)


func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(splat_bits_particles):
		queue_free()
