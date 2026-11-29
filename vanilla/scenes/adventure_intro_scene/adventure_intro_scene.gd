class_name AdventureIntroScene extends Control
## 新档开场的独立演出；完成信号由调用方决定后续流程。

signal finished(completed: bool)

@export var board_scene: PackedScene
@export var black_overlay: ColorRect
@export var fade: ColorRect
@export var logo_band: ColorRect
@export var logo: Control
@export var flash: ColorRect
@export var wave_sound: AudioStreamPlayer
@export var siren_sound: AudioStreamPlayer

const LOGO_START := 0.35
const BATTLE_REVEAL := 0.75
const FADE_START := 5.75
const FADE_END := 6.75
const DURATION := 8.75
const PLANTS := [
	["threepeater", 0, 1], ["lilypad", 0, 2], ["peashooter", 0, 2],
	["lilypad", 0, 3], ["peashooter", 0, 3], ["sunflower", 0, 4],
	["threepeater", 1, 0], ["sunflower", 1, 1], ["lilypad", 1, 2],
	["sunflower", 1, 2], ["threepeater", 1, 4], ["threepeater", 1, 5],
	["sunflower", 2, 0], ["peashooter", 2, 1], ["lilypad", 2, 3],
	["peashooter", 2, 3], ["sunflower", 2, 4], ["sunflower", 2, 5],
	["torchwood", 3, 0], ["threepeater", 3, 4], ["lilypad", 4, 2],
	["torchwood", 4, 2], ["torchwood", 5, 1], ["torchwood", 5, 4],
	["torchwood", 5, 5], ["spikeweed", 6, 0], ["spikeweed", 6, 4],
	["spikeweed", 7, 1],
]
const ZOMBIES := [
	["normal_zombie", 460, 0], ["football_zombie", 680, 0],
	["conehead_zombie", 730, 0], ["normal_zombie", 810, 0],
	["conehead_zombie", 670, 1], ["normal_zombie", 740, 1],
	["normal_zombie", 880, 1], ["normal_zombie", 500, 2],
	["conehead_zombie", 680, 2], ["buckethead_zombie", 604, 3],
	["snorkel_zombie", 880, 3], ["normal_zombie", 600, 4],
	["buckethead_zombie", 690, 4], ["normal_zombie", 780, 4],
	["catapult_zombie", 730, 5], ["normal_zombie", 590, 5],
]

var _elapsed := 0.0
var _completed := false
var _sfx_bus := -1
var _sfx_was_muted := false
var board: BackyardDay

func _ready() -> void:
	set_process(false)
	_initialize.call_deferred()

func _initialize() -> void:
	board = board_scene.instantiate() as BackyardDay
	add_child(board)
	_sfx_bus = AudioServer.get_bus_index(&"SFX")
	_sfx_was_muted = AudioServer.is_bus_mute(_sfx_bus)
	# 演出战场静音，两个演出音效使用场景自己的播放节点。
	for sound in [wave_sound, siren_sound]:
		sound.volume_db = AudioServer.get_bus_volume_db(_sfx_bus)
		if _sfx_was_muted:
			sound.volume_linear = 0.0
	AudioServer.set_bus_mute(_sfx_bus, true)
	Global.game.main_music_playback.select_bgm(&"watery_graves")
	_build_board()
	_update_visuals()
	set_process(true)

func _process(delta: float) -> void:
	if _completed:
		return
	var previous := _elapsed
	_elapsed = minf(_elapsed + delta, DURATION)
	if previous < BATTLE_REVEAL and _elapsed >= BATTLE_REVEAL:
		wave_sound.play()
	if previous < FADE_START - 0.2 and _elapsed >= FADE_START - 0.2:
		siren_sound.play()
	_update_visuals()
	if _elapsed >= DURATION:
		_completed = true
		board.process_mode = Node.PROCESS_MODE_DISABLED
		_restore_audio()
		finished.emit(true)

func _exit_tree() -> void:
	_restore_audio()
	if not _completed:
		finished.emit(false)

func _build_board() -> void:
	for item in PLANTS:
		var plant := Global.entity_registry.create(StringName(item[0]), &"classic") as Plant
		var coord := Vector2i(item[1], item[2])
		var position_comp := Component.require_comp(plant, Position3DComponent) as Position3DComponent
		position_comp.position_3d = board.coord_grid_to_3d(coord.x, coord.y)
		var support := board.get_plant(coord, &"bottom")
		if support != null:
			position_comp.position_3d.z = (Component.require_comp(support, PlantSupportComponent) as PlantSupportComponent).get_surface_height()
		position_comp.shadow_surface_z = position_comp.position_3d.z
		var occupancy := Component.require_comp(plant, GridOccupancyComponent) as GridOccupancyComponent
		occupancy.set_cells(occupancy.cells_at(coord))
		# 演出不生成可收集阳光，也不创建玩家操作界面。
		var producer := Component.get_comp(plant, SunProduceComponent) as SunProduceComponent
		if producer != null:
			producer.disable()
		board.add_entity(plant)
		plant.place()
	for item in ZOMBIES:
		var point := board.coord_grid_to_3d(0, int(item[2]))
		# 原版左侧80px网格边界、40px身体原点偏移，换算成格坐标。
		point.x = (float(item[1]) - 40.0) / 80.0
		ZombieSpawner.spawn(board, StringName(item[0]), point)

func _update_visuals() -> void:
	board.camera.position.x = lerpf(-100.0, 100.0, _fraction(BATTLE_REVEAL, FADE_END))
	black_overlay.color.a = 1.0 if _elapsed < BATTLE_REVEAL else 0.0
	fade.color.a = _fraction(FADE_START, FADE_END)
	if _elapsed >= FADE_END:
		board.process_mode = Node.PROCESS_MODE_DISABLED
	logo.visible = _elapsed >= LOGO_START and _elapsed < FADE_END
	logo_band.visible = logo.visible
	var progress := _fraction(LOGO_START, BATTLE_REVEAL)
	logo.scale = Vector2.ONE * lerpf(5.0, 1.0, 1.0 - pow(1.0 - progress, 2.0))
	flash.color.a = 1.0 - _fraction(BATTLE_REVEAL, BATTLE_REVEAL + 0.2) if _elapsed >= BATTLE_REVEAL else 0.0
	if _elapsed >= FADE_START:
		Global.audio_manager.bgm_player.volume_linear = 1.0 - _fraction(FADE_START, DURATION - 0.5)

func _fraction(begin: float, end: float) -> float:
	return clampf((_elapsed - begin) / (end - begin), 0.0, 1.0)

func _restore_audio() -> void:
	if _sfx_bus >= 0:
		AudioServer.set_bus_mute(_sfx_bus, _sfx_was_muted)
		_sfx_bus = -1
	Global.audio_manager.bgm_player.volume_linear = 1.0
