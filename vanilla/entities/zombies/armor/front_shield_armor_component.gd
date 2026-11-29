@abstract class_name FrontShieldArmorComponent extends ZombieArmorComponent
## 二类防具 (如铁门、报纸和梯子) 的基类组件

var shield_highlight_timer := 0.0
var shield_highlight_time := 0.25

const SHIELD_HIGHLIGHT_EFFECT := &"shield_damage_highlight"

func _ready() -> void:
	super._ready()
	_refresh_shield_highlight()

func _process(delta: float) -> void:
	if shield_highlight_timer <= 0.0:
		return
	shield_highlight_timer = maxf(shield_highlight_timer - delta, 0.0)
	_refresh_shield_highlight()

func initialize(data: Dictionary) -> void:
	armor_layer = &"front_shield"
	super.initialize(data)

func save() -> Dictionary:
	var data := super.save()
	data["shield_highlight_timer"] = shield_highlight_timer
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	shield_highlight_timer = data.get("shield_highlight_timer", 0.0)
	_refresh_shield_highlight()

func can_absorb_damage(info: Dictionary) -> bool:
	return info.get("armor_mode", &"normal") != &"bypass_front_shield" \
		and _is_hit_from_front(info) \
		and super.can_absorb_damage(info)

func _trigger_damage_highlight() -> void:
	shield_highlight_timer = shield_highlight_time

func _refresh_shield_highlight() -> void:
	var effects := _shield_effect_layer()
	if shield_highlight_timer <= 0.0:
		effects.remove_blend_multiply(SHIELD_HIGHLIGHT_EFFECT)
		effects.remove_blend_texture_add(SHIELD_HIGHLIGHT_EFFECT)
		return
	# 原版盾牌 render group：ColorOverride = counter*10，随后额外以白色
	# additive 再绘制一次。25 tick 在本项目中对应 0.25 秒。
	var counter := ceili(shield_highlight_timer * 100.0)
	var gray := minf(counter * 10.0 / 255.0, 1.0)
	effects.set_blend_multiply(SHIELD_HIGHLIGHT_EFFECT, Color(gray, gray, gray, 1.0))
	effects.set_blend_texture_add(SHIELD_HIGHLIGHT_EFFECT, Color.WHITE)

@abstract func _shield_effect_layer() -> EffectLayer

func _is_hit_from_front(info: Dictionary) -> bool:
	var zombie := get_parent() as Character
	var target_position_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var direction: Variant = info.get("direction")
	if direction is Vector3 and not is_zero_approx((direction as Vector3).x):
		return signf((direction as Vector3).x) == float(-zombie.direction)
	var origin: Variant = info.get("origin")
	if origin is Vector3:
		var offset_x := (origin as Vector3).x - target_position_comp.position_3d.x
		if not is_zero_approx(offset_x):
			return signf(offset_x) == float(zombie.direction)
	var source := info.get("source") as Node
	if source:
		var source_position_comp := Component.get_comp(source, Position3DComponent) as Position3DComponent
		if source_position_comp:
			var offset_x := source_position_comp.position_3d.x - target_position_comp.position_3d.x
			if not is_zero_approx(offset_x):
				return signf(offset_x) == float(zombie.direction)
	return true

func absorb_damage(damage: int, info: Dictionary) -> int:
	if damage > 0 and current_armor_health > 0 and (self is ScreenDoorShieldComponent or self is LadderShieldComponent) and info.get("armor_mode", &"normal") != &"hit_front_shield_and_body":
		Global.audio_manager.play_sfx(&"shield_hit")
	return super.absorb_damage(damage, info)
