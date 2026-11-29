class_name BucketheadZombie extends NormalZombieBase
## 铁通僵尸

@export var bucket_texture_2: Texture2D

@export var bucket_texture_3: Texture2D

@export var bucket_node: Sprite2D

## 铁桶上的泳池突袭海草装饰。
@export var bucket_seaweed_node: Sprite2D

func show_pool_rise_seaweed() -> void:
	has_pool_rise_seaweed = true
	for seaweed in [bucket_seaweed_node, outer_arm_seaweed_node, ducky_tube_seaweed_node]:
		seaweed.rotation = randf_range(-PI, PI)
		seaweed.scale = Vector2.ONE * randf_range(0.6, 0.8)
		seaweed.show()
