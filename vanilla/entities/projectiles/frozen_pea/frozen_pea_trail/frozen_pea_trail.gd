class_name FrozenPeaTrail extends SaveableParticle

@export var flakes: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(flakes)
