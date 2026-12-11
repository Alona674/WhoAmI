extends InteractableBase

const PULL_LINES := [
	"Так... Что-то заело", "Ну давай же...", "Да что с тобой такое?",
	"Ещё разок... Ну пожалуйста!", "О! Получилось! Вот это я понимаю!"
]
const DRAWER_OPTIONS := [
	{"id": "top", "text": "Верхний ящик"},
	{"id": "middle", "text": "Средний ящик"},
	{"id": "bottom", "text": "Нижний ящик"}
]
@export var second_dresser := false
@onready var panel = get_parent().get_node("UILayer/ContainerPanel")
@onready var dialogue = get_parent().get_node("DialogueManager")
@onready var face: Sprite2D = get_node_or_null("MiddleDrawer/Front")

func _ready() -> void:
	if face != null:
		face.position.y = 14.0 if _attempts() >= 5 else 0.0

func _attempts() -> int:
	return int(GameState.flags.get("corridor_middle_pulls", 0))

func interact() -> void:
	if second_dresser:
		_loot("Верхний ящик второго комода", ["red_drawer_key"])
		return
	var options: Array[Dictionary] = []
	options.assign(DRAWER_OPTIONS)
	match await ChapterChoice.choose(self, interaction_name, options):
		"top":
			_loot("Верхний ящик первого комода", ["old_button", "paperclip"])
		"middle":
			await _pull_middle()
		"bottom":
			await _open_bottom()

func _loot(title: String, ids: Array) -> void:
	panel.open_container(title, ChapterItems.remaining(ids))

func _pull_middle() -> void:
	var attempts := _attempts()
	if attempts < PULL_LINES.size():
		GameState.flags["corridor_middle_pulls"] = attempts + 1
		var pull := create_tween()
		pull.tween_property(face, "position:y", 14.0 if attempts == 4 else 6.0, 0.12)
		if attempts < 4:
			pull.tween_property(face, "position:y", 0.0, 0.20)
		dialogue.show_dialogue("Михаил", PULL_LINES[attempts])
		await dialogue.dialogue_closed
		if attempts < 4:
			return
	_loot("Средний ящик первого комода", ["rubber_band", "toy_car"])

func _open_bottom() -> void:
	if not GameState.get_flag("corridor_bottom_unlocked"):
		var options := ChapterChoice.owned({"red_drawer_key": "Красный ключ", "paperclip": "Скрепка"})
		if options.is_empty():
			dialogue.show_dialogue("Михаил", "Закрыто. Нужно найти что-нибудь, чем можно открыть замок")
			return
		match await ChapterChoice.choose(self, "Чем открыть нижний ящик?", options):
			"red_drawer_key":
				GameState.set_flag("corridor_bottom_unlocked")
			"paperclip":
				dialogue.show_dialogue("Михаил", "Не-а. Скрепка тут не поможет. Нужен настоящий ключ")
				return
			_:
				return
	_loot("Нижний ящик первого комода", ["photo_album"])
