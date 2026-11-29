class_name Mod extends RefCounted
## 模组运行时基类，仅在启用时实例化。

var manifest: ModManifest


func resolve_resource(relative_path: String) -> String:
	return manifest.resolve_resource(relative_path)


func activate() -> void:
	pass


func deactivate() -> void:
	pass
