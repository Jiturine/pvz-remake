class_name WhackZombieRise extends SaveableParticle
## 锤僵尸模式中僵尸从墓碑冒出时的独立泥土效果

@export var dirt_splash: GPUParticles2D

@export var dirt_clumps: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(dirt_splash, 0.8)
	_start_particle(dirt_clumps, 0.01)

func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(dirt_splash) and is_particle_effect_finished(dirt_clumps):
		queue_free()
