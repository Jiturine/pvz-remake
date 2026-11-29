class_name PuffShroomMuzzle extends SaveableParticle

@export var particles: GPUParticles2D

func _ready():
	super._ready()
	if not is_restoring:
		particles.amount_ratio = rng.randf_range(0.75, 1.0)
	_start_particle(particles)


func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(particles):
		queue_free()
