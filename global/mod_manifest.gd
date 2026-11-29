class_name ModManifest extends RefCounted
## 模组信息

## 模组的唯一标识符
var mod_id: StringName

## 模组名
var name: String

## 模组版本
var version: String

## 模组描述
var description: String

## 模组脚本入口的相对路径
var entry: String

## 仅对外部 PCK/ZIP 生效。为 true 时资源包可以覆盖先前已存在的 res:// 路径。
var replace_files: bool = false

## 模组加载类型
enum Kind {
	Builtin,         ## 内置的模组
	DevelopmentDir,  ## 开发环境目录下的模组
	ResourcePack,    ## 用于发布版的外部资源包
}
var kind: Kind

## 模组在操作系统上的真实文件路径
var install_path: String

## 模组自己的资源在资源系统中的根目录
var resource_root: String

## 将 Mod 清单中的相对路径安全地限制在本提供者的资源根目录内。
## 返回空字符串表示路径无效；不接受 res://、user://、磁盘绝对路径或 ..。
func resolve_resource(relative_path: String) -> String:
	var normalized := relative_path.replace("\\", "/").strip_edges()
	if normalized.is_empty() or normalized.begins_with("/") or normalized.contains(":"):
		return ""
	for segment in normalized.split("/", true):
		if segment.is_empty() or segment == "." or segment == "..":
			return ""

	var resolved := resource_root.path_join(normalized).simplify_path()
	var root_prefix := resource_root.trim_suffix("/") + "/"
	if not resolved.begins_with(root_prefix):
		return ""
	return resolved
