extends RefCounted

var reading: Dictionary = {}
var _process: Dictionary = {}
var _pending := ""
var _retry_at := 0

func poll() -> void:
	if OS.get_name() != "macOS" or DisplayServer.get_name() == "headless":
		return
	if _process.is_empty():
		if Time.get_ticks_msec() < _retry_at:
			return
		_retry_at = Time.get_ticks_msec() + 10000
		var tool := OS.get_executable_path().get_base_dir().path_join("../Helpers/DockBounds").simplify_path()
		if OS.has_feature("editor"):
			tool = ProjectSettings.globalize_path("res://.godot/dockrail-native/DockBounds")
		if not FileAccess.file_exists(tool):
			return
		_process = OS.execute_with_pipe(tool, ["--watch", str(OS.get_process_id())], false)
		if _process.is_empty():
			return
	var pipe: FileAccess = _process.stdio
	_pending += pipe.get_buffer(4096).get_string_from_ascii()
	var newline := _pending.find("\n")
	while newline >= 0:
		var row: Variant = JSON.parse_string(_pending.substr(0, newline))
		_pending = _pending.substr(newline + 1)
		if row is Dictionary and row.has_all(["left", "right", "screen_width", "source"]):
			reading = row
		newline = _pending.find("\n")
	if not OS.is_process_running(_process.pid):
		_process.clear()
		_pending = ""
		reading.clear()

func stop() -> void:
	if not _process.is_empty() and OS.is_process_running(_process.pid):
		OS.kill(_process.pid)
	_process.clear()

