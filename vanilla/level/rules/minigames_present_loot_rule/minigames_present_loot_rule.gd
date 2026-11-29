class_name MinigamesPresentLootRule extends ZombieLootRule
## 一周目用一次模式解锁礼盒替代普通掉落

signal present_dropped(present: ModeUnlockPresent)

var mode_id: StringName = &"minigames"

var _present_id := 0
var _announced_present: WeakRef

func start() -> void:
	super.start()
	_restore_present_binding()

func save() -> Dictionary:
	var data := super.save()
	data["present_id"] = _present_id
	return data
	
func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	if battle == null:
		return errors
	var waves := battle.get_rule(&"vanilla:waves") as WaveRule
	if waves == null:
		errors.append("缺少波次规则。")
	return errors
func restore(data: Dictionary) -> void:
	super.restore(data)
	_present_id = data.get("present_id", 0)

func _drop_loot(zombie: Zombie, health_comp: HealthComponent) -> void:
	var waves := level.get_rule(&"vanilla:waves") as WaveRule
	var profile := Global.game.player_manager.current_profile
	if not _can_drop_present(profile, waves.current_wave):
		super._drop_loot(zombie, health_comp)
		return
	var present := Global.entity_registry.create(&"mode_unlock_present", &"classic") as ModeUnlockPresent
	if present == null:
		super._drop_loot(zombie, health_comp)
		return
	_present_id = present.ensure_persistent_id()
	level.board.add_entity(present)
	(Component.require_comp(present, ModeUnlockPresentMovementComponent) as ModeUnlockPresentMovementComponent).create_from_drop(
		zombie.global_position + Vector2(-20.0, -45.0)
	)
	_announce_present(present)
	Global.audio_manager.play_sfx(&"diamond")

func _can_drop_present(profile: PlayerProfile, current_wave: int) -> bool:
	return profile.is_first_adventure() and _present_id == 0 and not profile.unlocks.has(mode_id) and current_wave > 5

func _restore_present_binding() -> void:
	if _present_id == 0:
		return
	for entity in level.board.get_all_entities():
		if entity is ModeUnlockPresent and not entity.is_queued_for_deletion() and entity.persistent_id == _present_id and not entity.is_picked_up:
			_announce_present(entity)
			return

func _announce_present(present: ModeUnlockPresent) -> void:
	if _announced_present != null and _announced_present.get_ref() == present:
		return
	_announced_present = weakref(present)
	present_dropped.emit(present)
