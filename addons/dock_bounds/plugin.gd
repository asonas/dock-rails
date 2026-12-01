@tool
extends EditorPlugin

const HELPER := "res://.godot/dockrail-native/DockBounds"
const SOURCE := "res://macOS/DockBounds.swift"
const BUILD_SCRIPT := "res://addons/dock_bounds/build_helper.sh"

class MacExport extends EditorExportPlugin:
	var helper_available := false
	var build_helper: Callable

	func _get_name() -> String:
		return "DockBounds"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform.get_os_name() == "macOS"

	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		if features.has("macos"):
			helper_available = build_helper.call()

	func _get_export_options_overrides(platform: EditorExportPlatform) -> Dictionary:
		if helper_available and _supports_platform(platform):
			return {"codesign/entitlements/app_sandbox/helper_executables": PackedStringArray([HELPER])}
		return {}

var _exporter: MacExport

func _enter_tree() -> void:
	_exporter = MacExport.new()
	_exporter.build_helper = _ensure_helper
	_exporter.helper_available = _ensure_helper()
	add_export_plugin(_exporter)

func _exit_tree() -> void:
	remove_export_plugin(_exporter)
	_exporter = null

func _build() -> bool:
	# Games also run on hosts without an Apple toolchain, using the layout fallback.
	_exporter.helper_available = _ensure_helper()
	return true

func _ensure_helper() -> bool:
	if OS.get_name() != "macOS":
		return false
	var output: Array = []
	var script := ProjectSettings.globalize_path(BUILD_SCRIPT)
	var target := ProjectSettings.globalize_path(HELPER)
	var source := ProjectSettings.globalize_path(SOURCE)
	if OS.execute("/bin/sh", [script, source, target], output, true) != 0:
		push_warning("DockBounds のビルドを完了できませんでした。Dock の推定位置を使います。\n" + "\n".join(output))
		return false
	return true
