@abstract class_name PlantingRequirementComponent extends Component
## 随植物装配并保留至实体销毁。种植查询读取棋盘和占格，可填写替换目标、定位目标和承载物要求。
## 查询期间不能改变棋盘、实体、经济或随机数。

@abstract func evaluate(board: Board, plan: PlantingPlan) -> StringName
