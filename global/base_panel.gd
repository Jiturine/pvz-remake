@abstract class_name BasePanel extends CanvasLayer
## UIManager 管理的面板基类；面板提出关闭请求，管理器负责注销和释放。

signal close_requested

## 在加入场景树前接收初始化数据。
func setup(_data: Dictionary) -> void:
	pass

func request_close() -> void:
	close_requested.emit()
