class_name ConeheadZombie extends NormalZombieBase
## 路障僵尸

@export var cone_texture_2: Texture2D

@export var cone_texture_3: Texture2D

@export var cone_node: Sprite2D

## 路障上的泳池突袭海草装饰。
@export var cone_seaweed_node: Sprite2D

func show_pool_rise_seaweed() -> void:
	has_pool_rise_seaweed = true
	for seaweed in [cone_seaweed_node, outer_arm_seaweed_node, ducky_tube_seaweed_node]:
		seaweed.rotation = randf_range(-PI, PI)
		seaweed.scale = Vector2.ONE * randf_range(0.6, 0.8)
		seaweed.show()
