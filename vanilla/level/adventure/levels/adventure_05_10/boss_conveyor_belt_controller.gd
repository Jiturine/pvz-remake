class_name BossConveyorBeltController extends WeightedConveyorBeltController
## 僵王关的出卡策略

var _boss: Zomboss

func _init(belt: ConveyorBelt, boss: Zomboss) -> void:
	super(belt, {&"flower_pot": 55, &"melon_pult": 10, &"jalapeno": 12,
		&"cabbage_pult": 10, &"kernel_pult": 5, &"ice_shroom": 8})
	interval_multiplier = 0.875
	_boss = boss
	time_left = 10.0

func get_card_weight(card_id: StringName, cards: Array[StringName]) -> int:
	var board := Global.get_scene_root() as Board
	var weight: int = card_weights[card_id]
	var count := cards.count(card_id)
	var pots := 0
	var empty_pots := 0
	for plant in board.get_entities(&"plant"):
		if plant.entity_id != &"flower_pot": continue
		var coord: Variant = board.find_plant_grid_coord(plant)
		if coord == null: continue
		pots += 1
		if board.get_plants_at(coord).size() == 1: empty_pots += 1
	if card_id == &"flower_pot":
		weight = roundi(lerpf(55.0, 1.0, clampf((pots + count) / 35.0, 0.0, 1.0)))
	if card_id in [&"melon_pult", &"kernel_pult", &"cabbage_pult"]:
		if empty_pots <= 2: weight = floori(weight / 5.0)
		elif empty_pots <= 5: weight = floori(weight / 3.0)
	if card_id == &"flower_pot" and is_instance_valid(_boss) and _boss.animation_state == Zomboss.AnimationState.DropRV:
		weight = 500
	return weight
