
extends Control

@onready var story_text: RichTextLabel = $StoryText
@onready var continue_hint: Label = $ContinueHint
@onready var fade: ColorRect = $Fade

var current_page: int = 0
var transitioning: bool = false

var intro_pages: Array[String] = [
	"Всё начинается с воспоминаний...\n\nИногда самые обычные вещи хранят в себе истории,\nо которых мы давно забыли.",
	"Некоторые истории начинаются задолго до своего начала...\n\nЗа привычными событиями могут скрываться тайны, которые ждут своего часа.",
	"И у каждой тайны есть свой хранитель...\n\nТот, кто знает больше, чем кажется. Тот, кто может помочь найти ответы.",
    "Но это уже другая история...\n\nВ одном обычном доме жила обычная семья. Михаил задремал за шахматами. Ближе к вечеру его разбудил блик на стене. Маленькое пятнышко света юркнуло в шкаф."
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
