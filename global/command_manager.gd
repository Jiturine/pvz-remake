class_name CommandManager extends RefCounted
## 命令管理器

## 一条命令的定义
class CommandDefinition:
	## 作用范围的唯一标识符
	var scope: StringName
	## 命令执行的回调
	var callback: Callable
	## 命令补全的提供者，返回一个候选词列表
	var completion_provider: Callable
	## 命令的描述
	var description: String
	## 命令的用法展示
	var usage: String
	## 接收一个值的选项
	var value_options: Array[StringName]
	## 不接收值选项
	var flags: Array[StringName]

var _commands: Dictionary[StringName, CommandDefinition] = {}

func initialize() -> void:
	for builtin_name in ["help", "clear"]:
		if LimboConsole.has_command(builtin_name):
			LimboConsole.unregister_command(builtin_name)
	LimboConsole.set_external_autocomplete_provider(_get_console_completion_lines)
	register_command(
		&"global", &"help", _help_command,
		"显示命令列表或命令帮助", "help [command]", _complete_help,
	)
	register_command(&"global", &"clear", _clear_command, "清空屏幕消息", "clear")


## 注册命令。回调接收 `(positional: Array, options: Dictionary)`。
## 单值选项消费一个参数，复合值由业务回调按逗号拆分。
## 例如 --grid 4,2 和 --grid=4,2 等价。
func register_command(
	scope: StringName,
	command_name: StringName,
	callback: Callable,
	description: String,
	usage: String,
	completion_provider: Callable = Callable(),
	value_options: Array[StringName] = [],
	flags: Array[StringName] = [],
) -> void:
	if _commands.has(command_name) and LimboConsole.has_command(str(command_name)):
		LimboConsole.unregister_command(str(command_name))
	var definition := CommandDefinition.new()
	definition.scope = scope
	definition.callback = callback
	definition.completion_provider = completion_provider
	definition.description = description
	definition.usage = usage
	definition.value_options = value_options.duplicate()
	definition.flags = flags.duplicate()
	_commands[command_name] = definition
	LimboConsole.register_command(
		_execute_from_console.bind(command_name),
		str(command_name),
		description,
	)


## 返回光标所在 token 的替换范围和完整候选 token。
func get_completions(source: String, caret_column: int) -> Dictionary:
	var caret := clampi(caret_column, 0, source.length())
	var word_start := caret
	while word_start > 0 and not _is_token_separator(source[word_start - 1]):
		word_start -= 1
	var word_end := caret
	while word_end < source.length() and not _is_token_separator(source[word_end]):
		word_end += 1
	var prefix := source.substr(word_start, caret - word_start)
	var candidates: Array[String] = []

	if word_start == 0:
		var command_prefix := prefix
		# LimboConsole 的内建命令仍然可用；命令名补全同时覆盖内建命令、
		# 别名和由本语义层注册的 gameplay 命令。
		for command_name in LimboConsole.get_command_names(true):
			var candidate := str(command_name)
			if candidate.to_lower().begins_with(command_prefix.to_lower()):
				candidates.append(candidate)
	else:
		var tokens := _tokenize(source.left(caret))
		if not tokens.is_empty():
			var definition := _commands.get(StringName(tokens[0].to_lower())) as CommandDefinition
			if definition:
				var token_index := tokens.size() if prefix.is_empty() else tokens.size() - 1
				var context := _build_completion_context(tokens, token_index, definition)
				if prefix.begins_with("--") and not prefix.contains("="):
					for option_name in definition.value_options + definition.flags:
						if option_name not in context.used_options:
							candidates.append("--%s" % option_name)
				if definition.completion_provider.is_valid():
					for candidate in definition.completion_provider.call(context):
						if candidate not in candidates:
							candidates.append(candidate)
				var normalized_prefix := prefix.to_lower()
				candidates = candidates.filter(func(candidate: String) -> bool:
					return candidate.to_lower().begins_with(normalized_prefix)
				)

	candidates.sort()
	return {"start": word_start, "end": word_end, "candidates": candidates}


## 把 token 候选转换为整行替换结果。
func _get_console_completion_lines(source: String, caret_column: int) -> Array[String]:
	var completion := get_completions(source, caret_column)
	var result: Array[String] = []
	for candidate in completion.candidates:
		result.append(
			source.substr(0, completion.start)
			+ str(candidate)
			+ source.substr(completion.end)
		)
	return result


func _is_token_separator(character: String) -> bool:
	return character == " " or character == "\t"


## 移除指定 gameplay 作用域注册的全部命令，并同步移除 LimboConsole 入口。
func unregister_scope(scope: StringName) -> void:
	for command_name in _commands.keys():
		if _commands[command_name].scope == scope:
			if LimboConsole.has_command(str(command_name)):
				LimboConsole.unregister_command(str(command_name))
			_commands.erase(command_name)


func _execute_from_console(raw_arguments: String, command_name: StringName) -> void:
	var source := str(command_name)
	if not raw_arguments.is_empty():
		source += " " + raw_arguments
	submit(source)


## 解析并执行以命令名开头的输入，例如 `garden --stage small`。
func submit(text: String) -> void:
	var source := text.strip_edges()
	if source.is_empty():
		return
	var tokens := _tokenize(source)
	if tokens.is_empty():
		_emit_message("命令中的引号没有闭合", true)
		return
	var command_name := StringName(tokens.pop_front().to_lower())
	if not _commands.has(command_name):
		_emit_message("未知命令：%s。输入 help 查看命令列表。" % command_name, true)
		return
	var definition := _commands[command_name] as CommandDefinition
	var parsed := _parse_arguments(tokens, definition)
	if parsed.has("error"):
		_emit_message(str(parsed.error), true)
		return
	var result: Variant = definition.callback.call(parsed.positional, parsed.options)
	_print_result(result)


func _tokenize(source: String) -> Array[String]:
	var result: Array[String] = []
	var token := ""
	var quote := ""
	var escaped := false
	for character in source:
		if escaped:
			token += character
			escaped = false
		elif character == "\\":
			escaped = true
		elif not quote.is_empty():
			if character == quote:
				quote = ""
			else:
				token += character
		elif character == "\"" or character == "'":
			quote = character
		elif _is_token_separator(character):
			if not token.is_empty():
				result.append(token)
				token = ""
		else:
			token += character
	if escaped:
		token += "\\"
	if not quote.is_empty():
		return []
	if not token.is_empty():
		result.append(token)
	return result


func _parse_arguments(tokens: Array[String], definition: CommandDefinition) -> Dictionary:
	var positional: Array[String] = []
	var options: Dictionary[StringName, Array] = {}
	var options_enabled := true
	var index := 0
	while index < tokens.size():
		var token := tokens[index]
		if options_enabled and token == "--":
			options_enabled = false
		elif options_enabled and token.begins_with("--"):
			var option_text := token.substr(2)
			if option_text.is_empty():
				return {"error": "选项名不能为空"}
			var equals_index := option_text.find("=")
			var option_name := option_text if equals_index < 0 else option_text.left(equals_index)
			var option := StringName(option_name.to_lower())
			if option not in definition.value_options and option not in definition.flags:
				return {"error": "未知选项：--%s" % option}
			if options.has(option):
				return {"error": "选项 --%s 不能重复指定" % option}
			var takes_value := option in definition.value_options
			var values: Array = []
			if equals_index >= 0:
				if not takes_value:
					return {"error": "选项 --%s 不接受值" % option}
				var inline_value := option_text.substr(equals_index + 1)
				if inline_value.is_empty():
					return {"error": "选项 --%s 缺少值" % option}
				# 复合值保留为一个字符串，逗号拆分及格式校验由业务命令负责。
				values.append(inline_value)
			elif takes_value:
				var source_index := index + 1
				if source_index >= tokens.size() or tokens[source_index].begins_with("--"):
					return {"error": "选项 --%s 需要一个值" % option}
				values.append(tokens[source_index])
				index += 1
			options[option] = values
		else:
			positional.append(token)
		index += 1
	return {"positional": positional, "options": options}


## 为补全回调描述当前光标的语义位置，而不是要求回调重新解析整行。
func _build_completion_context(
	tokens: Array[String],
	token_index: int,
	definition: CommandDefinition,
) -> Dictionary:
	var used_options: Array[StringName] = []
	var positional_index := 0
	var active_option := StringName()
	var option_value_index := -1
	var options_enabled := true
	var pending_option := StringName()
	var pending_values := 0
	var pending_arity := 0
	for index in range(1, token_index):
		var token := tokens[index]
		if options_enabled and token == "--":
			options_enabled = false
			pending_option = StringName()
			continue
		if options_enabled and token.begins_with("--"):
			var option_text := token.substr(2)
			var equals_index := option_text.find("=")
			var option := StringName(
				(option_text if equals_index < 0 else option_text.left(equals_index)).to_lower()
			)
			if option in definition.value_options or option in definition.flags:
				if option not in used_options:
					used_options.append(option)
				pending_option = option
				pending_arity = 1 if option in definition.value_options else 0
				pending_values = pending_arity if equals_index >= 0 else 0
			continue
		if not pending_option.is_empty() and pending_values < pending_arity:
			pending_values += 1
		else:
			pending_option = StringName()
			positional_index += 1

	var current := tokens[token_index] if token_index < tokens.size() else ""
	if not pending_option.is_empty() and pending_values < pending_arity:
		active_option = pending_option
		option_value_index = pending_values
	elif str(current).begins_with("--") and str(current).contains("="):
		active_option = StringName(str(current).substr(2).get_slice("=", 0).to_lower())
		option_value_index = 0
	return {
		"tokens": tokens,
		"token_index": token_index,
		"current": current,
		"positional_index": positional_index,
		"active_option": active_option,
		"option_value_index": option_value_index,
		"used_options": used_options,
	}


func _print_result(result: Variant) -> void:
	if result == null:
		return
	if result is Dictionary and result.has("error"):
		_emit_message(str(result.error), true)
	elif result is Array:
		for line in result:
			_emit_message(str(line), false)
	else:
		_emit_message(str(result), false)


func _emit_message(text: String, is_error: bool) -> void:
	if is_error:
		LimboConsole.error(text)
	else:
		LimboConsole.info(text)


func _help_command(positional: Array, _options: Dictionary) -> Variant:
	if not positional.is_empty():
		var name := StringName(str(positional[0]).to_lower())
		if not _commands.has(name):
			return {"error": "未知命令：%s" % name}
		var definition := _commands[name]
		return "%s\n%s" % [definition.usage, definition.description]
	var names := _commands.keys()
	names.sort()
	var lines: Array[String] = ["可用命令："]
	for name in names:
		var definition := _commands[name]
		lines.append("%s - %s" % [name, definition.description])
	return lines


func _complete_help(context: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if context.positional_index != 0:
		return result
	for command_name in _commands.keys():
		result.append(str(command_name))
	return result


func _clear_command(_positional: Array, _options: Dictionary) -> Variant:
	LimboConsole.clear_console()
	return null
