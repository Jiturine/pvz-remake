class_name ZombieDropItem extends Entity
## 僵尸通用掉落物

@export var effect_layer: EffectLayer

## 来源组件与订阅者约定的部件属性；允许 Mod 使用自己的键。
var properties: Dictionary = {}

var is_active := false

var velocity_3d := Vector3.ZERO

var gravity := 0.0

var rotation_speed := 0.0

var collision_spin_speed := 0.0

var age := 0.0

var duration := 1.0

## 淡出起点（生命周期比例）
var fade_start_ratio := 1.0

## 初始旋转衰减终点（生命周期比例）
var spin_end_ratio := 1.0

## 碰撞后的旋转系数
var collision_spin := 0.0

## 碰撞后的额外恒定平移速度
var constant_velocity_3d := Vector3.ZERO

var ground_collision := true

## 反弹系数的起止值（生命周期比例）
var bounce := Vector2.ZERO

## 反弹系数的过渡区间
var bounce_fade := Vector2.ZERO

func _physics_process(delta: float) -> void:
	var board := self.context as Board
	if not is_active:
		return
	var position_comp := Component.require_comp(self, Position3DComponent) as Position3DComponent

	age += delta
	if age >= duration:
		queue_free()
		return

	velocity_3d.z -= gravity * delta
	position_comp.position_3d += velocity_3d * delta
	position_comp.position_3d += constant_velocity_3d * delta
	var ground_z := board.get_ground_z(position_comp.position_3d)
	if position_comp.position_3d.z <= ground_z and board.is_in_water(
		Vector3(position_comp.position_3d.x, position_comp.position_3d.y, ground_z)
	):
		# 碎片触水后移除
		queue_free()
		return
	if ground_collision and board.is_under_ground(position_comp.position_3d):
		position_comp.position_3d.z = ground_z
		position_comp.shadow_surface_z = ground_z
		var reflect := _collision_reflect(age / duration)
		var screen_velocity_y := -velocity_3d.z * 80.0
		collision_spin_speed = screen_velocity_y * collision_spin / 1000.0
		velocity_3d.x *= reflect
		velocity_3d.z *= -reflect

	var time_ratio := age / duration
	var launch_spin_factor := 0.0
	if spin_end_ratio > 0.0 and time_ratio < spin_end_ratio:
		launch_spin_factor = 1.0 - time_ratio / spin_end_ratio
	else:
		rotation_speed = 0.0
	var collision_spin_factor := 0.0
	if time_ratio < fade_start_ratio:
		collision_spin_factor = 1.0
		if fade_start_ratio > spin_end_ratio:
			collision_spin_factor -= inverse_lerp(spin_end_ratio, fade_start_ratio, maxf(time_ratio, spin_end_ratio))
	else:
		collision_spin_speed = 0.0
	var angular_velocity := deg_to_rad(rotation_speed * launch_spin_factor) + collision_spin_speed * collision_spin_factor
	rotation += angular_velocity * delta
	if time_ratio >= fade_start_ratio:
		modulate.a = 1.0 - inverse_lerp(fade_start_ratio, 1.0, time_ratio)

func save() -> Dictionary:
	var data := super.save()
	data.merge({
		"properties": properties.duplicate(true),
		"visual_effects": {
			"multiply": effect_layer.color_multiply.duplicate(),
			"add": effect_layer.color_add.duplicate(),
			"texture_add": effect_layer.color_texture_add.duplicate(),
			"mix": effect_layer.color_mix.duplicate(),
		},
		"is_active": is_active,
		"velocity_3d": velocity_3d,
		"gravity": gravity,
		"rotation_speed": rotation_speed,
		"collision_spin_speed": collision_spin_speed,
		"age": age,
		"duration": duration,
		"fade_start_ratio": fade_start_ratio,
		"spin_end_ratio": spin_end_ratio,
		"collision_spin": collision_spin,
		"constant_velocity_3d": constant_velocity_3d,
		"ground_collision": ground_collision,
		"bounce": bounce,
		"bounce_fade": bounce_fade,
	})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	properties = data["properties"].duplicate(true)
	var effects: Dictionary = data["visual_effects"]
	add_post_restore(func(_context: RestoreContext) -> void:
		for key in effects["multiply"]:
			effect_layer.set_blend_multiply(key, effects["multiply"][key])
		for key in effects["add"]:
			effect_layer.set_blend_add(key, effects["add"][key])
		for key in effects["texture_add"]:
			effect_layer.set_blend_texture_add(key, effects["texture_add"][key])
		for key in effects["mix"]:
			effect_layer.set_blend_mix(key, effects["mix"][key])
	)
	_apply_parameters(data)
	is_active = data["is_active"]
	age = data["age"]
	collision_spin_speed = data["collision_spin_speed"]
	var time_ratio := age / duration
	modulate.a = 1.0 if time_ratio < fade_start_ratio else 1.0 - inverse_lerp(fade_start_ratio, 1.0, time_ratio)

## 从指定锚点生成某掉落物
static func spawn_from(zombie: Zombie, entity_id: StringName, 
		anchor: Node2D, parameters: Dictionary) -> ZombieDropItem:
	var drop := Global.entity_registry.create(entity_id, &"classic") as ZombieDropItem
	var board := zombie.context as Board
	var source_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var target_comp := Component.require_comp(drop, Position3DComponent) as Position3DComponent
	if parameters.has("position_3d"):
		target_comp.position_3d = parameters["position_3d"]
	else:
		var offset := anchor.global_position - zombie.global_position
		target_comp.position_3d = source_comp.position_3d + board.coord_2d_to_3d_in_xoz(offset)
		drop.rotation = anchor.global_rotation
		if anchor.global_transform.determinant() < 0.0:
			drop.scale.y *= -1.0
	drop.rotation = parameters.get("rotation", drop.rotation)
	board.add_entity(drop)
	drop.activate(parameters, zombie.visual_scale)
	return drop

## 配置并启动一次运动
func activate(parameters: Dictionary, visual_scale := 1.0) -> void:
	_apply_parameters(parameters)
	scale *= visual_scale
	velocity_3d *= visual_scale
	gravity *= visual_scale
	constant_velocity_3d *= visual_scale
	collision_spin_speed = 0.0
	age = 0.0
	modulate.a = 1.0
	is_active = true
	visible = true

func _apply_parameters(data: Dictionary) -> void:
	velocity_3d = data.get("velocity_3d", velocity_3d)
	gravity = data.get("gravity", gravity)
	rotation_speed = data.get("rotation_speed", rotation_speed)
	duration = data.get("duration", duration)
	fade_start_ratio = data.get("fade_start_ratio", fade_start_ratio)
	spin_end_ratio = data.get("spin_end_ratio", spin_end_ratio)
	collision_spin = data.get("collision_spin", collision_spin)
	constant_velocity_3d = data.get("constant_velocity_3d", constant_velocity_3d)
	ground_collision = data.get("ground_collision", ground_collision)
	bounce = data.get("bounce", bounce)
	bounce_fade = data.get("bounce_fade", bounce_fade)

func _collision_reflect(time_ratio: float) -> float:
	if time_ratio <= bounce_fade.x:
		return bounce.x
	if time_ratio >= bounce_fade.y:
		return bounce.y
	return lerpf(bounce.x, bounce.y, inverse_lerp(bounce_fade.x, bounce_fade.y, time_ratio))
