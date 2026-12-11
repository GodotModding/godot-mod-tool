@tool
extends Window


signal mod_dir_created(mod_dir_name: String)

var creating_mod := false

const DIR_NAME_DEFAULT_TEMPLATE = "default"
const DIR_NAME_MINIMAL_TEMPLATE = "minimal"

@onready var mod_tool_store: ModToolStore = get_node_or_null("/root/ModToolStore")
@onready var mod_namespace: ModToolInterfaceInputString = $"%Namespace"
@onready var mod_name: ModToolInterfaceInputString = $"%ModName"
@onready var mod_id: ModToolInterfaceInputString = $"%ModId"
@onready var mod_template: ModToolInterfaceInputOptions = $"%ModTemplate"


func _ready() -> void:
	mod_namespace.show_error_if_not(false)
	mod_name.show_error_if_not(false)
	mod_id.show_error_if_not(false)


func add_mod(new_mod_id: String) -> bool:
	# Keep the currently connected mod until the new one has been saved.
	if not mod_tool_store.manifest_data.is_mod_id_valid(new_mod_id, new_mod_id, "", true):
		ModToolUtils.output_error('Invalid name or namespace: "%s". You may only use letters, numbers, underscores and at least 3 characters for each.' % new_mod_id)
		return false

	var new_mod_path := "res://mods-unpacked/".path_join(new_mod_id)
	if _ModLoaderFile.dir_exists(new_mod_path):
		ModToolUtils.output_error("Mod directory at %s already exists." % new_mod_path)
		return false
	if not ModToolUtils.make_dir_recursive(new_mod_path):
		return false

	var template_dir := mod_tool_store.path_current_template_dir
	var template_paths := ModToolUtils.get_flat_view_dict(template_dir, "", [], false, true)
	for path in template_paths:
		var template_local_path := path.trim_prefix(template_dir) as String
		if _ModLoaderFile.file_exists(path):
			ModToolUtils.file_copy(path, new_mod_path.path_join(template_local_path))
		else:
			ModToolUtils.make_dir_recursive(new_mod_path.path_join(template_local_path))

	var manifest_path := new_mod_path.path_join("manifest.json")
	var manifest := _ModLoaderFile.get_json_as_dict(manifest_path)
	if manifest.is_empty():
		ModToolUtils.output_error("Could not load the template manifest at %s." % manifest_path)
		return false

	var id_parts := new_mod_id.split("-")
	manifest.namespace = id_parts[0]
	manifest.name = id_parts[1]
	if not ModToolUtils.save_to_manifest_json(ModManifest.new(manifest, new_mod_path), manifest_path):
		return false

	mod_tool_store.editor_file_system.scan()
	await mod_tool_store.editor_file_system.filesystem_changed

	var script_path := new_mod_path.path_join("mod_main.gd")
	var mod_main_script := load(script_path) as GDScript
	if not mod_main_script:
		ModToolUtils.output_error("Could not load the template script at %s." % script_path)
		return false

	mod_main_script.source_code = mod_main_script.source_code.replace('"AuthorName-ModName', '"%s' % new_mod_id)
	mod_main_script.source_code = mod_main_script.source_code.replace('/AuthorName-ModName', '/%s' % new_mod_id)
	if ResourceSaver.save(mod_main_script, script_path) != OK:
		ModToolUtils.output_error("Could not save the new mod script at %s." % script_path)
		return false

	EditorInterface.get_file_system_dock().navigate_to_path(script_path)
	EditorInterface.edit_script(mod_main_script)
	EditorInterface.set_main_screen_editor("Script")
	ModToolUtils.output_info("Added base mod files to " + new_mod_path)
	return true

func clear_mod_id_input() -> void:
	mod_id.input_text = ""


func get_template_options() -> Array[String]:
	var mod_template_options: Array[String] = []

	var template_dirs := _ModLoaderPath.get_dir_paths_in_dir(mod_tool_store.PATH_TEMPLATES_DIR)

	# Add the default templates
	mod_template_options.push_back(DIR_NAME_DEFAULT_TEMPLATE)
	mod_template_options.push_back(DIR_NAME_MINIMAL_TEMPLATE)

	for template_dir in template_dirs:
		var template_dir_name: String = template_dir.split("/")[-1]

		# Skip if its one of the default templates
		if (
			template_dir_name == DIR_NAME_DEFAULT_TEMPLATE or
			template_dir_name == DIR_NAME_MINIMAL_TEMPLATE
		):
			continue

		# Add all the custom templates
		mod_template_options.push_back(template_dir_name)

	return mod_template_options


func _on_Namespace_value_changed(new_value: String, input_node: ModToolInterfaceInputString) -> void:
	input_node.validate(mod_tool_store.manifest_data.is_name_or_namespace_valid(new_value, true))
	mod_id.input_text = "%s-%s" % [mod_namespace.get_input_value(), mod_name.get_input_value()]


func _on_ModName_value_changed(new_value: String, input_node: ModToolInterfaceInputString) -> void:
	input_node.validate(mod_tool_store.manifest_data.is_name_or_namespace_valid(new_value, true))
	mod_id.input_text = "%s-%s" % [mod_namespace.get_input_value(), mod_name.get_input_value()]


func _on_ModId_value_changed(new_value: String, input_node: ModToolInterfaceInputString) -> void:
	input_node.validate(mod_tool_store.manifest_data.is_mod_id_valid(new_value, new_value, "", true))


func _on_btn_create_mod_pressed() -> void:
	if creating_mod:
		return

	creating_mod = true
	var new_mod_id := mod_id.get_input_value()
	var success := await add_mod(new_mod_id)
	creating_mod = false
	if success:
		mod_dir_created.emit(new_mod_id)


func _on_CreateMod_about_to_show() -> void:
	# Reset Inputs
	mod_namespace.input_text = ""
	mod_name.input_text = ""
	# Reset Template
	mod_tool_store.path_current_template_dir = mod_tool_store.PATH_TEMPLATES_DIR + "default"

	# Get all Template options
	mod_template.input_options = get_template_options()


func _on_ModTemplate_value_changed(new_value: String, input_node: ModToolInterfaceInputOptions) -> void:
	mod_tool_store.path_current_template_dir = mod_tool_store.PATH_TEMPLATES_DIR + new_value


func _on_close_requested() -> void:
	hide()
