class_name LawnAudio extends RefCounted
## 共用的交互与弹射物音效辅助方法。

## 头盔声在伤害前决定，破盔的一击仍按命中的防具播放。
## 二类盾牌、车辆和僵王的金属声由承伤入口处理。
static func projectile_impact(target: Character, body_sfx: StringName = &"splat", helmet_sound := true) -> void:
	if body_sfx not in [&"", &"splat"]:
		Global.audio_manager.play_sfx(body_sfx)
	if helmet_sound and target != null:
		for child in target.get_children():
			if not child is ZombieArmorComponent or child.current_armor_health <= 0:
				continue
			if child is BucketArmorComponent:
				Global.audio_manager.play_sfx(&"shield_hit")
				return
			if child is ConeArmorComponent or child is FootballHelmetArmorComponent or child is DiggerHelmetArmorComponent:
				Global.audio_manager.play_sfx(&"plastic_hit")
	if body_sfx == &"splat":
		Global.audio_manager.play_sfx(body_sfx)

static func button(button_node: BaseButton, press_sfx: StringName = &"tap", hover_sfx: StringName = &"") -> void:
	var press := Global.audio_manager.play_sfx.bind(press_sfx, 0.0)
	if not button_node.button_down.is_connected(press):
		button_node.button_down.connect(press)
	if hover_sfx != &"":
		button_node.mouse_entered.connect(func() -> void:
			if not button_node.disabled:
				Global.audio_manager.play_sfx(hover_sfx)
		)

static func buttons(root: Node, press_sfx: StringName = &"tap") -> void:
	for child in root.find_children("*", "BaseButton", true, false):
		var ancestor: Node = child.get_parent()
		while ancestor != null and ancestor != root and not ancestor is Card:
			ancestor = ancestor.get_parent()
		if ancestor is Card:
			continue
		var sound := press_sfx
		if child.name == &"ConfirmButton" or child.get_parent().name in [&"ConfirmButton", &"CloseButton"]:
			sound = &"gravebutton"
		button(child as BaseButton, sound)
