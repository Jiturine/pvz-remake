class_name GardenComponent extends Component
## 盆内植物的花园组件

# 运行期倒计时，原版每次摆放盆栽重新初始化，不补发离线收益。
var _production_left := 0.0
var _chocolate_visual_active := false

## 使用前由花园入口绑定档案记录，组件直接修改这份数据。
var record: ZenGardenData.PlantRecord

## 是否为水生植物
var aquatic := false

const NEED_BUBBLE_SCENE := preload("res://vanilla/components/garden_component/garden_need_bubble.tscn")
const HAPPY_SPARKS_SCENE := preload("res://vanilla/components/garden_component/happy_sparks.tscn")

var _need_bubble: GardenNeedBubble
var _happy_sparks: GPUParticles2D

func _ready() -> void:
	_create_need_bubble.call_deferred()
	_create_happy_sparks.call_deferred()

func _process(delta: float) -> void:
	if not enabled:
		return
	_refresh_chocolate_animation()
	update_production(delta)
	_refresh_need_bubble()
	refresh_happy_sparks()

func _on_enabled() -> void:
	_refresh_need_bubble()
	refresh_happy_sparks()

func _on_disabled() -> void:
	_clear_chocolate_animation()
	if is_instance_valid(_need_bubble):
		_need_bubble.hide()
	refresh_happy_sparks()


## 幼苗不继承水生外观，在蘑菇园中也不放盆。
func has_pot() -> bool:
	match record.scene_id:
		&"vanilla:greenhouse":
			return true
		&"vanilla:mushroom_garden":
			return aquatic and get_growth_stage() != ZenGardenData.GrowthStage.Sprout
	return false


func uses_water_pot() -> bool:
	return has_pot() and aquatic and get_growth_stage() != ZenGardenData.GrowthStage.Sprout


## 普通盆口在浇水后、等待特殊养护及开心期间保持深色。
func has_watered_soil() -> bool:
	var need := get_need()
	return need != ZenGardenData.Need.Water and (
		need != ZenGardenData.Need.None or not (get_parent() as Plant).is_sleeping or is_happy())

## 查询当前养护需求。
func get_need() -> ZenGardenData.Need:
	return ZenGardenController.get_record_need(record, aquatic, (get_parent() as Plant).is_sleeping)

## 应用动画轨道触发的养护效果；返回是否发生了有效变化。
func apply_tool(tool: StringName) -> bool:
	var now := int(Time.get_unix_time_from_system())
	var need := get_need()
	if tool == &"watering_can" and need == ZenGardenData.Need.Water:
		record.times_watered += 1
		record.last_watered_time = now - randi_range(0, 8)
		if get_growth_stage() == ZenGardenData.GrowthStage.Full and record.need == ZenGardenData.Need.None:
			record.need = randi_range(ZenGardenData.Need.BugSpray, ZenGardenData.Need.Music) as ZenGardenData.Need
	elif tool == &"fertilizer" and need == ZenGardenData.Need.Fertilizer:
		record.growth_stage = (get_growth_stage() + 1) as ZenGardenData.GrowthStage
		record.last_fertilized_time = now
		record.times_watered = 0
		record.need = ZenGardenData.Need.None
	elif (tool == &"bug_spray" and need == ZenGardenData.Need.BugSpray) or (tool == &"phonograph" and need == ZenGardenData.Need.Music):
		record.last_need_fulfilled_time = now
		record.need = ZenGardenData.Need.None
		record.times_watered = 0
	else:
		return false
	return true

## 关联已加载的记录，后续修改作用于同一份档案数据。
func bind_record(data: ZenGardenData.PlantRecord) -> void:
	record = data
	if get_parent() is Marigold:
		(get_parent() as Marigold).set_flower_color(record.flower_color)
	_refresh_need_bubble()

## 返回盆栽稳定标识。
func get_plant_uuid() -> String:
	return record.id

## 返回当前成长阶段。
func get_growth_stage() -> ZenGardenData.GrowthStage:
	return record.growth_stage

## 出售价使用实际显示的金币单位，不受当前是否睡眠或开心影响。
func get_sell_price() -> int:
	var stage := get_growth_stage()
	var plant := get_parent() as Plant
	if plant.entity_id == &"marigold":
		return [1500, 2000, 2500, 3000][stage]
	if stage != ZenGardenData.GrowthStage.Full:
		return [1500, 3000, 5000][stage]
	var nocturnal := plant.entity_id in [&"puff_shroom", &"sun_shroom", &"fume_shroom", &"hypno_shroom",
		&"scaredy_shroom", &"ice_shroom", &"doom_shroom", &"sea_shroom", &"magnet_shroom", &"gloom_shroom"]
	return 10000 if aquatic or nocturnal else 8000


func save() -> Dictionary:
	return {
		"plant_uuid": get_plant_uuid(),
		"aquatic": aquatic,
	}

func restore(data: Dictionary) -> void:
	aquatic = data["aquatic"]
	var garden := Global.game.player_manager.current_profile.zen_garden
	bind_record(garden.find_plant(data["plant_uuid"]))

## 每帧调用，跨日期且距浇水至少一小时后，重置成熟陆生植物的需求
## 水生植物跨日直接选择特殊需求，不重复经过浇水阶段
func refresh_need() -> bool:
	return ZenGardenController.refresh_record_need(record, aquatic)

## 成熟盆栽完成特殊需求后，当天或不足一小时仍保持开心。
func is_happy() -> bool:
	var now := int(Time.get_unix_time_from_system())
	if get_growth_stage() != ZenGardenData.GrowthStage.Full:
		return false
	if record.scene_id == &"vanilla:wheel_barrow":
		return false
	var fulfilled := record.last_need_fulfilled_time
	if fulfilled <= 0 or fulfilled > now or not ZenGardenController.is_same_day_or_recent(now, fulfilled):
		return false
	var plant := get_parent() as Plant
	return not plant.is_sleeping

## 花园在线产币
func update_production(delta: float) -> void:
	## 不完成需求则不产币
	if not is_happy(): return

	if _production_left <= 0.0:
		_production_left = randf_range(18.0, _get_production_interval_max())
	_production_left -= delta * (2.0 if has_chocolate() else 1.0)
	if _production_left <= 0.0:
		_production_left = randf_range(18.0, _get_production_interval_max())
		spawn_coin(&"coin_gold" if randf() < _get_gold_probability() else &"coin_silver")

## 创建钱币
func spawn_coin(id: StringName) -> void:
	Global.audio_manager.play_sfx(&"spawn_sun")
	var coin := Global.entity_registry.create(id, &"classic") as CurrencyCollectible
	coin.collection_handler = Global.game.zen_garden.collect_money
	coin.z_index = 4096
	Global.game.zen_garden.scene.add_child(coin)
	var movement := Component.require_comp(coin, CurrencyMovementComponent) as CurrencyMovementComponent
	movement.create_from_drop((get_parent() as Plant).global_position)
	movement.ground_lifetime = 60.0

func _create_need_bubble() -> void:
	_need_bubble = NEED_BUBBLE_SCENE.instantiate() as GardenNeedBubble
	get_parent().add_child(_need_bubble)
	_refresh_need_bubble()


func _create_happy_sparks() -> void:
	_happy_sparks = HAPPY_SPARKS_SCENE.instantiate() as GPUParticles2D
	get_parent().add_child(_happy_sparks)
	refresh_happy_sparks()


func refresh_happy_sparks() -> void:
	if not is_instance_valid(_happy_sparks):
		return
	var happy := enabled and is_happy()
	var water := uses_water_pot()
	(_happy_sparks.material as CanvasItemMaterial).blend_mode = CanvasItemMaterial.BLEND_MODE_ADD if water else CanvasItemMaterial.BLEND_MODE_MIX
	_happy_sparks.modulate.a = 0.5 if water else 1.0
	if _happy_sparks.emitting != happy:
		_happy_sparks.emitting = happy
		if happy:
			_happy_sparks.restart()
	# 预览禁用组件时连已发射的闪光也隐藏。
	_happy_sparks.visible = happy


func _exit_tree() -> void:
	_clear_chocolate_animation()
	for visual in [_need_bubble, _happy_sparks]:
		if is_instance_valid(visual):
			visual.queue_free()

func _refresh_need_bubble() -> void:
	if not is_instance_valid(_need_bubble):
		return
	var need := get_need() if enabled else ZenGardenData.Need.None
	var icon_frame := int(need) - int(ZenGardenData.Need.Fertilizer) if need in [ZenGardenData.Need.Fertilizer, ZenGardenData.Need.BugSpray, ZenGardenData.Need.Music] else -1
	_need_bubble.show_need(need == ZenGardenData.Need.Water, icon_frame)

# 开心产币的衰减系数：前 5 分钟为 0，5～30 分钟线性升至 1，此后保持 1。
# 系数越大，产币间隔上限越长、金币概率越低；按整分钟计算，与原版一致。
func _production_decay() -> float:
	if has_chocolate():
		return 0.0
	var now := Time.get_unix_time_from_system()
	var minutes := int(float(now - record.last_need_fulfilled_time) / 60.0)
	return clampf(float(minutes - 5) / 25.0, 0.0, 1.0)

# 5 至 30 分钟内线性调整产币间隔上限
func _get_production_interval_max() -> float:
	return lerpf(30.0, 150.0, _production_decay())

# 金币概率由初期的 10% 逐渐下降至开心半小时后的 2%。
func _get_gold_probability() -> float:
	return lerpf(0.10, 0.02, _production_decay())

# 日期判断采用系统本地时区
## 巧克力仅用于已经完成养护的成熟植物，效果期间不能重复喂食。
func can_have_chocolate() -> bool:
	return enabled and is_happy() and not has_chocolate()

func has_chocolate(now: int = -1) -> bool:
	if now < 0:
		now = int(Time.get_unix_time_from_system())
	var elapsed := now - record.last_chocolate_time
	return record.last_chocolate_time > 0 and elapsed >= 0 and elapsed < 300

func begin_chocolate_effect() -> void:
	_production_left = 0.6
	_refresh_chocolate_animation()

func _refresh_chocolate_animation() -> void:
	var active := enabled and has_chocolate()
	if active == _chocolate_visual_active:
		return
	_chocolate_visual_active = active
	var plant := get_parent() as Plant
	if active:
		plant.set_animation_timescale_modifier(&"garden_chocolate", 2.0)
	else:
		plant.remove_animation_timescale_modifier(&"garden_chocolate")

func _clear_chocolate_animation() -> void:
	_chocolate_visual_active = false
	var plant := get_parent() as Plant
	if is_instance_valid(plant):
		plant.remove_animation_timescale_modifier(&"garden_chocolate")

## 搬运重新挂接后重建随离树清理的花园效果。
func rebuild_visuals() -> void:
	_create_need_bubble()
	_create_happy_sparks()
	_refresh_chocolate_animation()
