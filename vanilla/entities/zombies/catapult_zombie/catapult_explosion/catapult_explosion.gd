class_name CatapultExplosion extends SaveableParticle
## 原版 CatapultExplosion.xml 对应的投篮车解体粒子。

@export var particles: Array[GPUParticles2D]

func _ready() -> void:
	super._ready()
	for particle in particles:
		_start_particle(particle)

func _process(delta: float) -> void:
	super._process(delta)
	for particle in particles:
		if not is_particle_effect_finished(particle):
			return
	queue_free()
