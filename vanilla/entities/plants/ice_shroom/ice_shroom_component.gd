class_name IceShroomComponent extends Component
## 寒冰菇爆炸功能的组件

## 种下或唤醒后，到引爆的时间(秒)
var fuse_duration := 1.0

## 冻结命中的伤害；绕过前置盾牌，头盔仍可承伤。
var damage := 20

var fuse_time_left := 1.0

var started := false

var triggered := false

var rng := RandomNumberGenerator.new()

func _ready() -> void:
    if not (get_parent() as Entity).is_restoring:
        rng.seed = randi()

func _process(delta: float) -> void:
    var ice_shroom := get_parent() as IceShroom
    if not enabled or not ice_shroom.placed or triggered:
        return
    if not started:
        if ice_shroom.is_sleeping:
            return
        started = true
        fuse_time_left = fuse_duration
    fuse_time_left = maxf(fuse_time_left - delta, 0.0)
    if fuse_time_left <= 0.0:
        _trigger()

func initialize(data: Dictionary) -> void:
    fuse_duration = data.get("fuse_duration", fuse_duration)
    damage = data.get("damage", damage)
    fuse_time_left = fuse_duration

func save() -> Dictionary:
    return {
        "damage": damage,
        "fuse_duration": fuse_duration, 
        "fuse_time_left": fuse_time_left,
        "started": started, 
        "rng_seed": rng.seed, 
        "rng_state": rng.state
    }

func restore(data: Dictionary) -> void:
    damage = data.get("damage", damage)
    fuse_duration = data.get("fuse_duration", fuse_duration)
    fuse_time_left = data.get("fuse_time_left", fuse_time_left)
    started = data.get("started", started)
    rng.seed = data.get("rng_seed", 0)
    rng.state = data.get("rng_state", rng.state)

func _trigger() -> void:
    var board := (get_parent() as Entity).context as Board
    triggered = true
    var ice_shroom := get_parent() as IceShroom
    for entity in board.get_entities(&"board_object"):
        if entity is ZombossBall and (entity as ZombossBall).type == ZombossBall.Type.Fire:
            (Component.require_comp(entity, ZombossBallMovementComponent) as ZombossBallMovementComponent).destroy()
    for target in board.get_characters():
        if target.faction == ice_shroom.faction:
            continue
        if not GameplayQuery.is_alive(target):
            continue
        var statuses_comp := Component.get_comp(target, StatusComponent) as StatusComponent
        if statuses_comp == null:
            continue
        var already_cold := statuses_comp.has_status(&"vanilla:chilled") or statuses_comp.has_status(&"vanilla:frozen")
        var chilled := {"source": ice_shroom, "duration": 20.0}
        statuses_comp.apply_status(&"vanilla:chilled", chilled)
        var target_position_comp := Component.require_comp(target, Position3DComponent) as Position3DComponent
        
        var freeze_time: float
        if board.is_in_water(target_position_comp.position_3d):
            freeze_time = 3.0
        elif already_cold:
            freeze_time = rng.randf_range(3.0, 4.0) 
        else:
            freeze_time = rng.randf_range(4.0, 6.0)
            
        var frozen := {"source": ice_shroom, "duration": freeze_time}
        if statuses_comp.apply_status(&"vanilla:frozen", frozen).get("applied", false):
            var health_comp := Component.require_comp(target, HealthComponent) as HealthComponent
            health_comp.take_damage(damage, {
                "source": ice_shroom,
                "damage_type": &"freeze",
                "armor_mode": &"bypass_front_shield",
            })
        
    _spawn_effect(ice_shroom)
    board.camera.flash_screen(0.3,
        Color(0.5, 1.0, 1.0, 0.5), Color(0.5, 1.0, 1.0, 0.0))
    Global.audio_manager.play_sfx(&"frozen")
    board.remove_plant_entity(ice_shroom)
    ice_shroom.queue_free()

func _spawn_effect(ice_shroom: IceShroom) -> void:
    var board := (get_parent() as Entity).context as Board
    var effect := Global.entity_registry.create(&"ice_trap") as IceTrap
    board.add_effect(effect, ice_shroom.global_position)
