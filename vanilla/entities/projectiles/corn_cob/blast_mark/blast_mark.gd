class_name BlastMark extends SaveableParticle

@export var particle: GPUParticles2D

func _ready():
	super._ready()
	_start_particle(particle)


func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(particle):
		queue_free()
