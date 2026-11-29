class_name Powie extends SaveableParticle
## 樱桃炸弹的爆炸粒子效果

@export var small_clouds: GPUParticles2D

@export var big_clouds: GPUParticles2D

@export var word: GPUParticles2D

func _ready():
	super._ready()
	_start_particle(small_clouds)
	_start_particle(big_clouds)
	_start_particle(word)


func _process(delta: float) -> void:
	super._process(delta)
	for particles in [small_clouds, big_clouds, word]:
		if not is_particle_effect_finished(particles):
			return
	queue_free()
