class_name ZombieRise extends SaveableParticle
## 僵尸从墓碑出土的粒子效果，有一个手臂伸出

const EFFECT_DURATION := 2.0

## 对手臂单独施加地面裁剪的效果层。
@export var arm_layer: EffectLayer

## 驱动手臂伸出、停留和消失过程的动画播放器
@export var arm_animation_player: AnimationPlayer

@export var dirt_splash: GPUParticles2D

@export var dirt_clumps: GPUParticles2D

func _ready() -> void:
	super._ready()
	arm_layer.set_bottom_clip(global_position.y)
	arm_animation_player.play(&"rise")
	arm_animation_player.seek(minf(age, EFFECT_DURATION), true)
	_start_particle(dirt_splash, 0.9)
	_start_particle(dirt_clumps, 0.01)

func _process(delta: float) -> void:
	super._process(delta)
	if age >= EFFECT_DURATION:
		queue_free()
