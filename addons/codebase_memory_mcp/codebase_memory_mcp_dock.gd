@tool
extends VBoxContainer

const CBM_BINARY_NAME := "codebase-memory-mcp"
const CBM_BINARY_NAME_WIN := "codebase-memory-mcp.exe"
const SAVED_QUERIES_PATH := "user://codebase_memory_mcp/saved_queries.json"
const VISUALIZER_PORT := 9749
var _vis_url: String = ""

enum MenuId {
	INDEX_REPO,
	REINDEX_REPO,
	ARCHITECTURE,
	ADR_LIST,
	DETECT_CHANGES,
	TRACE_PATH,
	DEAD_CODE,
	QUERY_GRAPH,
	SEMANTIC_SEARCH,
	BM25_SEARCH,
	STRUCTURAL_SEARCH,
	CODE_SEARCH,
	SEARCH_GRAPH,
	GET_GRAPH_SCHEMA,
	GET_CODE_SNIPPET,
	MANAGE_ADR,
	INGEST_TRACES,
	LAUNCH_VISUALIZER,
	SAVED_QUERY_BASE,
	MANAGE_SAVED,
}

var _binary_path: String = ""
var _indexing := false
var _vis_pid := -1
var _saved_queries: Array[Dictionary] = []

@onready var status_label: Label = %StatusLabel
@onready var locate_btn: Button = %LocateBtn
@onready var file_dialog: FileDialog = %FileDialog
@onready var menu_btn: MenuButton = %MenuBtn
@onready var action_bar: HBoxContainer = %ActionBar
@onready var query_input: LineEdit = %QueryInput
@onready var query_btn: Button = %QueryBtn
@onready var output_box: RichTextLabel = %OutputBox

func _ready() -> void:
	_vis_url = "http://localhost:%d" % VISUALIZER_PORT
	_detect_binary()
	_build_menus()
	_load_saved_queries()
	_update_saved_queries_menu()

	locate_btn.pressed.connect(_on_locate_pressed)
	file_dialog.file_selected.connect(_on_file_selected)
	file_dialog.canceled.connect(func(): file_dialog.hide())

func _shortcut(key: Key, ctrl := false, shift := false, alt := false) -> Shortcut:
	var s := Shortcut.new()
	var e := InputEventKey.new()
	e.keycode = key
	e.ctrl_pressed = ctrl
	e.shift_pressed = shift
	e.alt_pressed = alt
	s.events = [e]
	return s

func _input(event: InputEvent) -> void:
	if menu_btn.disabled:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.ctrl_pressed and event.shift_pressed:
			match event.keycode:
				Key.KEY_I: _on_menu_id_pressed(MenuId.INDEX_REPO)
				Key.KEY_J: _on_menu_id_pressed(MenuId.REINDEX_REPO)
				Key.KEY_A: _on_menu_id_pressed(MenuId.ARCHITECTURE)
				Key.KEY_R: _on_menu_id_pressed(MenuId.ADR_LIST)
				Key.KEY_D: _on_menu_id_pressed(MenuId.DETECT_CHANGES)
				Key.KEY_C: _on_menu_id_pressed(MenuId.TRACE_PATH)
				Key.KEY_X: _on_menu_id_pressed(MenuId.DEAD_CODE)
				Key.KEY_Q: _on_menu_id_pressed(MenuId.QUERY_GRAPH)
				Key.KEY_S: _on_menu_id_pressed(MenuId.SEMANTIC_SEARCH)
				Key.KEY_F: _on_menu_id_pressed(MenuId.BM25_SEARCH)
				Key.KEY_G: _on_menu_id_pressed(MenuId.STRUCTURAL_SEARCH)
				Key.KEY_E: _on_menu_id_pressed(MenuId.CODE_SEARCH)
				Key.KEY_1: _on_menu_id_pressed(MenuId.SEARCH_GRAPH)
				Key.KEY_5: _on_menu_id_pressed(MenuId.GET_GRAPH_SCHEMA)
				Key.KEY_6: _on_menu_id_pressed(MenuId.GET_CODE_SNIPPET)
				Key.KEY_9: _on_menu_id_pressed(MenuId.MANAGE_ADR)
				Key.KEY_0: _on_menu_id_pressed(MenuId.INGEST_TRACES)
				Key.KEY_V: _on_menu_id_pressed(MenuId.LAUNCH_VISUALIZER)
				Key.KEY_M: _on_menu_id_pressed(MenuId.MANAGE_SAVED)

func _get_selected_text() -> String:
	var script_editor := EditorInterface.get_script_editor()
	if not script_editor:
		return ""
	var current := script_editor.get_current_editor()
	if not current:
		return ""
	if current.has_method("get_selected_text"):
		return current.get_selected_text()
	if current.has_method("get_base_editor"):
		var base := current.get_base_editor()
		if base and base.has_method("get_text_edit"):
			return base.get_text_edit().get_selection_text()
	if current.has_method("get_text_edit"):
		return current.get_text_edit().get_selection_text()
	return ""

func _build_menus() -> void:
	var popup := menu_btn.get_popup()
	popup.clear()
	popup.id_pressed.connect(_on_menu_id_pressed)

	popup.add_icon_item(get_theme_icon("Play", "EditorIcons"), "Index Project")
	popup.set_item_id(-1, MenuId.INDEX_REPO)
	popup.set_item_shortcut(-1, _shortcut(Key.KEY_I, true, true))
	popup.add_icon_item(get_theme_icon("Reload", "EditorIcons"), "Re-Index Project")
	popup.set_item_id(-1, MenuId.REINDEX_REPO)
	popup.set_item_shortcut(-1, _shortcut(Key.KEY_J, true, true))
	popup.add_separator()

	var query_menu := PopupMenu.new()
	query_menu.name = "Querying"
	query_menu.id_pressed.connect(_on_menu_id_pressed)
	query_menu.add_item("Architecture Overview")
	query_menu.set_item_id(-1, MenuId.ARCHITECTURE)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_A, true, true))
	query_menu.add_item("ADR List")
	query_menu.set_item_id(-1, MenuId.ADR_LIST)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_R, true, true))
	query_menu.add_separator()
	query_menu.add_item("Git Diff Impact Map")
	query_menu.set_item_id(-1, MenuId.DETECT_CHANGES)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_D, true, true))
	query_menu.add_item("Call Graph (trace path)...")
	query_menu.set_item_id(-1, MenuId.TRACE_PATH)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_C, true, true))
	query_menu.add_item("Dead Code Detection")
	query_menu.set_item_id(-1, MenuId.DEAD_CODE)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_X, true, true))
	query_menu.add_separator()
	query_menu.add_item("Cypher Query...")
	query_menu.set_item_id(-1, MenuId.QUERY_GRAPH)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_Q, true, true))
	query_menu.add_separator()
	query_menu.add_item("Semantic Search...")
	query_menu.set_item_id(-1, MenuId.SEMANTIC_SEARCH)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_S, true, true))
	query_menu.add_item("BM25 Full-Text Search...")
	query_menu.set_item_id(-1, MenuId.BM25_SEARCH)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_F, true, true))
	query_menu.add_item("Structural Search (regex)...")
	query_menu.set_item_id(-1, MenuId.STRUCTURAL_SEARCH)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_G, true, true))
	query_menu.add_item("Code Search...")
	query_menu.set_item_id(-1, MenuId.CODE_SEARCH)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_E, true, true))
	query_menu.add_separator()
	query_menu.add_item("search_graph  — generic search")
	query_menu.set_item_id(-1, MenuId.SEARCH_GRAPH)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_1, true, true))
	query_menu.add_item("get_graph_schema  — node/edge schema")
	query_menu.set_item_id(-1, MenuId.GET_GRAPH_SCHEMA)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_5, true, true))
	query_menu.add_item("get_code_snippet  — source by qualified name")
	query_menu.set_item_id(-1, MenuId.GET_CODE_SNIPPET)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_6, true, true))
	query_menu.add_item("manage_adr  — CRUD decisions")
	query_menu.set_item_id(-1, MenuId.MANAGE_ADR)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_9, true, true))
	query_menu.add_item("ingest_traces  — runtime trace ingestion")
	query_menu.set_item_id(-1, MenuId.INGEST_TRACES)
	query_menu.set_item_shortcut(-1, _shortcut(Key.KEY_0, true, true))
	popup.add_child(query_menu)
	popup.add_submenu_item("Querying", "Querying")

	popup.add_separator()
	popup.add_icon_item(get_theme_icon("ExternalLink", "EditorIcons"), "Launch Graph Visualizer")
	popup.set_item_id(-1, MenuId.LAUNCH_VISUALIZER)
	popup.set_item_shortcut(-1, _shortcut(Key.KEY_V, true, true))
	popup.add_separator()

	var saved_menu := PopupMenu.new()
	saved_menu.name = "Saved Queries"
	saved_menu.id_pressed.connect(_on_menu_id_pressed)
	popup.add_child(saved_menu)
	popup.add_submenu_item("Saved Queries", "Saved Queries")

func _on_menu_id_pressed(id: int) -> void:
	match id:
		MenuId.INDEX_REPO, MenuId.REINDEX_REPO:
			_index_repository()
		MenuId.ARCHITECTURE:
			_run_tool("get_architecture", '{"aspects":["all"]}')
		MenuId.ADR_LIST:
			_run_tool("manage_adr", '{"mode":"list"}')
		MenuId.DETECT_CHANGES:
			_run_tool("detect_changes", "{}")
		MenuId.TRACE_PATH:
			_prompt_with_selection("Function name to trace:", func(txt):
				_run_tool("trace_path", '{"function_name":"%s","direction":"both"}' % [txt]))
		MenuId.DEAD_CODE:
			_run_tool("query_graph", '{"query":"MATCH (f:Function) WHERE NOT EXISTS { (f)<-[:CALLS]-() } RETURN f.name AS name, f.file AS file LIMIT 200"}')
		MenuId.QUERY_GRAPH:
			_open_query_creator()
		MenuId.SEMANTIC_SEARCH:
			_prompt_with_selection("Semantic search query:", func(txt):
				_run_tool("search_graph", '{"semantic_query":["%s"]}' % [txt]))
		MenuId.BM25_SEARCH:
			_prompt_with_selection("BM25 full-text search:", func(txt):
				_run_tool("search_graph", '{"query":"%s"}' % [txt]))
		MenuId.STRUCTURAL_SEARCH:
			_prompt_with_selection("Regex name pattern:", func(txt):
				_run_tool("search_graph", '{"name_pattern":"%s","label":"Function"}' % [txt]))
		MenuId.CODE_SEARCH:
			_prompt_with_selection("Code pattern to search:", func(txt):
				_run_tool("search_code", '{"pattern":"%s"}' % [txt]))
		MenuId.SEARCH_GRAPH:
			_prompt_with_selection("search_graph query:", func(txt):
				_run_tool("search_graph", '{"query":"%s"}' % [txt]))
		MenuId.GET_GRAPH_SCHEMA:
			_run_tool("get_graph_schema", "{}")
		MenuId.GET_CODE_SNIPPET:
			_prompt_with_selection("Qualified function name:", func(txt):
				_run_tool("get_code_snippet", '{"qualified_name":"%s"}' % [txt]))
		MenuId.MANAGE_ADR:
			_prompt_with_selection("ADR mode (list/store/get):", func(txt):
				_run_tool("manage_adr", '{"mode":"%s"}' % [txt]))
		MenuId.INGEST_TRACES:
			_prompt_with_selection("Trace file path:", func(txt):
				_run_tool("ingest_traces", '{"traces":[{"file_path":"%s"}]}' % [txt]))
		MenuId.LAUNCH_VISUALIZER:
			_launch_visualizer()
		MenuId.MANAGE_SAVED:
			_show_manage_saved_dialog()
		_:
			if id >= MenuId.SAVED_QUERY_BASE:
				var idx := id - MenuId.SAVED_QUERY_BASE
				if idx >= 0 and idx < _saved_queries.size():
					_execute_saved_query(idx)

func _detect_binary() -> void:
	var name := CBM_BINARY_NAME_WIN if OS.has_feature("windows") else CBM_BINARY_NAME
	var tried: Array[String] = []

	# 1. Try bare name — lets OS resolve via PATH
	var out: Array[String] = []
	var code := OS.execute(name, ["--version"], out, true)
	if code == 0:
		_binary_path = name
		_binary_ready()
		return
	tried.append(name + " (from PATH, exit " + str(code) + ")")

	var locations: Array[String] = []
	if OS.has_feature("windows"):
		var local_appdata := OS.get_environment("LOCALAPPDATA")
		var appdata := OS.get_environment("APPDATA")
		var userprofile := OS.get_environment("USERPROFILE")
		if local_appdata:
			locations.append(local_appdata.path_join("Programs") + "\\" + CBM_BINARY_NAME_WIN)
			locations.append(local_appdata.path_join("Microsoft\\WindowsApps") + "\\" + CBM_BINARY_NAME_WIN)
		if appdata:
			locations.append(appdata + "\\npm\\" + CBM_BINARY_NAME_WIN)
			locations.append(appdata + "\\npm\\node_modules\\codebase-memory-mcp\\bin\\" + CBM_BINARY_NAME_WIN)
		if userprofile:
			locations.append(userprofile + "\\.cargo\\bin\\" + CBM_BINARY_NAME_WIN)
			locations.append(userprofile + "\\scoop\\apps\\codebase-memory-mcp\\current\\" + CBM_BINARY_NAME_WIN)
			locations.append(userprofile + "\\.dotnet\\tools\\" + CBM_BINARY_NAME_WIN)
		locations.append("C:\\ProgramData\\chocolatey\\bin\\" + CBM_BINARY_NAME_WIN)
		locations.append("C:\\Program Files\\codebase-memory-mcp\\" + CBM_BINARY_NAME_WIN)
	else:
		locations.append("/usr/local/bin/" + CBM_BINARY_NAME)
		locations.append("/usr/bin/" + CBM_BINARY_NAME)
		var home := OS.get_environment("HOME")
		if home:
			locations.append(home + "/.local/bin/" + CBM_BINARY_NAME)
			locations.append(home + "/bin/" + CBM_BINARY_NAME)

	for loc in locations:
		out.clear()
		code = OS.execute(loc, ["--version"], out, true)
		if code == 0:
			_binary_path = loc
			_binary_ready()
			return
		tried.append(loc)

	status_label.text = "codebase-memory-mcp not found — click 'Locate Binary' below"
	locate_btn.show()
	menu_btn.disabled = true
	query_btn.disabled = true

func _on_locate_pressed() -> void:
	file_dialog.popup_centered()

func _on_file_selected(path: String) -> void:
	var out: Array[String] = []
	var code := OS.execute(path, ["--version"], out, true)
	if code != 0:
		status_label.text = "Invalid binary (exit %d) — try again" % [code]
		return
	_binary_path = path
	_binary_ready()

func _binary_ready() -> void:
	status_label.text = "Found: " + _binary_path
	locate_btn.hide()
	file_dialog.hide()
	menu_btn.disabled = false
	query_btn.disabled = false

func _run_tool(tool: String, args_json: String) -> void:
	output_box.text = "Running %s..." % tool
	await get_tree().process_frame

	var args := JSON.parse_string(args_json)
	if typeof(args) != TYPE_DICTIONARY:
		args = {}

	var project_path := _project_path()

	if tool == "index_repository":
		args["repo_path"] = project_path
		if not args.has("mode"):
			args["mode"] = "full"
		if not args.has("persistence"):
			args["persistence"] = true
	else:
		if not args.has("project"):
			args["project"] = _project_name(project_path)

	var raw := _mcp_call(tool, args)
	if raw.is_empty():
		output_box.text = "[b]Error:[/b] No response from CLI"
		return

	var json := JSON.new()
	var err := json.parse(raw)
	if err == OK and typeof(json.data) == TYPE_DICTIONARY:
		var result_data = (json.data as Dictionary).get("result", {})
		if typeof(result_data) == TYPE_DICTIONARY:
			var content = (result_data as Dictionary).get("content", [])
			if typeof(content) == TYPE_ARRAY and content.size() > 0:
				var texts: Array[String] = []
				for c in content:
					if typeof(c) == TYPE_DICTIONARY and (c as Dictionary).get("type") == "text":
						texts.append((c as Dictionary).get("text", ""))
				var text := "\n".join(texts)
				if text.length() > 50000:
					text = text.left(50000) + "\n\n... [truncated]"
				output_box.text = text
				return

	output_box.text = raw

func _mcp_call(tool_name: String, arguments: Dictionary) -> String:
	var request := {
		"jsonrpc": "2.0",
		"id": 1,
		"method": "tools/call",
		"params": {
			"name": tool_name,
			"arguments": arguments
		}
	}
	var request_json := JSON.stringify(request)

	var temp_dir := OS.get_environment("TEMP") if OS.has_feature("windows") else "/tmp"
	var temp_file := temp_dir.path_join("cbm_%d.json" % Time.get_ticks_usec())
	var f := FileAccess.open(temp_file, FileAccess.WRITE)
	if not f:
		push_error("Cannot create temp file: " + temp_file)
		return ""
	f.store_string(request_json)
	f.close()

	var output: Array[String] = []
	if OS.has_feature("windows"):
		var ps_cmd := 'Get-Content -LiteralPath "%s" -Raw | & "%s" 2>$null' % [temp_file, _binary_path]
		OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", ps_cmd], output, true)
	else:
		OS.execute("sh", ["-c", 'cat "%s" | "%s" 2>/dev/null' % [temp_file, _binary_path]], output, true)

	DirAccess.remove_absolute(temp_file)

	var raw := "\n".join(output)
	var lines := raw.split("\n")
	var clean: Array[String] = []
	for line in lines:
		if not line.begins_with("CMD.EXE") and not line.begins_with("'"):
			clean.append(line)
	return "\n".join(clean).strip_edges()

func _project_path() -> String:
	var p := ProjectSettings.globalize_path("res://")
	return p.replace("\\", "/").trim_suffix("/")

func _project_name(path: String) -> String:
	var name := path.replace(":/", "-").replace("/", "-").replace("\\", "-").replace(":", "-")
	while name.contains("--"):
		name = name.replace("--", "-")
	name = name.trim_prefix("-").trim_suffix("-")
	return name

func _index_repository() -> void:
	if _indexing:
		return
	_indexing = true
	output_box.text = "Indexing project... this may take a while."
	await get_tree().process_frame
	_run_tool("index_repository", '{"mode":"full","persistence":true}')
	_indexing = false

func _launch_visualizer() -> void:
	if _vis_pid > 0:
		OS.shell_open(_vis_url)
		output_box.text = "Visualizer already running. Opening browser to " + _vis_url
		return

	output_box.text = "Launching graph visualizer on port %d..." % VISUALIZER_PORT
	await get_tree().process_frame

	_vis_pid = OS.execute(_binary_path,
		PackedStringArray(["--ui=true", "--port=" + str(VISUALIZER_PORT)]), [], false)

	if _vis_pid > 0:
		OS.shell_open(_vis_url)
		output_box.text = "[b]Visualizer launched[/b] (PID: %d)\nOpen at [url=%s]%s[/url]" % [_vis_pid, _vis_url, _vis_url]
	else:
		output_box.text = "Failed to launch visualizer."

func _on_query_btn_pressed() -> void:
	var text := query_input.text.strip_edges()
	if text.is_empty():
		text = _get_selected_text().strip_edges()
		if text.is_empty():
			return
	query_input.text = ""
	_prompt_save_or_run(text)

func _prompt_save_or_run(query: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Run or Save Query"
	dialog.dialog_text = "Run this query as Cypher or save it?"
	dialog.ok_button_text = "Run as Cypher"
	var save_btn := dialog.add_button("Save Query")
	var cancel_btn := dialog.add_button("Cancel")
	dialog.canceled.connect(dialog.queue_free)
	save_btn.pressed.connect(func():
		dialog.queue_free()
		_prompt_save_query_name(query))
	dialog.confirmed.connect(func():
		dialog.queue_free()
		_run_tool("query_graph", '{"query":"%s"}' % [query]))
	cancel_btn.pressed.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func _prompt_save_query_name(query: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Save Query"
	var vbox := VBoxContainer.new()
	var label := Label.new()
	label.text = "Name for this query:"
	var line_edit := LineEdit.new()
	line_edit.placeholder_text = "My Query"
	vbox.add_child(label)
	vbox.add_child(line_edit)
	dialog.add_child(vbox)
	dialog.ok_button_text = "Save"
	dialog.confirmed.connect(func():
		var name := line_edit.text.strip_edges()
		if not name.is_empty():
			_save_query(name, "query_graph", '{"query":"%s"}' % [query])
		dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered()
	dialog.size = Vector2i(400, 150)
	line_edit.grab_focus()

func _prompt_with_selection(instruction: String, callback: Callable) -> void:
	var selected := _get_selected_text().strip_edges()
	var dialog := AcceptDialog.new()
	dialog.title = "Input Required"
	var vbox := VBoxContainer.new()
	var label := Label.new()
	label.text = instruction
	var line_edit := LineEdit.new()
	line_edit.placeholder_text = "Type or select a lexeme in the editor..."
	line_edit.text = selected
	if not selected.is_empty():
		line_edit.select(0, -1)
		line_edit.grab_focus()
	vbox.add_child(label)
	vbox.add_child(line_edit)
	dialog.add_child(vbox)
	dialog.confirmed.connect(func():
		var text := line_edit.text.strip_edges()
		if not text.is_empty():
			callback.call(text)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()
	dialog.size = Vector2i(600, 120)
	if selected.is_empty():
		line_edit.grab_focus()

func _open_query_creator() -> void:
	var selected := _get_selected_text().strip_edges()
	var dialog := Window.new()
	dialog.title = "Graph Query Creator"
	dialog.min_size = Vector2i(700, 500)
	dialog.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_SCREEN_WITH_KEYBOARD_FOCUS

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	dialog.add_child(margin)

	var vbox := VBoxContainer.new()
	margin.add_child(vbox)

	var label := Label.new()
	label.text = "Cypher Query:"
	vbox.add_child(label)

	var code_edit := TextEdit.new()
	code_edit.size_flags_vertical = 3
	code_edit.placeholder_text = "MATCH (f:Function)-[:CALLS]->(g) WHERE f.name = 'main' RETURN g.name"
	code_edit.text = selected
	code_edit.line_wrapping_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	vbox.add_child(code_edit)

	var hint := Label.new()
	hint.text = "[b]Hint:[/b] Use [color=#5dade2]Ctrl+Enter[/color] to execute"
	hint.bbcode_enabled = true
	hint.add_theme_font_size_override("font_size", 12)
	vbox.add_child(hint)

	var output_label := Label.new()
	output_label.text = ""
	output_label.add_theme_color_override("font_color", Color(0.4, 0.8, 0.4))
	vbox.add_child(output_label)

	var result_box := RichTextLabel.new()
	result_box.size_flags_vertical = 2
	result_box.bbcode_enabled = true
	result_box.scroll_active = true
	result_box.hide()
	vbox.add_child(result_box)

	var hbox := HBoxContainer.new()
	vbox.add_child(hbox)

	var execute_btn := Button.new()
	execute_btn.text = "Execute"
	execute_btn.add_theme_color_override("font_color", Color(0.2, 0.8, 0.2))
	hbox.add_child(execute_btn)

	var save_btn := Button.new()
	save_btn.text = "Save Query"
	hbox.add_child(save_btn)

	hbox.add_spacer(-1)

	var close_btn := Button.new()
	close_btn.text = "Close"
	hbox.add_child(close_btn)

	var busy := false

	var run_query := func():
		var query := code_edit.text.strip_edges()
		if query.is_empty():
			return
		busy = true
		execute_btn.disabled = true
		output_label.text = "Running..."
		result_box.hide()
		await get_tree().process_frame

		var raw := _mcp_call("query_graph", {
			"query": query,
			"project": _project_name(_project_path())
		})
		busy = false
		execute_btn.disabled = false
		output_label.text = ""

		if raw.is_empty():
			result_box.text = "[b]Error:[/b] No response"
		else:
			var json := JSON.new()
			var err := json.parse(raw)
			if err == OK and json.data is Dictionary:
				var result_data = json.data.get("result", {})
				if typeof(result_data) == TYPE_DICTIONARY:
					var content = result_data.get("content", [])
					if typeof(content) == TYPE_ARRAY and content.size() > 0:
						var texts: Array[String] = []
						for c in content:
							if typeof(c) == TYPE_DICTIONARY and c.get("type") == "text":
								texts.append(c.get("text", ""))
						var text := "\n".join(texts)
						if text.length() > 50000:
							text = text.left(50000) + "\n\n... [truncated]"
						result_box.text = text
					else:
						result_box.text = raw
				else:
					result_box.text = raw
			else:
				result_box.text = raw
		result_box.show()

	execute_btn.pressed.connect(run_query)

	code_edit.gui_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.keycode == Key.KEY_ENTER and event.ctrl_pressed and event.pressed and not event.echo and not busy:
			run_query.call()
	)

	save_btn.pressed.connect(func():
		var name_window := AcceptDialog.new()
		name_window.title = "Save Query"
		name_window.min_size = Vector2i(400, 120)
		name_window.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_SCREEN_WITH_KEYBOARD_FOCUS
		var nvbox := VBoxContainer.new()
		var nlbl := Label.new()
		nlbl.text = "Name for this query:"
		var nedit := LineEdit.new()
		nedit.placeholder_text = "My Query"
		nvbox.add_child(nlbl)
		nvbox.add_child(nedit)
		name_window.add_child(nvbox)
		name_window.ok_button_text = "Save"
		name_window.confirmed.connect(func():
			var name := nedit.text.strip_edges()
			if not name.is_empty():
				_save_query(name, "query_graph", '{"query":"%s"}' % [code_edit.text.strip_edges()])
			name_window.queue_free())
		name_window.canceled.connect(name_window.queue_free)
		add_child(name_window)
		name_window.popup_centered()
		nedit.grab_focus()
	)

	var cleanup := func():
		if not busy:
			dialog.queue_free()

	close_btn.pressed.connect(cleanup)
	dialog.close_requested.connect(cleanup)

	add_child(dialog)
	dialog.popup_centered()
	code_edit.grab_focus()

func _save_query(name: String, tool: String, args: String) -> void:
	for q in _saved_queries:
		if q.name == name:
			q.tool = tool
			q.args = args
			_save_queries_file()
			_update_saved_queries_menu()
			return
	_saved_queries.append({"name": name, "tool": tool, "args": args})
	_save_queries_file()
	_update_saved_queries_menu()

func _execute_saved_query(idx: int) -> void:
	if idx < 0 or idx >= _saved_queries.size():
		return
	var q := _saved_queries[idx]
	_run_tool(q.tool, q.args)

func _load_saved_queries() -> void:
	var path := ProjectSettings.globalize_path(SAVED_QUERIES_PATH)
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		path = SAVED_QUERIES_PATH
		file = FileAccess.open(path, FileAccess.READ)
	if file:
		var json_str := file.get_as_text()
		file.close()
		var json := JSON.new()
		var err := json.parse(json_str)
		if err == OK and json.data is Array:
			_saved_queries = json.data

func _save_queries_file() -> void:
	var path := SAVED_QUERIES_PATH
	var dir := path.get_base_dir()
	var d := DirAccess.open(dir)
	if not d:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.new().stringify(_saved_queries, "  "))
		file.close()

func _update_saved_queries_menu() -> void:
	var popup := menu_btn.get_popup()
	var saved_menu: PopupMenu = null
	for c in popup.get_children():
		if c is PopupMenu and c.name == "Saved Queries":
			saved_menu = c
			break
	if not saved_menu:
		return

	saved_menu.clear()
	if not saved_menu.id_pressed.is_connected(_on_menu_id_pressed):
		saved_menu.id_pressed.connect(_on_menu_id_pressed)

	if _saved_queries.is_empty():
		saved_menu.add_item("(no saved queries)")
		saved_menu.set_item_id(-1, -1)
		saved_menu.set_item_disabled(-1, true)
	else:
		for i in _saved_queries.size():
			var q := _saved_queries[i]
			saved_menu.add_item(q.get("name", "Unnamed"))
			saved_menu.set_item_id(-1, MenuId.SAVED_QUERY_BASE + i)

	saved_menu.add_separator()
	saved_menu.add_item("Manage Saved Queries...")
	saved_menu.set_item_id(-1, MenuId.MANAGE_SAVED)
	saved_menu.set_item_shortcut(-1, _shortcut(Key.KEY_M, true, true))

func _show_manage_saved_dialog() -> void:
	var dialog := Window.new()
	dialog.title = "Manage Saved Queries"
	dialog.min_size = Vector2i(500, 400)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	dialog.add_child(margin)

	var vbox := VBoxContainer.new()
	margin.add_child(vbox)

	var item_list := ItemList.new()
	item_list.size_flags_vertical = 3
	item_list.allow_reselect = false
	vbox.add_child(item_list)

	var hbox := HBoxContainer.new()
	vbox.add_child(hbox)

	var del_btn := Button.new()
	del_btn.text = "Delete Selected"
	hbox.add_child(del_btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	hbox.add_child(close_btn)

	for i in _saved_queries.size():
		var q := _saved_queries[i]
		item_list.add_item(q.get("name", "Unnamed") + "  (" + q.tool + ")")

	del_btn.pressed.connect(func():
		var sel := item_list.get_selected_items()
		if sel.size() > 0:
			var idx := sel[0]
			if idx >= 0 and idx < _saved_queries.size():
				_saved_queries.remove_at(idx)
				_save_queries_file()
				_update_saved_queries_menu()
				item_list.remove_item(idx))

	close_btn.pressed.connect(dialog.queue_free)

	add_child(dialog)
	dialog.popup_centered()

func _on_QueryInput_text_submitted(new_text: String) -> void:
	if not new_text.is_empty():
		_on_query_btn_pressed()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _vis_pid > 0:
		OS.kill(_vis_pid)
