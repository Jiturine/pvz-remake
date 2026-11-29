class_name TextSerializer extends RefCounted
## 按扩展名读取 JSON/YAML 数据文件，不缓存；失败时报告错误并返回 null。

static func load_file(path: String) -> Variant:
	var extension := path.get_extension().to_lower()
	if extension not in ["json", "yaml", "yml"]:
		push_error("TextSerializer：不支持的文件格式 %s" % path)
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("TextSerializer：无法打开文件 %s" % path)
		return null
	var text := file.get_as_text()
	if extension == "json":
		var json := JSON.new()
		if json.parse(text) != OK:
			push_error("TextSerializer：%s 第 %d 行解析失败：%s" % [
				path, json.get_error_line(), json.get_error_message(),
			])
			return null
		return json.data

	# 只展开行首缩进的 Tab，不改动正文、引号或块文本中的其余内容。
	var lines := text.split("\n")
	for index in lines.size():
		var line := lines[index]
		var indent_end := 0
		while indent_end < line.length() and line[indent_end] in [" ", "\t"]:
			indent_end += 1
		lines[index] = line.left(indent_end).replace("\t", "    ") + line.substr(indent_end)
	text = "\n".join(lines)

	var security := YAML.create_security()
	security.block_type(&"Resource")
	var result := YAML.parse(text, security)
	if result.has_error():
		push_error("TextSerializer：%s 解析失败：%s" % [path, result.get_error()])
		return null
	return result.get_data()
