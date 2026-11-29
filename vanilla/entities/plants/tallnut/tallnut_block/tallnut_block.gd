class_name TallnutBlock extends SaveableParticle

@export var particles: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(particles)


func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(particles):
		queue_free()
