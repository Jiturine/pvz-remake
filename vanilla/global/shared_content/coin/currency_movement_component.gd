class_name CurrencyMovementComponent extends DroppedItemMovementComponent
## 钱币的移动组件

const COLLECT_TAU := 0.21
const FADE_DURATION := 0.15

var age := 0.0
var ground_lifetime := 7.5
var fade_left := FADE_DURATION
var magnet_target: Node2D
var magnet_destination_offset := Vector2.ZERO
var collect_target := Vector2.ZERO
var _base_scale := Vector2.ONE

func _init() -> void:
	gravity = 1500.0

func _ready() -> void:
	_connect_signal()

## 按原版钱币抛物线初始化。
func create_from_drop(origin: Vector2) -> void:
	var coin := get_parent() as CurrencyCollectible
	coin.global_position = origin
	touch_ground = false
	velocity = Vector2(randf_range(-80.0, 80.0), randf_range(-320.0, -220.0))
	ground_y = origin.y + randf_range(25.0, 45.0)
	ground_lifetime = 15.0 if coin.coin_value >= 1000 else 7.5
	if coin.coin_value >= 1000:
		Global.audio_manager.play_sfx(&"chime")

## 将钱币交给吸金磁
func attract_to(target: Node2D, offset: Vector2) -> void:
	if (get_parent() as CurrencyCollectible).is_collected:
		return
	magnet_target = target
	magnet_destination_offset = offset

func _process(delta: float) -> void:
	var coin := get_parent() as CurrencyCollectible
	age += delta
	if coin.is_collected:
		_move_to_collection_target(coin, delta)
		return
	if is_instance_valid(magnet_target):
		var target := magnet_target.global_position + magnet_destination_offset
		var distance := coin.global_position.distance_to(target)
		if distance < 20.0:
			coin.collect()
		else:
			var factor := lerpf(2.0, 5.0, clampf(distance / 30.0, 0.0, 1.0))
			coin.global_position = coin.global_position.move_toward(target, distance * factor * delta)
		return
	if not touch_ground:
		super._process(delta)
		if touch_ground and coin.entity_id == &"coin_gold":
			Global.audio_manager.play_sfx(&"money_falls")
		return
	ground_lifetime -= delta
	if ground_lifetime > 0.0:
		return
	fade_left -= delta
	coin.modulate.a = clampf(fade_left / FADE_DURATION, 0.0, 1.0)
	if fade_left <= 0.0:
		coin.expire()

func _move_to_collection_target(coin: CurrencyCollectible, delta: float) -> void:
	var difference := collect_target - coin.global_position
	var distance := difference.length()
	if distance < 8.0:
		coin.queue_free()
		return
	coin.global_position += difference * delta / COLLECT_TAU
	coin.scale = _base_scale * clampf(distance * 0.05, 0.5, 1.0)
	coin.modulate.a = clampf(distance * 0.035, 0.35, 1.0)

func _on_collection_started(coin: CurrencyCollectible) -> void:
	magnet_target = null
	_base_scale = coin.scale

func _connect_signal() -> void:
	var coin := get_parent() as CurrencyCollectible
	if not coin.collection_started.is_connected(_on_collection_started):
		coin.collection_started.connect(_on_collection_started)

func save() -> Dictionary:
	var data := super.save()
	data.merge({
		"age": age,
		"ground_lifetime": ground_lifetime,
		"fade_left": fade_left,
		"collect_target": collect_target,
		"base_scale": _base_scale
	})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	age = data.get("age", 0.0)
	ground_lifetime = data.get("ground_lifetime", 7.5)
	fade_left = data.get("fade_left", FADE_DURATION)
	collect_target = data.get("collect_target", Vector2.ZERO)
	_base_scale = data.get("base_scale", Vector2.ONE)
	_connect_signal()
