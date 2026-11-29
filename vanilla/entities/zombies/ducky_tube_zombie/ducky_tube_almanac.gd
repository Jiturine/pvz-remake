extends Node2D

func setup_almanac_preview() -> void:
	var zombie := $Zombie as NormalZombieBase
	zombie.setup_almanac_preview()
	zombie.set_ducky_tube_visible(true)
	zombie.set_water_visual(zombie.water_clip.global_position.y)
