
extends Control

@onready var story_text: RichTextLabel = $StoryText
@onready var continue_hint: Label = $ContinueHint
@onready var fade: ColorRect = $Fade

var current_page: int = 0
var transitioning: bool = false

var intro_pages: Array[String] = [
	"Наш секрет\n\nМы с папой придумали, как звать друг друга через стену. Два коротких стука и один длинный. Если в ответ стучали так же, значит, можно входить.",
	"Мама тоже знала наш стук\n\nОна всегда ошибалась нарочно. Я открывал дверь, чтобы её поправить, а у неё за спиной уже был спрятан пирог.",
	"Сегодня мы с папой играли в шахматы\n\nЯ поставил белого короля на край доски. Из окна донёсся наш сигнал. Хотел встать, посмотреть, кто там…",
	"А проснулся уже в своей кровати\n\nНа стене дрожал золотой огонёк. Я протянул к нему руку. Он метнулся в шкаф и изнутри постучал мне в ответ."
]


func _ready() -> void:
	continue_hint.text = "Нажмите E, чтобы продолжить"
	story_text.modulate.a = 1.0
	continue_hint.modulate.a = 1.0
	fade.modulate.a = 0.0
	_show_page()


func _show_page() -> void:
	var parts := intro_pages[current_page].split("\n\n", true, 1)
	story_text.text = "[b]%s[/b]" % parts[0]
	if parts.size() > 1:
		story_text.append_text("\n\n" + parts[1])


func _input(event: InputEvent) -> void:
	if transitioning or not event.is_action_pressed("interact") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if current_page + 1 < intro_pages.size():
		current_page += 1
		_show_page()
		return
	transitioning = true
	await create_tween().tween_property(fade, "modulate:a", 1.0, 0.18).finished
	GameState.intro_fade_pending = true
	get_tree().change_scene_to_file("res://scenes/rooms/bedroom.tscn")
