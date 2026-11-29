class_name JackExplode extends SaveableParticle
## 小丑僵尸爆炸的粒子效果

## 爆炸时抛出的螺丝、木板和弹簧碎片。
@export var parts: GPUParticles2D

@export var small_clouds: GPUParticles2D

@export var big_clouds: GPUParticles2D

@export var word: GPUParticles2D

func _ready():
	super._ready()
	_start_particle(parts)
	_start_particle(small_clouds)
	_start_particle(big_clouds)
	_start_particle(word)


func _process(delta: float) -> void:
	super._process(delta)
	for particles in [parts, small_clouds, big_clouds, word]:
		if not is_particle_effect_finished(particles):
			return
	queue_free()
