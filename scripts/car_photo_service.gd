extends Node
## Downloads model-specific photographs from Wikimedia Commons through CarAPI.
## Attribution and licence are saved with each cached image.

signal photo_ready(car_id: int, texture: Texture2D, attribution: String, license_name: String)
signal photo_failed(car_id: int, reason: String)

var _queue: Array[Dictionary] = []
var _active := false
var _metadata_request: HTTPRequest
var _image_request: HTTPRequest
var _current: Dictionary = {}
var _cache_dir := "user://car_photos/"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_cache_dir))
	_metadata_request = HTTPRequest.new()
	_image_request = HTTPRequest.new()
	_metadata_request.timeout = 25.0
	_image_request.timeout = 35.0
	add_child(_metadata_request)
	add_child(_image_request)
	_metadata_request.request_completed.connect(_on_metadata_completed)
	_image_request.request_completed.connect(_on_image_completed)

func request_photo(car: Dictionary) -> void:
	var car_id := int(car.get("id", -1))
	if car_id < 0:
		return
	var cached := _load_cached(car_id)
	if not cached.is_empty():
		photo_ready.emit(car_id, cached[0], cached[1], cached[2])
		return
	for queued in _queue:
		if int(queued.get("id", -2)) == car_id:
			return
	if _active and int(_current.get("id", -2)) == car_id:
		return
	_queue.append(car)
	_process_next()

func _process_next() -> void:
	if _active or _queue.is_empty():
		return
	_current = _queue.pop_front()
	_active = true
	var url := str(_current.get("photo_api_url", ""))
	if url.is_empty():
		_fail("No photo source URL")
		return
	var request_error: int = _metadata_request.request(url)
	if request_error != OK:
		_fail("Metadata request could not start: " + str(request_error))

func _on_metadata_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_fail("Photo metadata unavailable (HTTP " + str(response_code) + ")")
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary or not bool(parsed.get("found", false)):
		_fail("No matching freely licensed photo was found")
		return
	var license_name := str(parsed.get("license", ""))
	var author := str(parsed.get("author", ""))
	var attribution := str(parsed.get("attribution", ""))
	var image_url := str(parsed.get("image_url", ""))
	if image_url.is_empty() or image_url.begins_with("http://localhost") or image_url.begins_with("https://localhost"):
		var make := str(_current.get("make", "")).uri_encode()
		var model := str(_current.get("model", "")).uri_encode()
		image_url = "https://carapi.trustcar.info/getImage?make=" + make + "&model=" + model
	if license_name.is_empty():
		_fail("Source did not provide a licence")
		return
	_current["photo_license"] = license_name
	_current["photo_author"] = author
	_current["photo_attribution"] = attribution
	var request_error: int = _image_request.request(image_url)
	if request_error != OK:
		_fail("Image download could not start: " + str(request_error))

func _on_image_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_fail("Image download failed (HTTP " + str(response_code) + ")")
		return
	var image := Image.new()
	var image_error: int = image.load_from_buffer(body)
	if image_error != OK:
		_fail("Downloaded file is not a supported image")
		return
	var texture := ImageTexture.create_from_image(image)
	var car_id := int(_current.get("id", -1))
	var cache_path := _cache_dir + str(car_id) + ".png"
	image.save_png(cache_path)
	var attribution := str(_current.get("photo_attribution", ""))
	var license_name := str(_current.get("photo_license", ""))
	var credit := {
		"car_id": car_id,
		"make": str(_current.get("make", "")),
		"model": str(_current.get("model", "")),
		"attribution": attribution,
		"author": str(_current.get("photo_author", "")),
		"license": license_name,
		"source": "Wikimedia Commons via CarAPI",
		"source_api": str(_current.get("photo_api_url", ""))
	}
	var file := FileAccess.open(_cache_dir + str(car_id) + ".json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(credit, "\t"))
		file.close()
	photo_ready.emit(car_id, texture, attribution, license_name)
	_active = false
	_schedule_next()

func _load_cached(car_id: int) -> Array:
	var image_path := _cache_dir + str(car_id) + ".png"
	var credit_path := _cache_dir + str(car_id) + ".json"
	if not FileAccess.file_exists(image_path) or not FileAccess.file_exists(credit_path):
		return []
	var image := Image.new()
	if image.load(image_path) != OK:
		return []
	var credit_file := FileAccess.open(credit_path, FileAccess.READ)
	if not credit_file:
		return []
	var credit = JSON.parse_string(credit_file.get_as_text())
	if not credit is Dictionary:
		return []
	return [ImageTexture.create_from_image(image), str(credit.get("attribution", "")), str(credit.get("license", ""))]

func _schedule_next() -> void:
	if not _queue.is_empty():
		get_tree().create_timer(1.0).timeout.connect(_process_next)

func _fail(reason: String) -> void:
	photo_failed.emit(int(_current.get("id", -1)), reason)
	_active = false
	_schedule_next()
