class_name GardenChocolateLoot extends GardenLoot
## 巧克力只增加库存，领取后直接淡出。

func _grant_reward() -> Callable:
	return GardenLootRewards.grant_chocolate()
