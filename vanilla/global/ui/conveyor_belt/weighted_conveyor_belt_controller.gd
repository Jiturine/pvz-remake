class_name WeightedConveyorBeltController extends ConveyorBeltController
## 按分档间隔、加权卡池和重复卡抑制规则出卡。

var card_weights: Dictionary[StringName, int] = {}
var interval_multiplier := 1.0
var time_left := 0.0
var _last_card_id: StringName


func _init(p_belt: ConveyorBelt, weights: Dictionary[StringName, int]) -> void:
	super(p_belt)
	card_weights = weights.duplicate()


## 满带时暂停出卡计时，由关卡运行循环推进。
func update(delta: float) -> void:
	if belt.is_full():
		return
	time_left -= delta
	if time_left > 0.0:
		return
	var current_cards := belt.get_card_ids()
	time_left = _get_interval(current_cards.size()) * interval_multiplier
	var card_id := _pick_card(current_cards)
	if card_id.is_empty():
		return
	_last_card_id = card_id
	add_card(card_id)


func save() -> Dictionary:
	var data := super.save()
	data["time_left"] = time_left
	data["last_card_id"] = _last_card_id
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	time_left = data.get("time_left", 0.0)
	_last_card_id = StringName(data.get("last_card_id", &""))


## 子类调整具体玩法的权重，再统一应用带内重复卡抑制。
func get_card_weight(card_id: StringName, _current_cards: Array[StringName]) -> int:
	return card_weights.get(card_id, 0)


func get_effective_weight(card_id: StringName, current_cards: Array[StringName]) -> int:
	var weight := maxi(get_card_weight(card_id, current_cards), 0)
	if weight == 0:
		return 0
	if card_weights.size() > 2:
		var count := current_cards.count(card_id)
		if count >= 4:
			weight = 1
		elif count >= 3:
			weight = 5
		elif card_id == _last_card_id:
			weight = floori(float(weight) / 2.0)
	return weight


func _get_interval(card_count: int) -> float:
	if card_count > 8:
		return 10.0
	if card_count > 6:
		return 5.0
	if card_count > 4:
		return 4.25
	return 4.0


func _pick_card(current_cards: Array[StringName]) -> StringName:
	var total := 0
	var effective: Dictionary[StringName, int] = {}
	for card_id in card_weights:
		var weight := get_effective_weight(card_id, current_cards)
		if weight <= 0:
			continue
		effective[card_id] = weight
		total += weight
	if total <= 0:
		return &""
	var pick := randi_range(0, total - 1)
	for card_id in effective:
		pick -= effective[card_id]
		if pick < 0:
			return card_id
	return &""
