@tool
extends EditorPlugin

var mod_tool_store
var tools_dock
var tools_panel
var context_menu_file_system

func _enter_tree() -> void:
	mod_tool_store = preload("res://addons/mod_tool/global/store.gd").new() as ModToolStore
	mod_tool_store.name = "ModToolStore"
	get_tree().root.call_deferred("add_child", mod_tool_store, true)

	tools_dock = EditorDock.new()
	tools_dock.title = "Mod Tools"
	tools_dock.dock_icon = _get_plugin_icon()
	tools_dock.default_slot = EditorDock.DOCK_SLOT_MAIN_SCREEN
	var tools_panel = preload("res://addons/mod_tool/interface/panel/tools_panel.tscn").instantiate() as ModToolsPanel
	tools_panel.mod_tool_store = mod_tool_store
	tools_panel.editor_plugin = self
	tools_dock.add_child(tools_panel)
	add_dock(tools_dock)

	connect_to_script_editor()

	context_menu_file_system = preload("res://addons/mod_tool/interface/file_system/file_system_context_actions.gd").new(mod_tool_store)
	add_context_menu_plugin(EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM, context_menu_file_system)


func _exit_tree() -> void:
	if mod_tool_store:
		mod_tool_store.queue_free()

	if tools_panel:
		tools_panel.free()

	if context_menu_file_system:
		remove_context_menu_plugin(context_menu_file_system)
		context_menu_file_system = null


func _make_visible(visible):
	if tools_panel:
		tools_panel.visible = visible


func _has_main_screen():
	return true


func _get_plugin_name():
	return "Mod Tool"


func _get_plugin_icon():
	return EditorInterface.get_base_control().get_theme_icon(&"Tools", &"EditorIcons")


func connect_to_script_editor() -> void:
	EditorInterface.get_script_editor().editor_script_changed.connect(ModToolUtils.reload_script.bind(mod_tool_store))
