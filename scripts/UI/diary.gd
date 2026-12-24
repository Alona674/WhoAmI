
extends Control

signal diary_closed

@onready var open_button := get_node_or_null("../DiaryButton") as Button
@onready var spread: TextureRect = $Background/Spread
@onready var torn_pages: TextureRect = $Background/TornPages
@onready var left_page: Control = $Background/LeftPage
@onready var right_page: Control = $Background/RightPage
@onready var quest_text: RichTextLabel = $Background/LeftPage/QuestText
@onready var history_text: RichTextLabel = $Background/RightPage/HistoryText
@onready var page_turn: TextureRect = $Background/LeftPage/PageTurn
@onready var page_turn_back: TextureRect = $Background/RightPage/PageTurnBack

const PAGES := preload("res://art/paper/pages.png")

var page_scene_playing: bool = false
var turning_page: bool = false
var locked_player: CharacterBody2D

# История Светика
var history_pages: Array[String]:
	get:
		return GameState.diary_history_pages
var history_page_index: int = 0

# Задания
var active_quests: Array[Dictionary]:
	get:
		return GameState.diary_active_quests
var completed_quests: Array[Dictionary]:
	get:
		return GameState.diary_completed_quests
var quest_page_index: int = 0


var tabs: Array[Button] = []

func _tab(parent: Control, title: String, x: int, width: int, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.position = Vector2(x, 6)
	button.size = Vector2(width, 48)
	button.add_theme_font_size_override("font_size", 26)
	for state in ["normal","disabled","pressed","hover","focus"]:
		var border := StyleBoxFlat.new()
		border.bg_color = Color("78432728") if state in ["pressed","hover"] else Color.TRANSPARENT
		border.border_color = Color("673c2aa0")
		border.set_border_width_all(2)
		button.add_theme_stylebox_override(state,border)
	for key in ["font_color","font_pressed_color","font_hover_color","font_focus_color","font_disabled_color"]:
		button.add_theme_color_override(key, Color("432b29") if key != "font_disabled_color" else Color("674833b8"))
	button.pressed.connect(action)
	parent.add_child(button)
	tabs.append(button)

func _ready() -> void:
	_tab(left_page,"Текущие задания",96,315,func(): if quest_page_index == 1: turn_quests())
	_tab(left_page,"Архив",437,175,func(): if quest_page_index == 0: turn_quests())
	_tab(right_page,"Назад",107,166,turn_history.bind(-1))
	_tab(right_page,"Вперед",480,166,turn_history.bind(1))
	quest_text.offset_top = 82
	history_text.offset_top = 82
	hide()
	
	page_turn.hide()
	page_turn_back.hide()

	page_turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_turn_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	torn_pages.hide()
	


	history_text.theme_type_variation = &"Handwriting"
	quest_text.add_theme_font_size_override("normal_font_size", 23)
	history_text.add_theme_font_size_override("normal_font_size", 30)
	for label in [quest_text, history_text]:
		label.add_theme_color_override("default_color",Color("392c3f"))
	GameState.journal_changed.connect(_refresh_entry)
	history_text.bbcode_enabled = true
	quest_text.bbcode_enabled = true
	quest_text.meta_clicked.connect(func(_value): turn_quests())
	history_text.meta_clicked.connect(func(value): turn_history(int(value)))
	for label in [quest_text, history_text]:
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.scroll_active = true
		label.add_theme_color_override("font_selected_color", Color("77452e"))

	spread.texture = PAGES

	history_text.text = ""
	quest_text.text = ""

	_update_pages()


var focus_quest := ""
func open_diary() -> void:
	if visible or _is_editing_text() or _has_other_modal() or get_tree().paused:
		return

	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if player != null:
		if not player.can_move:
			return
		locked_player = player
		locked_player.can_move = false
		locked_player.velocity = Vector2.ZERO
		if is_instance_valid(locked_player.interaction_prompt):
			locked_player.interaction_prompt.hide()

	if open_button != null:
		open_button.hide()
	history_page_index = maxi(0, history_pages.size() - 1)
	quest_page_index = 0
	focus_quest = GameState.featured
	show()
	_update_pages()
	quest_text.scroll_to_line(0)

	if not GameState.diary_svetik_intro_seen:
		page_scene_playing = true
		await _unfold()
		page_scene_playing = false
		if not GameState.svetik_has_appeared:
			history_text.text = "Страницы пусты. В щёлке шкафа опять мелькнул свет."
			return
		var room := get_tree().current_scene
		if not room.has_method("can_talk_to_svetik") or room.can_talk_to_svetik():
			await play_svetik_page_scene()

func _refresh_entry() -> void:
	if visible and not preview and not page_scene_playing and not turning_page:
		_update_pages()


func _is_editing_text() -> bool:
	var focus := get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit


func _is_dialogue_active() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	var dialogue := scene.get_node_or_null("DialogueManager")
	return dialogue != null and (dialogue.is_open or dialogue.closing)


func _has_other_modal() -> bool:
	if _is_dialogue_active():
		return true
	var scene := get_tree().current_scene
	if scene == null:
		return false
	if scene.get("busy") == true:
		return true
	for path in ["UILayer/WindowView", "UILayer/ContainerPanel", "UILayer/PauseMenu"]:
		var panel := scene.get_node_or_null(path) as Control
		if panel != null and panel.visible:
			return true
	return false


func _release_player() -> void:
	if is_instance_valid(locked_player) and not _has_other_modal():
		locked_player.can_move = true
	locked_player = null


func _exit_tree() -> void:
	_release_player()


var preview := false
func preview_task(title: String) -> void:
	if visible or _has_other_modal() or _is_editing_text() or get_tree().paused: return
	var list := active_quests
	if list.is_empty(): return
	var entry: Dictionary = list[0]
	for q in list:
		if q.title==title: entry = q
	preview = true
	locked_player = get_tree().get_first_node_in_group("player")
	locked_player.can_move = false
	show()
	quest_text.text = "[font_size=37][b]"+entry.title+"[/b][/font_size]\n\n"+entry.description
	history_text.text = "Дневник остался на кровати в моей комнате.\n\nW   Закрыть"
	for tab in tabs: tab.hide()

func close_diary() -> void:
	preview = false
	if page_scene_playing or turning_page:
		return

	hide()
	if open_button != null:
		open_button.show()
	_release_player()
	diary_closed.emit()


func toggle_diary() -> void:
	if visible:
		close_diary()
	else:
		open_diary()


# Story clues written by the double stay verbatim. Svetik writes via /diary.
func add_history_entry(entry: String) -> void:
	if history_pages == [""]:
		history_pages.clear()
	history_pages.append(entry)
	history_page_index = history_pages.size() - 1
	_update_pages()


# Добавить новое задание
func add_quest(title: String, description: String) -> void:
	GameState.add_diary_quest(title, description)

	quest_page_index = 0
	_update_pages()
	
func update_quest(title: String, description: String) -> void:
	for quest in active_quests:
		if quest["title"] == title:
			if quest["description"] != description: GameState.announce(title)
			quest["description"] = description
			_update_pages()
			return

# Завершить задание и переместить его в архив
func complete_quest(title: String) -> void:
	GameState.finish_diary_quest(title)
	quest_page_index = 0
	_update_pages()


func _update_pages() -> void:
	if history_pages.is_empty():
		history_pages.append("")

	history_text.text = ""
	quest_text.text = ""

	for tab in tabs:
		tab.visible = GameState.diary_svetik_intro_seen
	# Пока Светик не закончил переделывать дневник,
	# никаких игровых надписей на страницах нет.
	if not GameState.diary_svetik_intro_seen:
		return

	history_page_index = clampi(history_page_index, 0, history_pages.size()-1)
	var entry := history_pages[history_page_index]
	for index in 2:
		tabs[index].get_theme_stylebox("normal").bg_color = Color("7c423023") if quest_page_index == index else Color.TRANSPARENT
	tabs[2].disabled = history_page_index == 0
	tabs[3].disabled = history_page_index+1 >= history_pages.size()
	history_text.text = "[center][font_size=37][b]Записки Светика[/b][/font_size]   %d / %d[/center]\n\n%s" % [history_page_index+1,history_pages.size(),entry.trim_prefix("Черновик · ").replace("[","[lb]")]
	var tasks := active_quests if quest_page_index == 0 else completed_quests
	tasks = tasks.duplicate()
	if not quest_page_index:
		for i in tasks.size():
			if tasks[i].title == focus_quest:
				tasks.push_front(tasks.pop_at(i))
				break
	for q in tasks:
		var title: String = q.title.replace("Тук-тук… тук", "Огонёк в шкафу")
		quest_text.text += "[font_size=29][b]" + title + "[/b][/font_size]\n"
		if not quest_page_index:
			quest_text.text += q.description + "\n"
		quest_text.text += "\n"
	if not tasks:
		quest_text.text += "Пока здесь пусто."

func turn_history(direction: int) -> void:
	if turning_page or page_scene_playing: return
	var new_index: int = history_page_index + direction

	if new_index < 0 or new_index >= history_pages.size():
		return

	turning_page = true
	var fade := history_text.create_tween()
	fade.tween_property(history_text, "modulate:a", 0.0, 0.09)
	await fade.finished
	history_text.scroll_to_line(0)
	history_page_index = new_index
	history_text.create_tween().tween_property(history_text, "modulate:a", 1.0, 0.14)
	turning_page = false
	_update_pages()


func turn_quests() -> void:
	quest_text.scroll_to_line(0)
	quest_page_index = 1 - quest_page_index
	_update_pages()


func _unfold() -> void:

	var unfold := create_tween().set_trans(Tween.TRANS_SINE)
	unfold.tween_property(self, "modulate:a", 1.0, 0.27).from(0.0)
	await unfold.finished

func play_svetik_page_scene() -> void:
	page_scene_playing = true
	var dialogue = get_tree().current_scene.get_node_or_null("DialogueManager")
	if dialogue != null:
		var previous_layer: int = dialogue.layer
		dialogue.layer = get_canvas_layer_node().layer + 1
		dialogue.show_dialogue("Михаил", "Куда делись мои записи?")
		await dialogue.dialogue_closed
		history_text.text = "Эту скукотищу незачем записывать. Теперь дневник веду я.\n\nСветик"
		history_text.visible_ratio = 0.0
		var pen := create_tween()
		pen.tween_property(history_text, "visible_ratio", 1.0, 1.25)
		dialogue.show_dialogue("Светик", "Смотри на правую страницу. Видишь? И даже чернила не понадобились!")
		await dialogue.dialogue_closed
		pen.kill()
		history_text.visible_ratio = 1.0
		dialogue.layer = previous_layer
		# The dialogue releases movement, but the diary is still open.
		if is_instance_valid(locked_player):
			locked_player.can_move = false

	if history_pages == [""]:
		history_pages.clear()
	history_pages.insert(0, history_text.text if not history_text.text.is_empty() else "Теперь дневник веду я. Светик")
	history_page_index = 0
	GameState.diary_svetik_intro_seen = true
	page_scene_playing = false
	_update_pages()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("open_diary") and not event.is_echo():
		if _is_editing_text() or (not visible and _is_dialogue_active()):
			return
		if not visible and not GameState.get_flag("bedroom_diary_taken"):
			if not GameState.can_save() or not active_quests.any(func(q): return q.title == GameState.featured):
				return
			preview_task(GameState.featured)
		else:
			toggle_diary()
		get_viewport().set_input_as_handled()
		return

	if not visible:
		return

	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		close_diary()
		# Also consume Esc during an animation, while closing is blocked.
		get_viewport().set_input_as_handled()
		return

	if page_scene_playing and event.is_action("interact") and _is_dialogue_active():
		return

	# Keep gameplay windows from taking control while the diary owns movement.
	if event.is_action("chat") or event.is_action("inventory") or event.is_action("interact"):
		get_viewport().set_input_as_handled()

	if page_scene_playing or turning_page:
		return

	if event.is_action_pressed("interact") and not event.is_echo():
		close_diary()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo and GameState.diary_svetik_intro_seen:
		match event.keycode:
			KEY_LEFT: turn_history(-1)
			KEY_RIGHT: turn_history(1)
			KEY_A: turn_quests()
			_: return
		get_viewport().set_input_as_handled()
