class_name PuffTrail extends SaveableParticle

@export var trail: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(trail)
