class_name UmbrellaReflect extends SaveableParticle
## 被叶子保护伞弹开的篮球

@export var basketball: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(basketball)


func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(basketball):
		queue_free()
