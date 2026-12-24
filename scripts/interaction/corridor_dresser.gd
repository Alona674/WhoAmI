extends InteractableBase

const DRAWER_OPTIONS := [
	{"id": "top", "text": "Верхний ящик комода"},
	{"id": "bottom", "text": "Нижний ящик комода"}
]
@export var second_dresser := false
@onready var panel = get_parent().get_node("UILayer/ContainerPanel")
@onready var dialogue = get_parent().get_node("DialogueManager")

func interact() -> void:
	if second_dresser:
		_loot("Верхний ящик комода", ["red_drawer_key"])
		return
	var options: Array[Dictionary] = []
	options.assign(DRAWER_OPTIONS)
	match await ChapterChoice.choose(self, interaction_name, options):
		"top":
			_loot("Верхний ящик комода", ["old_button", "paperclip"])
		"bottom":
			await _open_bottom()

func _loot(title: String, ids: Array) -> void:
	panel.open_container(title, ChapterItems.remaining(ids))

func _open_bottom() -> void:
	if not GameState.get_flag("corridor_bottom_unlocked"):
		var options := ChapterChoice.owned({"red_drawer_key": "Красный ключ", "paperclip": "Скрепка"})
		if GameState.get_flag("burned_red_drawer_key"):
			options.append({"id":"spare","text":"Поддеть язычок замка изнутри через верхний ящик"})
		if options.is_empty():
			dialogue.show_dialogue("Михаил", "Закрыто. Нужно найти что-нибудь, чем можно открыть замок")
			return
		match await ChapterChoice.choose(self, "Чем открыть нижний ящик?", options):
			"red_drawer_key", "spare":
				GameState.set_flag("corridor_bottom_unlocked")
			"paperclip":
				if GameState.has_item("bent_fork"):
					GameState.set_flag("corridor_bottom_unlocked")
					GameState.journal_event("Миша отжал язычок погнутой вилкой и скрепкой. Замок сдался без ключа!")
				else:
					dialogue.show_dialogue("Михаил", "Нужен ещё крючок. Подойдёт погнутая вилка. Или поищу красный ключ в комоде у спальни.")
					return
			_:
				return
	_loot("Нижний ящик комода", ["photo_album"])
