class_name DiggerRise extends SaveableParticle
## 矿工僵尸出土粒子效果

@export var dirt_splash: GPUParticles2D
@export var dirt_animation: AnimationPlayer

func _ready() -> void:
	super._ready()
	_start_particle(dirt_splash)
	dirt_animation.play(&"Rising")
	dirt_animation.seek(age * dirt_animation.speed_scale, true)


func _process(delta: float) -> void:
	super._process(delta)
	dirt_animation.seek(age * dirt_animation.speed_scale, true)
	if age * dirt_animation.speed_scale >= dirt_animation.current_animation_length and is_particle_effect_finished(dirt_splash):
		queue_free()
