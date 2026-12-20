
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

const CURL_SHADER := preload("res://scripts/effects/diary_curl.gdshader")
const OPEN_SHADER := preload("res://scripts/effects/book_open.gdshader")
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


func _ready() -> void:
	hide()
	
	page_turn.hide()
	page_turn_back.hide()

	page_turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_turn_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	torn_pages.hide()
	


	var handwriting := SystemFont.new()
	handwriting.font_names = PackedStringArray(["Segoe Print","Georgia"])
	for label in [quest_text,history_text]:
		label.add_theme_font_override("normal_font",handwriting)
		label.add_theme_font_size_override("normal_font_size",27)
		label.add_theme_color_override("default_color",Color("392c3f"))
	GameState.journal_changed.connect(_refresh_entry)
	history_text.bbcode_enabled = true
	quest_text.bbcode_enabled = true

	spread.texture = PAGES

	history_text.text = ""
	quest_text.text = ""

	_update_pages()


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
	show()
	history_page_index = maxi(0, history_pages.size() - 1)
	_update_pages()

	if not GameState.diary_svetik_intro_seen:
		page_scene_playing = true
		await _unfold()
		page_scene_playing = false
		if not GameState.svetik_has_appeared:
			history_text.text = "Страницы пусты. Из шкафа снова доносится стук."
			return
		var room := get_tree().current_scene
		if not room.has_method("can_talk_to_svetik") or room.can_talk_to_svetik():
			await play_svetik_page_scene()

func _refresh_entry() -> void:
	if visible and not page_scene_playing and not turning_page:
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


func close_diary() -> void:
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

	# Пока Светик не закончил переделывать дневник,
	# никаких игровых надписей на страницах нет.
	if not GameState.diary_svetik_intro_seen:
		return

	history_page_index = clampi(history_page_index, 0, history_pages.size()-1)
	var entry := history_pages[history_page_index]
	var footer := "\n\n[center]‹   %d / %d   ›[/center]" % [history_page_index+1,history_pages.size()]
	history_text.text = "[center][b]ЗАПИСКИ СВЕТИКА[/b][/center]\n\n" + entry + footer
	if quest_page_index == 0:
		quest_text.text = "[center][b]Активные задания[/b][/center]\n\n"

		for quest in active_quests:
			quest_text.text += "[b]" + quest["title"] + "[/b]\n"
			quest_text.text += quest["description"] + "\n\n"
	else:
		quest_text.text = "[center][b]Завершённые задания[/b][/center]\n\n"

		for quest in completed_quests:
			quest_text.text += "[b]" + quest["title"] + "[/b]\n"
			quest_text.text += quest["description"] + "\n\n"


func turn_history(direction: int) -> void:
	var new_index: int = history_page_index + direction

	if new_index < 0 or new_index >= history_pages.size():
		return

	history_page_index = new_index
	_update_pages()


func turn_quests() -> void:
	quest_page_index = 1 - quest_page_index
	_update_pages()


func _unfold() -> void:

	var cover := ShaderMaterial.new()
	cover.shader = OPEN_SHADER
	cover.set_shader_parameter("opening", 0.0)
	spread.material = cover
	var unfold := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	unfold.tween_property(cover, "shader_parameter/opening", 1.0, 0.62).from(0.0)
	await unfold.finished
	spread.material = null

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

	# Перелистывание клавиатурой
	if event is InputEventKey and event.pressed and not event.echo:
		if not GameState.diary_svetik_intro_seen:
			return

		if event.keycode == KEY_LEFT or event.keycode == KEY_RIGHT:
			_turn_towards(event.keycode == KEY_RIGHT)
			get_viewport().set_input_as_handled()

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not GameState.diary_svetik_intro_seen:
			return
		var left_edge := left_page.get_global_rect()
		var right_edge := right_page.get_global_rect()
		var edge_width := left_edge.size.x * 0.15
		left_edge.size.x = edge_width
		right_edge.position.x = right_edge.end.x - edge_width
		right_edge.size.x = edge_width
		if left_edge.has_point(event.position):
			_turn_towards(false)
		elif right_edge.has_point(event.position):
			var scrollbar := quest_text.get_v_scroll_bar()
			if scrollbar.is_visible_in_tree() and scrollbar.get_global_rect().has_point(event.position):
				return
			_turn_towards(true)
		else:
			return
		get_viewport().set_input_as_handled()


func _turn_towards(forward: bool) -> void:
	# Старые записи ← свежая запись и активные задания → завершённые задания.
	if quest_page_index == 1:
		if not forward:
			animate_page_turn(true)
	elif forward and history_page_index == history_pages.size() - 1:
		animate_page_turn(true)
	else:
		animate_page_turn(false, 1 if forward else -1)


func animate_page_turn(is_right: bool, history_direction: int = -1) -> void:
	if turning_page or not GameState.diary_svetik_intro_seen:
		return
	if not is_right:
		var next_index := history_page_index + history_direction
		if next_index < 0 or next_index >= history_pages.size():
			return

	turning_page = true

	var page: Control = right_page if is_right else left_page
	var overlay: TextureRect = page_turn_back if is_right else page_turn
	var paper := ShaderMaterial.new()
	paper.shader = CURL_SHADER
	paper.set_shader_parameter("right_page", is_right)
	var origin := (page.position - spread.position) / spread.size
	var extent := page.size / spread.size
	paper.set_shader_parameter("paper_rect", Vector4(origin.x, origin.y, extent.x, extent.y))
	overlay.material = paper
	overlay.show()

	# Fold away the old text, then uncover the new text on the return stroke.
	var turn := create_tween()
	turn.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	turn.tween_method(_set_curl.bind(paper), 0.0, 1.0, 0.26)
	if is_right:
		turn.tween_callback(turn_quests)
	else:
		turn.tween_callback(turn_history.bind(history_direction))
	turn.tween_method(_set_curl.bind(paper), 1.0, 0.0, 0.20)
	await turn.finished
	overlay.hide()
	overlay.material = null
	turning_page = false


func _set_curl(value: float, paper: ShaderMaterial) -> void:
	paper.set_shader_parameter("progress", value)
