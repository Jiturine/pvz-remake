class_name CornCob extends Projectile
## 玉米加农炮炮弹的外观；飞行轨迹和落地伤害由专用组件管理。

## 随飞行阶段旋转的弹体。
@export var body: Node2D

## 爆炸半径(格)
var blast_radius := 115.0 / 80.0

func save() -> Dictionary:
	var data := super.save()
	data["blast_radius"] = blast_radius
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	blast_radius = data.get("blast_radius", blast_radius)

func show_impact(target_world: Vector2) -> void:
	Global.audio_manager.play_sfx(&"doomshroom")
	var board := self.context as Board
	board.camera.shake(Vector2(3, -4), 0.12)
	for effect_id in [&"popcorn_splash", &"blast_mark"]:
		var effect := Global.entity_registry.create(effect_id, &"classic") as Node2D
		board.add_effect(effect, target_world)
	queue_free()
