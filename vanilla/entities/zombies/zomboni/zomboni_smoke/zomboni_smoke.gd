class_name ZomboniSmoke extends SaveableParticle
## 冰车僵尸的烟雾粒子效果

@export var smoke: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(smoke, INF)
