class_name Puff extends DirectHitProjectile
## 蘑菇孢子子弹

@export var trail: PuffTrail

## 仅缩放孢子主体，不改变拖尾和碰撞范围。
@export var puff_sprite: Sprite2D

## 子弹存活时间，小喷菇为 0.75 s
var max_lifetime := 0.75

var age := 0.0

func _ready() -> void:
	_update_scale()

func _physics_process(delta: float) -> void:
	age += delta
	_update_scale()
	if age >= max_lifetime:
		queue_free()
		return
	super._physics_process(delta)

func save() -> Dictionary:
	var data := super.save()
	data["age"] = age
	data["max_lifetime"] = max_lifetime
	data["trail"] = trail.save()
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	age = data.get("age", age)
	_update_scale()
	max_lifetime = data.get("max_lifetime", max_lifetime)
	if data.has("trail"):
		trail.restore(data["trail"])

func hit_entity(entity: Entity) -> void:
	var health_comp := Component.require_comp(entity, HealthComponent) as HealthComponent
	LawnAudio.projectile_impact(entity as Character)
	health_comp.take_damage(damage, {"source": self})
	_spawn_splat()
	queue_free()

func hit_ground() -> void:
	LawnAudio.projectile_impact(null)
	_spawn_splat()
	queue_free()

func _update_scale() -> void:
	puff_sprite.scale = Vector2.ONE * lerpf(0.3, 1.0, clampf(age / 0.3, 0.0, 1.0))

func _spawn_splat() -> void:
	var board := self.context as Board
	var splat := Global.entity_registry.create("puff_splat", "classic") as PuffSplat
	if splat:
		splat.global_position = global_position
		board.effects_node.add_child(splat)
