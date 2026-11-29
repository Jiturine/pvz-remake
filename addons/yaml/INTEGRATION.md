# 图鉴 YAML 依赖

来源：https://github.com/fimbul-works/godot-yaml ，版本 v2.2.1，MIT。
发行包 SHA256：16fcc0fbf1c5204c4ae9011de33ce7e499dcc21bf8bfcf99cf0192d9ea2f846d。

只集成运行时 GDExtension、各平台二进制、扩展初始化必需的 schema 和许可证；不启用编辑器插件，不接管资源加载器。图鉴通过 FileAccess 读取 YAML，再由 Catalog 校验。

支持 Windows/Linux x86_64、macOS、Android arm64/x86_64；本发行包不含 Web/iOS 库，导出这些平台前需要另行解决解析器依赖。运行时不依赖 Python 或外部命令。

图鉴禁止标签、锚点、别名和指令，并禁止 YAML 解析器直接加载 Resource。条目中的场景和图片路径仍交给现有 ModSource 路径校验，不能通过 !Resource 绕过。
