extends Control

const CARS_PATH := "res://data/cars.json"
const CONTAINER_ART := preload("res://assets/container.svg")
const CAR_ART := preload("res://assets/car.svg")
const PHOTO_SERVICE_SCRIPT := preload("res://scripts/car_photo_service.gd")
var photo_service: Node
var photo_targets: Dictionary = {}
var current_lot_number: int = 0
var current_tab := "auction"
var market_stock: Array = []
var market_tick: Timer
var parts := {"engine": 0, "body": 0, "suspension": 0, "electronics": 0}
var nav_buttons: Array[Button] = []
var catalog_photo_limit: int = 24
var catalog_thumbnails: Array[TextureRect] = []
var current_container_type := "МОРСКОЙ 40 FT"
var current_container_class := "Обычный"
var container_entry_fee := 1000000
var documents_checked := false
var document_hint := ""
const CONTAINER_CLASSES := [{"name":"Обычный","fee":1000000},{"name":"Премиум","fee":2200000},{"name":"Коллекционный","fee":4500000}]
const CONTAINER_TYPES := ["МОРСКОЙ 20 FT", "МОРСКОЙ 40 FT", "HIGH CUBE 40 FT", "РЕФРИЖЕРАТОРНЫЙ", "OPEN TOP", "FLAT RACK", "TANK CONTAINER", "DOUBLE DOOR", "HARD TOP", "ПОВРЕЖДЁННЫЙ СКЛАДСКОЙ"]

var cars: Array = []
var balance: int = 25000000
var current_bid: int = 1000000
var bid_step: int = 100000
var auction_time: float = 30.0
var time_left: float = 30.0
var auction_active := false
var player_is_leading := false
var garage: Array = []
var current_car: Dictionary = {}
var bot_names := ["Алексей", "Марк", "Виктор", "Денис", "Игорь"]
var bot_profiles := [
	{"style":"Осторожный","factor":1.12,"chance":0.48},
	{"style":"Агрессивный","factor":1.65,"chance":0.88},
	{"style":"Коллекционер","factor":1.9,"chance":0.72},
	{"style":"Случайный","factor":1.45,"chance":0.62},
	{"style":"Состоятельный","factor":2.4,"chance":0.82}
]
var active_bot := ""
var event_log: Array[String] = []
var timer_label: Label
var bid_label: Label
var balance_label: Label
var log_label: RichTextLabel
var status_label: Label
var leader_label: Label
var main_column: VBoxContainer
var bid_button: Button
var timer: Timer

const BG := Color("#0d1216")
const PANEL := Color("#171f25")
const PANEL_ALT := Color("#222d34")
const TEXT := Color("#edf1f3")
const MUTED := Color("#91a0a9")
const ACCENT := Color("#c99a5b")
const GREEN := Color("#4ca77a")
const RED := Color("#c56b62")

func _ready() -> void:
	_load_cars()
	_load_game()
	_init_market()
	photo_service = PHOTO_SERVICE_SCRIPT.new()
	add_child(photo_service)
	photo_service.photo_ready.connect(_on_car_photo_ready)
	_build_interface()
	_show_auction()
	_new_auction()

func _load_cars() -> void:
	var file := FileAccess.open(CARS_PATH, FileAccess.READ)
	if file:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Array:
			cars = parsed

func _build_interface() -> void:
	nav_buttons.clear()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	get_viewport().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_viewport().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var header := PanelContainer.new()
	header.custom_minimum_size.y = 82
	header.add_theme_stylebox_override("panel", _style(PANEL, Color("#29343b"), 0, 0))
	root.add_child(header)
	var head_row: BoxContainer = VBoxContainer.new() if get_viewport_rect().size.x < 700.0 else HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 24)
	header.add_child(head_row)
	var brand := Label.new()
	brand.text = "CONTAINER WARS"
	brand.add_theme_font_size_override("font_size", 24)
	brand.add_theme_color_override("font_color", TEXT)
	head_row.add_child(brand)
	var sub := Label.new()
	sub.text = "АВТОМОБИЛЬНЫЕ АУКЦИОНЫ"
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", MUTED)
	head_row.add_child(sub)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(spacer)
	var money_caption := Label.new()
	money_caption.text = "БАЛАНС"
	money_caption.add_theme_color_override("font_color", MUTED)
	head_row.add_child(money_caption)
	balance_label = Label.new()
	balance_label.add_theme_font_size_override("font_size", 21)
	balance_label.add_theme_color_override("font_color", GREEN)
	head_row.add_child(balance_label)

	var nav_frame := PanelContainer.new()
	nav_frame.custom_minimum_size.y = 54
	nav_frame.add_theme_stylebox_override("panel", _style(Color("#151c21"), Color.TRANSPARENT, 0, 0))
	root.add_child(nav_frame)
	var nav := HFlowContainer.new()
	nav.add_theme_constant_override("h_separation", 8)
	nav.add_theme_constant_override("v_separation", 6)
	nav_frame.add_child(nav)
	_add_nav_button(nav, "АУКЦИОН", true, _show_auction)
	_add_nav_button(nav, "ГАРАЖ", false, _show_garage)
	_add_nav_button(nav, "АВТОРЫНОК", false, _show_market)
	_add_nav_button(nav, "КАТАЛОГ  ·  250+", false, _show_catalog)
	_add_nav_button(nav, "ИСТОЧНИКИ ФОТО", false, _show_photo_credits)

	var content_scroll := ScrollContainer.new()
	content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_scroll.follow_focus = true
	root.add_child(content_scroll)
	main_column = VBoxContainer.new()
	main_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	main_column.add_theme_constant_override("separation", 18)
	content_scroll.add_child(main_column)

func _add_nav_button(parent: Container, caption: String, selected: bool, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 42)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", ACCENT if selected else MUTED)
	button.add_theme_stylebox_override("normal", _style(PANEL_ALT if selected else Color.TRANSPARENT, Color.TRANSPARENT, 0, 6))
	button.add_theme_stylebox_override("hover", _style(PANEL_ALT, Color.TRANSPARENT, 0, 6))
	button.pressed.connect(action)
	parent.add_child(button)
	nav_buttons.append(button)


func _set_active_tab(caption: String) -> void:
	for button in nav_buttons:
		var selected := button.text == caption
		button.add_theme_color_override("font_color", ACCENT if selected else MUTED)
		button.add_theme_stylebox_override("normal", _style(PANEL_ALT if selected else Color.TRANSPARENT, Color.TRANSPARENT, 0, 6))

func _style(color: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box

func _label(text_value: String, size: int = 14, color: Color = TEXT) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _panel(parent: Control, color: Color = PANEL) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(color, Color("#2a373f"), 1, 10))
	parent.add_child(panel)
	return panel

func _clear_main() -> void:
	for child in main_column.get_children():
		child.queue_free()

func _show_auction() -> void:
	current_tab = "auction"
	_set_active_tab("АУКЦИОН")
	_clear_main()
	var title := _label("АУКЦИОН  /  ТЕКУЩИЙ ЛОТ", 12, MUTED)
	main_column.add_child(title)
	var row: BoxContainer = VBoxContainer.new() if get_viewport_rect().size.x < 900.0 else HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	main_column.add_child(row)

	var art_panel := _panel(row)
	art_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art_panel.size_flags_stretch_ratio = 1.45
	var art_col := VBoxContainer.new()
	art_col.add_theme_constant_override("separation", 12)
	art_panel.add_child(art_col)
	var image := TextureRect.new()
	image.texture = CONTAINER_ART
	image.custom_minimum_size = Vector2(minf(500.0, get_viewport_rect().size.x - 56.0), 220.0)
	image.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art_col.add_child(image)
	art_col.add_child(_label("ЛОТ №" + str(current_lot_number) + "     /     " + current_container_type, 12, ACCENT))
	art_col.add_child(_label("КЛАСС: " + current_container_class + " · ВХОД: " + _money(container_entry_fee), 13, ACCENT))
	art_col.add_child(_label("КЛАСС: " + current_container_class + " · ВХОД: " + _money(container_entry_fee), 13, ACCENT))
	art_col.add_child(_label("Содержимое лота неизвестно. Осмотр запрещён до закрытия торгов.", 13, MUTED))
	if documents_checked:
		art_col.add_child(_label("ОТЧЁТ: " + document_hint, 12, GREEN))
	var inspect := Button.new()
	inspect.text = "ПРОВЕРИТЬ ДОКУМЕНТЫ · 75 000 ₽"
	inspect.disabled = documents_checked or not auction_active or balance < 75000
	inspect.pressed.connect(_check_container_documents)
	art_col.add_child(inspect)
	if documents_checked:
		art_col.add_child(_label("ОТЧЁТ: " + document_hint, 12, GREEN))
	var inspect := Button.new()
	inspect.text = "ПРОВЕРИТЬ ДОКУМЕНТЫ · 75 000 ₽"
	inspect.disabled = documents_checked or not auction_active or balance < 75000
	inspect.pressed.connect(_check_container_documents)
	art_col.add_child(inspect)

	var info_panel := _panel(row)
	info_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 14)
	info_panel.add_child(info)
	info.add_child(_label("ТЕКУЩАЯ СТАВКА", 11, MUTED))
	bid_label = _label(_money(current_bid), 36, ACCENT)
	info.add_child(bid_label)
	timer_label = _label("00:30", 30, TEXT)
	info.add_child(timer_label)
	status_label = _label("Ожидание ставок" if auction_active else "Торги завершены", 13, MUTED)
	info.add_child(status_label)
	leader_label = _label("Лидирует: пока нет ставок", 12, ACCENT)
	info.add_child(leader_label)
	var separator := HSeparator.new()
	info.add_child(separator)
	info.add_child(_label("НАЧАЛЬНАЯ СТАВКА     " + _money(1000000), 12, MUTED))
	var step_label := _label("МИНИМАЛЬНЫЙ ШАГ      " + _money(bid_step), 12, MUTED)
	step_label.name = "StepLabel"
	info.add_child(step_label)
	info.add_child(_label("УЧАСТНИКИ             5 ДИЛЕРОВ", 12, MUTED))
	var controls := HBoxContainer.new()
	info.add_child(controls)
	var minus := Button.new()
	minus.text = "−"
	minus.custom_minimum_size.x = 52
	minus.pressed.connect(func(): _change_step(-1))
	controls.add_child(minus)
	var plus := Button.new()
	plus.text = "+"
	plus.custom_minimum_size.x = 52
	plus.pressed.connect(func(): _change_step(1))
	controls.add_child(plus)
	bid_button = Button.new()
	bid_button.text = "СДЕЛАТЬ СТАВКУ  ·  " + _money(current_bid + bid_step)
	bid_button.custom_minimum_size.y = 54
	bid_button.add_theme_color_override("font_color", Color.WHITE)
	bid_button.add_theme_stylebox_override("normal", _style(ACCENT, ACCENT, 1, 7))
	bid_button.add_theme_stylebox_override("hover", _style(Color("#d49a55"), ACCENT, 1, 7))
	if auction_active:
		bid_button.pressed.connect(_player_bid)
	else:
		bid_button.text = "ОТКРЫТЬ СЛЕДУЮЩИЙ АУКЦИОН"
		bid_button.pressed.connect(_new_auction)
	info.add_child(bid_button)
	if balance < 1000000 and garage.is_empty():
		var grant := Button.new()
		grant.text = "ПОЛУЧИТЬ ГРАНТ · 1 500 000 ₽"
		grant.pressed.connect(_claim_bankruptcy_grant)
		info.add_child(grant)

	var log_panel := _panel(main_column, Color("#151d22"))
	log_panel.custom_minimum_size.y = 118
	var log_box := VBoxContainer.new()
	log_panel.add_child(log_box)
	log_box.add_child(_label("ИСТОРИЯ ТОРГОВ", 11, MUTED))
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.fit_content = true
	log_label.custom_minimum_size.y = 55
	log_label.add_theme_font_size_override("normal_font_size", 13)
	log_label.add_theme_color_override("default_color", TEXT)
	log_box.add_child(log_label)
	_refresh_labels()
	_update_log()

func _new_auction() -> void:
	var chosen: Dictionary = CONTAINER_CLASSES.pick_random()
	current_container_class = str(chosen.name)
	container_entry_fee = int(chosen.fee)
	current_bid = container_entry_fee
	bid_step = 100000
	current_lot_number = randi_range(1040, 9800)
	current_container_type = CONTAINER_TYPES.pick_random()
	documents_checked = false
	document_hint = ""
	time_left = auction_time
	auction_active = true
	player_is_leading = false
	active_bot = ""
	event_log.clear()
	event_log.append("Торги открыты: " + current_container_class + ". Начальная ставка — " + _money(current_bid))
	if timer == null:
		timer = Timer.new()
		timer.wait_time = 1.0
		timer.timeout.connect(_on_tick)
		add_child(timer)
	timer.start()
	if main_column.get_child_count() > 0:
		_show_auction()
	_save_game()

func _on_tick() -> void:
	if not auction_active:
		return
	time_left -= 1.0
	if int(time_left) <= 5 and int(time_left) > 0:
		Input.vibrate_handheld(35)
	if randf() < 0.38:
		_bot_turn()
	if time_left <= 0:
		_finish_auction()
	_refresh_labels()

func _bot_turn() -> void:
	if not auction_active:
		return
	var index := randi_range(0, bot_profiles.size() - 1)
	var bot: Dictionary = bot_profiles[index]
	if randf() > float(bot.chance):
		return
	var next_bid := current_bid + bid_step
	var class_factor := 1.0 if current_container_class == "Обычный" else (1.7 if current_container_class == "Премиум" else 2.6)
	var hidden_value := float(cars[randi_range(0, cars.size() - 1)].get("estimated_value", 1000000)) if not cars.is_empty() else 1000000.0
	var estimated_limit := maxf(float(container_entry_fee) * float(bot.factor) * class_factor, hidden_value * float(bot.factor) * randf_range(0.82, 1.18))
	if next_bid > estimated_limit:
		return
	current_bid = next_bid
	player_is_leading = false
	active_bot = bot_names[index]
	event_log.append(active_bot + " повысил ставку до " + _money(current_bid))
	_update_log()
	_refresh_labels()

func _player_bid() -> void:
	if not auction_active:
		return
	var amount := current_bid + bid_step
	if balance < amount:
		if is_instance_valid(status_label):
			status_label.text = "Недостаточно средств"
			status_label.add_theme_color_override("font_color", RED)
		return
	current_bid = amount
	Input.vibrate_handheld(25)
	player_is_leading = true
	active_bot = "Вы"
	time_left = minf(time_left + 4.0, 30.0)
	event_log.append("Ваша ставка — " + _money(current_bid))
	if is_instance_valid(status_label):
		status_label.text = "Ваша ставка принята"
		status_label.add_theme_color_override("font_color", GREEN)
	_update_log()
	_refresh_labels()

func _change_step(direction: int) -> void:
	bid_step = maxi(50000, bid_step + direction * 50000)
	var step_node = main_column.find_child("StepLabel", true, false)
	if is_instance_valid(step_node):
		step_node.text = "МИНИМАЛЬНЫЙ ШАГ      " + _money(bid_step)
	_refresh_labels()

func _finish_auction() -> void:
	auction_active = false
	timer.stop()
	Input.vibrate_handheld(90)
	if player_is_leading and balance >= current_bid:
		if cars.is_empty():
			event_log.append("Каталог автомобилей пуст. Награда не выдана.")
			if is_instance_valid(status_label):
				status_label.text = "КАТАЛОГ НЕДОСТУПЕН"
			_save_game()
			return
		balance -= current_bid
		var found: Dictionary = cars[randi_range(0, cars.size() - 1)]
		current_car = found.duplicate(true)
		current_car["condition"] = ["Отличное", "Хорошее", "Требует ремонта", "После ДТП", "Проблемы с электрикой"].pick_random()
		pending_found_car = current_car.duplicate(true)
		_show_container_reveal()
		event_log.append("Вы выиграли контейнер за " + _money(current_bid))
		event_log.append("НАЙДЕНО: " + str(found.make) + " " + str(found.model))
		if is_instance_valid(status_label):
			status_label.text = "КОНТЕЙНЕР ВАШ. АВТОМОБИЛЬ ДОБАВЛЕН В ГАРАЖ."
			status_label.add_theme_color_override("font_color", GREEN)
	else:
		event_log.append("Контейнер выиграл " + (active_bot if active_bot != "" else "другой участник"))
		if is_instance_valid(status_label):
			status_label.text = "АУКЦИОН ЗАВЕРШЁН. ВЫ НЕ ВЫИГРАЛИ."
			status_label.add_theme_color_override("font_color", RED)
	_update_log()
	_refresh_labels()
	if is_instance_valid(bid_button):
		bid_button.text = "ОТКРЫТЬ СЛЕДУЮЩИЙ АУКЦИОН"
		if bid_button.pressed.is_connected(_player_bid):
			bid_button.pressed.disconnect(_player_bid)
		if not bid_button.pressed.is_connected(_new_auction):
			bid_button.pressed.connect(_new_auction)
	_save_game()

func _show_container_reveal() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "КОНТЕЙНЕР ВСКРЫТ"
	dialog.min_size = Vector2(420, 400)
	var box := VBoxContainer.new()
	dialog.add_child(box)
	var image := TextureRect.new()
	image.texture = CAR_ART
	image.custom_minimum_size = Vector2(300, 180)
	image.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(image)
	_request_car_photo(pending_found_car, image)
	box.add_child(_label(str(pending_found_car.get("make", "")) + " " + str(pending_found_car.get("model", "")), 20))
	box.add_child(_label("Редкость: " + str(pending_found_car.get("rarity", "Обычный")), 13, ACCENT))
	box.add_child(_label("Состояние: " + str(pending_found_car.get("condition", "Хорошее")), 13, MUTED))
	var actions := HBoxContainer.new()
	box.add_child(actions)
	var keep := Button.new()
	keep.text = "В ГАРАЖ"
	keep.pressed.connect(func():
		garage.append(pending_found_car.duplicate(true))
		pending_found_car.clear()
		_save_game()
		dialog.queue_free()
		_show_garage()
		_refresh_labels()
	)
	actions.add_child(keep)
	var sell := Button.new()
	sell.text = "ПРОДАТЬ СРАЗУ"
	sell.pressed.connect(func():
		balance += _market_value(pending_found_car)
		pending_found_car.clear()
		_save_game()
		dialog.queue_free()
		_show_auction()
		_refresh_labels()
	)
	actions.add_child(sell)
	add_child(dialog)
	dialog.popup_centered()

func _check_container_documents() -> void:
	if not auction_active or documents_checked or balance < 75000 or cars.is_empty():
		return
	balance -= 75000
	documents_checked = true
	var candidate: Dictionary = cars[randi_range(0, cars.size() - 1)]
	document_hint = str(candidate.get("make", "Неизвестно")) + " · ориентировочно " + str(randi_range(1985, 2024)) + " г. · " + str(candidate.get("rarity", "обычный")) + " класс"
	event_log.append("Проверка документов: " + document_hint)
	_save_game()
	_show_auction()
	_refresh_labels()

func _refresh_labels() -> void:
	if is_instance_valid(balance_label):
		balance_label.text = _money(balance)
	if is_instance_valid(bid_label):
		bid_label.text = _money(current_bid)
	if is_instance_valid(timer_label):
		timer_label.text = "00:%02d" % maxi(0, int(time_left))
	if is_instance_valid(bid_button) and auction_active:
		bid_button.text = "СДЕЛАТЬ СТАВКУ  ·  " + _money(current_bid + bid_step)
	if auction_active and is_instance_valid(leader_label):
		leader_label.text = "Лидируете вы" if player_is_leading else ("Лидирует: " + active_bot if active_bot != "" else "Лидирует: пока нет ставок")

func _update_log() -> void:
	if not is_instance_valid(log_label):
		return
	var lines := event_log.slice(maxi(0, event_log.size() - 4))
	log_label.clear()
	for line in lines:
		log_label.append_text("› " + line + "\n")

func _money(value: int) -> String:
	var raw := str(value)
	var result := ""
	for i in range(raw.length()):
		result += raw[i]
		var remaining := raw.length() - i - 1
		if remaining > 0 and remaining % 3 == 0:
			result += " "
	return result + " ₽"

func _on_car_photo_ready(car_id: int, texture: Texture2D, _attribution: String, _license_name: String) -> void:
	if photo_targets.has(car_id):
		var targets: Array = photo_targets[car_id]
		for target in targets:
			if is_instance_valid(target):
				target.texture = texture
		photo_targets.erase(car_id)

func _request_car_photo(car: Dictionary, target: TextureRect) -> void:
	var car_id := int(car.get("id", -1))
	if car_id < 0:
		return
	if not photo_targets.has(car_id):
		photo_targets[car_id] = []
	if not photo_targets[car_id].has(target):
		photo_targets[car_id].append(target)
	photo_service.request_photo(car)

func _show_garage() -> void:
	current_tab = "garage"
	_set_active_tab("ГАРАЖ")
	_clear_main()
	main_column.add_child(_label("МОЙ ГАРАЖ", 22, TEXT))
	main_column.add_child(_label("Ремонт, обслуживание и продажа автомобилей", 13, MUTED))
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_column.add_child(list)
	if garage.is_empty():
		list.add_child(_label("Гараж пока пуст. Выиграйте контейнер или купите автомобиль на рынке.", 16, MUTED))
	else:
		for index in range(garage.size()):
			var car: Dictionary = garage[index]
			var card := _panel(list)
			var row: BoxContainer = VBoxContainer.new() if get_viewport_rect().size.x < 700.0 else HBoxContainer.new()
			card.add_child(row)
			var image := TextureRect.new()
			image.texture = CAR_ART
			image.custom_minimum_size = Vector2(0, 150) if get_viewport_rect().size.x < 700.0 else Vector2(150, 82)
			image.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(image)
			_request_car_photo(car, image)
			var details := VBoxContainer.new()
			details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(details)
			details.add_child(_label(str(car.get("make", "")) + " " + str(car.get("model", "")), 17))
			details.add_child(_label(str(car.get("rarity", "")) + " · " + str(car.get("condition", "Хорошее")), 12, MUTED))
			details.add_child(_label("Цена продажи: " + _money(_market_value(car)), 13, GREEN))
			var actions := VBoxContainer.new()
			row.add_child(actions)
			var repair := Button.new()
			var condition := str(car.get("condition", "Хорошее"))
			var part := _repair_part(condition)
			var repair_cost := _repair_cost(car)
			repair.text = "ВОССТАНОВИТЬ  ·  " + _money(repair_cost)
			repair.disabled = condition == "Отличное" or int(parts.get(part, 0)) <= 0 or balance < repair_cost
			if condition == "Отличное":
				repair.text = "УЖЕ В ОТЛИЧНОМ СОСТОЯНИИ"
			elif int(parts.get(part, 0)) <= 0:
				repair.text = "НЕТ ЗАПЧАСТИ: " + part.to_upper()
			repair.pressed.connect(_repair_car.bind(index))
			actions.add_child(repair)
			var sell := Button.new()
			sell.text = "ПРОДАТЬ"
			sell.pressed.connect(_confirm_sell_car.bind(index))
			actions.add_child(sell)
	var stock := _panel(list, PANEL_ALT)
	var stock_box := VBoxContainer.new()
	stock.add_child(stock_box)
	stock_box.add_child(_label("СКЛАД ЗАПЧАСТЕЙ", 13, ACCENT))
	for key in parts.keys():
		stock_box.add_child(_label(str(key).to_upper() + ": " + str(parts[key]), 12, MUTED))
	var buy_parts := Button.new()
	buy_parts.text = "ЗАКУПИТЬ КОМПЛЕКТ ЗАПЧАСТЕЙ — 120 000 ₽"
	buy_parts.disabled = balance < 120000
	buy_parts.pressed.connect(_buy_parts)
	stock_box.add_child(buy_parts)

func _catalog_matches(car: Dictionary) -> bool:
	var name := (str(car.get("make", "")) + " " + str(car.get("model", ""))).to_lower()
	if not catalog_search.strip_edges().is_empty() and not name.contains(catalog_search.strip_edges().to_lower()):
		return false
	if catalog_rarity != "Все" and str(car.get("rarity", "")) != catalog_rarity:
		return false
	return true

func _show_catalog() -> void:
	current_tab = "catalog"
	_set_active_tab("КАТАЛОГ  ·  250+")
	_clear_main()
	main_column.add_child(_label("КАТАЛОГ АВТОМОБИЛЕЙ", 22, TEXT))
	main_column.add_child(_label(str(cars.size()) + " моделей настоящих автомобильных марок", 13, MUTED))
	main_column.add_child(_label("Фотографии загружаются по мере просмотра. Отметки показывают модели, найденные в гараже.", 11, MUTED))
	var search := LineEdit.new()
	search.placeholder_text = "Поиск по марке или модели…"
	search.text = catalog_search
	search.text_submitted.connect(func(value: String):
		catalog_search = value
		_show_catalog()
	)
	main_column.add_child(search)
	var filter := OptionButton.new()
	for item in ["Все", "Обычный", "Необычный", "Редкий", "Легендарный"]:
		filter.add_item(item)
	filter.select(["Все", "Обычный", "Необычный", "Редкий", "Легендарный"].find(catalog_rarity))
	filter.item_selected.connect(func(index: int):
		catalog_rarity = filter.get_item_text(index)
		_show_catalog()
	)
	main_column.add_child(filter)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_column.add_child(list)
	catalog_thumbnails.clear()
	for car in cars:
		if not _catalog_matches(car):
			continue
		var row_panel := _panel(list)
		var row: BoxContainer = VBoxContainer.new() if get_viewport_rect().size.x < 700.0 else HBoxContainer.new()
		row_panel.add_child(row)
		row.add_child(_label("%03d" % int(car.id), 12, MUTED))
		var spacer := Control.new()
		spacer.custom_minimum_size.x = 14
		row.add_child(spacer)
		var thumb := TextureRect.new()
		thumb.texture = CAR_ART
		thumb.custom_minimum_size = Vector2(88, 52)
		thumb.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(thumb)
		catalog_thumbnails.append(thumb)
		if int(car.id) <= catalog_photo_limit:
			_request_car_photo(car, thumb)
		var model_name := _label(str(car.make) + "  " + str(car.model), 14, TEXT)
		model_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		model_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(model_name)
		var owned := false
		for owned_car in garage:
			if int(owned_car.get("id", -1)) == int(car.get("id", -2)):
				owned = true
				break
		row.add_child(_label("ОТКРЫТО В ГАРАЖЕ" if owned else "НЕ НАЙДЕНО", 10, GREEN if owned else MUTED))
		var fill := Control.new()
		fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(fill)
		row.add_child(_label(str(car.rarity), 12, ACCENT))
		row.add_child(_label(_money(int(car.estimated_value)), 13, GREEN))
	var more_photos := Button.new()
	more_photos.text = "ЗАГРУЗИТЬ ЕЩЁ ФОТОГРАФИИ"
	more_photos.disabled = catalog_photo_limit >= cars.size()
	more_photos.pressed.connect(_load_more_catalog_photos)
	main_column.add_child(more_photos)

func _load_more_catalog_photos() -> void:
	var old_limit := catalog_photo_limit
	catalog_photo_limit = mini(catalog_photo_limit + 24, cars.size())
	for index in range(old_limit, catalog_photo_limit):
		if index < cars.size() and index < catalog_thumbnails.size():
			_request_car_photo(cars[index], catalog_thumbnails[index])

func _show_photo_credits() -> void:
	current_tab = "credits"
	_set_active_tab("ИСТОЧНИКИ ФОТО")
	_clear_main()
	main_column.add_child(_label("ИСТОЧНИКИ ИЗОБРАЖЕНИЙ", 22, TEXT))
	main_column.add_child(_label("Авторство и лицензии фотографий, загруженных из Wikimedia Commons", 13, MUTED))
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_column.add_child(list)
	var directory := DirAccess.open("user://car_photos/")
	if directory == null:
		list.add_child(_label("Фотографии ещё не загружались. Откройте каталог автомобилей, чтобы получить доступные изображения.", 14, MUTED))
		return
	var count := 0
	directory.list_dir_begin()
	var filename := directory.get_next()
	while filename != "":
		if filename.ends_with(".json"):
			var file := FileAccess.open("user://car_photos/" + filename, FileAccess.READ)
			if file:
				var entry = JSON.parse_string(file.get_as_text())
				if entry is Dictionary:
					var card := _panel(list)
					var details := VBoxContainer.new()
					card.add_child(details)
					details.add_child(_label(str(entry.get("make", "")) + " " + str(entry.get("model", "")), 15, TEXT))
					details.add_child(_label("Автор: " + str(entry.get("author", "не указан")), 12, MUTED))
					details.add_child(_label("Лицензия: " + str(entry.get("license", "не указана")), 12, ACCENT))
					details.add_child(_label(str(entry.get("attribution", "")), 11, MUTED))
					count += 1
		filename = directory.get_next()
	directory.list_dir_end()
	if count == 0:
		list.add_child(_label("Пока нет загруженных фотографий с подтверждёнными метаданными лицензии.", 14, MUTED))


func _init_market() -> void:
	if market_stock.is_empty():
		for i in range(32):
			if cars.is_empty():
				break
			var car: Dictionary = cars[randi_range(0, cars.size() - 1)].duplicate(true)
			car["seller"] = bot_names[i % bot_names.size()]
			_add_listing_details(car, i)
			car["condition"] = ["Отличное", "Хорошее", "Требует ремонта", "После ДТП", "Проблемы с электрикой"].pick_random()
			car["estimated_value"] = int(float(car.get("estimated_value", 1000000)) * randf_range(0.65, 1.2))
			market_stock.append(car)
	for index in range(market_stock.size()):
		if not market_stock[index].has("year"):
			_add_listing_details(market_stock[index], index)
	while market_stock.size() < 32 and not cars.is_empty():
		var extra: Dictionary = cars[randi_range(0, cars.size() - 1)].duplicate(true)
		extra["seller"] = bot_names[randi_range(0, bot_names.size() - 1)]
		_add_listing_details(extra, randi_range(0, 1000))
		extra["condition"] = ["Отличное", "Хорошее", "Требует ремонта", "После ДТП", "Проблемы с электрикой"].pick_random()
		extra["estimated_value"] = int(float(extra.get("estimated_value", 1000000)) * randf_range(0.65, 1.2))
		market_stock.append(extra)
	if market_tick == null:
		market_tick = Timer.new()
		market_tick.wait_time = 60.0
		market_tick.timeout.connect(_update_market_prices)
		add_child(market_tick)
	market_tick.start()

func _update_market_prices() -> void:
	for car in market_stock:
		car["estimated_value"] = maxi(50000, int(float(car.get("estimated_value", 50000)) * randf_range(0.91, 1.12)))
	while market_stock.size() < 32 and not cars.is_empty():
		var listing: Dictionary = cars[randi_range(0, cars.size() - 1)].duplicate(true)
		listing["seller"] = bot_names[randi_range(0, bot_names.size() - 1)]
		_add_listing_details(listing, randi_range(0, 1000))
		listing["condition"] = ["Отличное", "Хорошее", "Требует ремонта", "После ДТП", "Проблемы с электрикой"].pick_random()
		listing["estimated_value"] = int(float(listing.get("estimated_value", 1000000)) * randf_range(0.65, 1.2))
		market_stock.append(listing)
	if current_tab == "market":
		_show_market()
	_save_game()

func _add_listing_details(car: Dictionary, seed_value: int) -> void:
	var years := [2008, 2011, 2014, 2016, 2018, 2020, 2021, 2022, 2023, 2024]
	var transmissions := ["МКПП", "АКПП", "Робот", "Вариатор"]
	var fuels := ["Бензин", "Дизель", "Гибрид", "Электро"]
	var bodies := ["Седан", "Универсал", "Хэтчбек", "Кроссовер", "Купе", "Внедорожник"]
	var drives := ["Передний привод", "Задний привод", "Полный привод"]
	car["year"] = years[seed_value % years.size()]
	car["mileage"] = randi_range(12000, 245000)
	car["transmission"] = transmissions[seed_value % transmissions.size()]
	car["fuel"] = fuels[(seed_value / 3) % fuels.size()]
	car["body_type"] = bodies[(seed_value / 5) % bodies.size()]
	car["drive"] = drives[(seed_value / 7) % drives.size()]
	car["seller_rating"] = "%.1f/5.0" % randf_range(4.2, 5.0)
	car["vin"] = "ПРОВЕРЕН"
	car["description"] = ["Один владелец, своевременное обслуживание. Готов к осмотру.", "Есть косметические следы эксплуатации. Юридически чистый.", "Комплектация выше средней. Возможен торг у капота.", "Проведена диагностика основных узлов. Документы в порядке."][seed_value % 4]

func _show_market() -> void:
	current_tab = "market"
	_set_active_tab("АВТОРЫНОК")
	_clear_main()
	main_column.add_child(_label("АВТОРЫНОК", 22, TEXT))
	main_column.add_child(_label("Котировки обновляются каждую минуту. Покупайте у дилеров и ищите недооценённые автомобили.", 13, MUTED))
	main_column.add_child(_label("АКТУАЛЬНЫЕ ОБЪЯВЛЕНИЯ  ·  " + str(market_stock.size()) + " АВТОМОБИЛЕЙ", 12, ACCENT))
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_column.add_child(list)
	for index in range(market_stock.size()):
		var car: Dictionary = market_stock[index]
		var card := _panel(list)
		var row: BoxContainer = VBoxContainer.new() if get_viewport_rect().size.x < 700.0 else HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)
		var image := TextureRect.new()
		image.texture = CAR_ART
		image.custom_minimum_size = Vector2(210, 132) if get_viewport_rect().size.x >= 700.0 else Vector2(0, 150)
		image.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(image)
		_request_car_photo(car, image)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		details.add_child(_label(str(car.get("make", "")) + " " + str(car.get("model", "")), 19))
		details.add_child(_label(str(car.get("year", 2018)) + " ГОД  ·  " + str(car.get("mileage", 85000)) + " КМ  ·  " + str(car.get("transmission", "АКПП")), 11, MUTED))
		details.add_child(_label(str(car.get("fuel", "Бензин")) + "  ·  " + str(car.get("body_type", "Седан")) + "  ·  " + str(car.get("drive", "Передний привод")), 11, MUTED))
		details.add_child(_label("Состояние: " + str(car.get("condition", "Хорошее")) + "  ·  VIN: " + str(car.get("vin", "ПРОВЕРЕН")), 12, MUTED))
		details.add_child(_label("Продавец: " + str(car.get("seller", "Дилер")) + "  ·  " + str(car.get("seller_rating", "4.8/5.0")), 11, MUTED))
		details.add_child(_label(str(car.get("description", "Автомобиль прошёл предпродажную проверку. Документы готовы к сделке.")), 11, TEXT))
		var actions := VBoxContainer.new()
		row.add_child(actions)
		var price := _market_value(car)
		actions.add_child(_label(_money(price), 20, GREEN))
		actions.add_child(_label("ЦЕНА ПРОДАВЦА", 10, MUTED))
		var buy := Button.new()
		buy.text = "КУПИТЬ"
		buy.disabled = balance < price
		buy.pressed.connect(_buy_market_car.bind(index))
		actions.add_child(buy)
	if market_stock.is_empty():
		list.add_child(_label("Все предложения разобраны. Новые дилеры появятся после обновления рынка.", 14, MUTED))

func _market_value(car: Dictionary) -> int:
	var value := int(car.get("estimated_value", 0))
	var condition := str(car.get("condition", "Хорошее"))
	if condition == "После ДТП":
		value = int(value * 0.48)
	elif condition == "Требует ремонта":
		value = int(value * 0.68)
	elif condition == "Хорошее":
		value = int(value * 0.88)
	elif condition == "Проблемы с электрикой":
		value = int(value * 0.72)
	return maxi(0, value)

func _buy_market_car(index: int) -> void:
	if index < 0 or index >= market_stock.size():
		return
	var car: Dictionary = market_stock[index]
	var price := _market_value(car)
	if balance < price:
		return
	balance -= price
	var bought := car.duplicate(true)
	bought.erase("seller")
	garage.append(bought)
	market_stock.remove_at(index)
	_save_game()
	_show_market()
	_refresh_labels()

func _confirm_sell_car(index: int) -> void:
	if index < 0 or index >= garage.size():
		return
	var car: Dictionary = garage[index]
	if _market_value(car) >= 1500000 or str(car.get("rarity", "")) in ["Редкий", "Легендарный"]:
		var dialog := ConfirmationDialog.new()
		dialog.title = "ПОДТВЕРЖДЕНИЕ ПРОДАЖИ"
		dialog.dialog_text = "Продать " + str(car.get("make", "")) + " " + str(car.get("model", "")) + " за " + _money(_market_value(car)) + "?"
		dialog.get_ok_button().text = "ПРОДАТЬ"
		dialog.get_cancel_button().text = "ОСТАВИТЬ"
		dialog.confirmed.connect(_sell_car.bind(index))
		add_child(dialog)
		dialog.popup_centered()
	else:
		_sell_car(index)

func _sell_car(index: int) -> void:
	if index < 0 or index >= garage.size():
		return
	var car: Dictionary = garage[index]
	balance += int(float(_market_value(car)) * randf_range(0.92, 1.08))
	garage.remove_at(index)
	_save_game()
	_show_garage()
	_refresh_labels()

func _claim_bankruptcy_grant() -> void:
	if balance >= 1000000 or not garage.is_empty():
		return
	balance += 1500000
	event_log.append("Получен антикризисный грант 1 500 000 ₽.")
	_save_game()
	_show_auction()
	_refresh_labels()

func _buy_parts() -> void:
	if balance < 120000:
		return
	balance -= 120000
	for key in parts.keys():
		parts[key] = int(parts[key]) + 1
	_save_game()
	_show_garage()
	_refresh_labels()

func _repair_part(condition: String) -> String:
	if condition == "После ДТП":
		return "body"
	if condition == "Требует ремонта":
		return "engine"
	if condition == "Проблемы с электрикой":
		return "electronics"
	return "suspension"

func _repair_cost(car: Dictionary) -> int:
	return clampi(int(float(car.get("estimated_value", 50000)) * 0.06), 80000, 2000000)

func _repair_car(index: int) -> void:
	if index < 0 or index >= garage.size():
		return
	var car: Dictionary = garage[index]
	var condition := str(car.get("condition", "Хорошее"))
	if condition == "Отличное":
		return
	var part := _repair_part(condition)
	if int(parts.get(part, 0)) <= 0:
		return
	var repair_cost := _repair_cost(car)
	if balance < repair_cost:
		return
	balance -= repair_cost
	parts[part] = int(parts[part]) - 1
	car["condition"] = "Хорошее" if condition != "Хорошее" else "Отличное"
	garage[index] = car
	_save_game()
	_show_garage()
	_refresh_labels()

func _save_game() -> void:
	var file := FileAccess.open("user://save.json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"version": 1, "balance": balance, "garage": garage, "parts": parts, "market_stock": market_stock}))

func _load_game() -> void:
	if not FileAccess.file_exists("user://save.json"):
		return
	var file := FileAccess.open("user://save.json", FileAccess.READ)
	if file == null:
		return
	var data = JSON.parse_string(file.get_as_text())
	if not data is Dictionary:
		return
	balance = int(data.get("balance", balance))
	var saved_garage = data.get("garage", [])
	if saved_garage is Array:
		garage = saved_garage
	var saved_parts = data.get("parts", {})
	if saved_parts is Dictionary:
		for key in parts.keys():
			parts[key] = int(saved_parts.get(key, 0))
	var saved_market = data.get("market_stock", [])
	if saved_market is Array:
		market_stock = saved_market

