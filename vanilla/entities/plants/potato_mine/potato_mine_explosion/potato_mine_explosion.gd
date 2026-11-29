class_name PotatoMineExplosion extends SaveableParticle

@export var mashed: GPUParticles2D

@export var low_parts: GPUParticles2D

@export var high_parts: GPUParticles2D

@export var word: GPUParticles2D

@export var flash: GPUParticles2D

func _ready():
	super._ready()
	_start_particle(mashed)
	_start_particle(low_parts)
	_start_particle(high_parts)
	_start_particle(word)
	_start_particle(flash)


func _process(delta: float):
	super._process(delta)
	word.position += Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
	for particles in [mashed, low_parts, high_parts, word, flash]:
		if not is_particle_effect_finished(particles):
			return
	queue_free()
