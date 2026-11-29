class_name ZombieSpawnDefinition extends Resource
## 僵尸波次抽取和刷新行选择使用的参数

## 僵尸级别（即生成波次时消耗的点数）
@export var cost := 0

## 僵尸权重
@export var weight := 0

## 首次可出现的波数
@export var first_wave := 1

## 是否只能在水路生成
@export var pool_only := false

## 是否能在水路生成
@export var can_spawn_in_pool := false

## 首次可在水路出现的波数
@export var first_pool_wave := 5
