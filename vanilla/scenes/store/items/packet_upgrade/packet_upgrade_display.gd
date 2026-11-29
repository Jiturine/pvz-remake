class_name PacketUpgradeDisplay extends Node2D
## 种子槽升级商品

@export var slot_label: Label

func _ready() -> void:
	slot_label.text = "%d 槽" % (7 + int(Global.game.player_manager.current_profile.unlocks.get(&"packet_upgrade", 0)))
