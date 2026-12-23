extends Node

signal inventory_updated

# Добавили пустую строку "icon_path": "" по умолчанию ко всем известным предметам
const KNOWN_ITEMS := {
	"greed_book": {"name": "Книга об Алчности", "description": "На обложке тёплое золотое тиснение.", "icon_path": "res://art/paper/greed_book.tres"},
	"yard_green_glass": {"name": "Зелёное стёклышко", "description": "Поднести к окну в спальне.", "icon_path": "res://art/paper/yard_green_glass.tres"},
	"yard_dark_feather": {"name": "Тёмное перо", "description": "Крепкий стержень и синий отлив.", "icon_path": "res://art/paper/yard_dark_feather.tres"},
	"yard_red_thread": {"name": "Катушка красной нитки", "description": "Прочная садовая нить для подвязки побегов.", "icon_path": "res://art/paper/yard_red_thread.tres"},
	"teddy": {"name": "Тедди", "description": "Друг Михаила с самого детства.", "icon_path": "res://art/paper/teddy.tres"},
	"chess_king": {"name": "Шахматный король", "description": "Шахматная фигура из шкафа.", "icon_path": "res://art/paper/chess_king.tres"},
	"super_weapon": {"name": "Супероружие", "description": "Сокровище из шкафа.", "icon_path": "res://art/paper/super_weapon.tres"},
	"evil_blaster": {"name": "Супер-пупер бластер", "description": "Сокровище из шкафа.", "icon_path": "res://art/paper/evil_blaster.tres"},
	"lighter": {"name": "Зажигалка", "description": "Зажигалка из шкафа.", "icon_path": "res://art/paper/lighter.tres"},
	"dirty_sock": {"name": "Грязный носок", "description": "Носок из корзины с бельём.", "icon_path": "res://art/paper/dirty_sock.tres"},
	"old_key": {"name": "Старый ключ","description": "Старый ключ, найденный в хлебнице. Интересно, от чего он?","icon_path": "res://art/paper/old_key.tres"},
	"kitchen_salt": {"name": "Соль","description": "Обычная соль. Мама искала её для ужина.","icon_path": "res://art/paper/kitchen_salt.tres"},
	"kitchen_sugar": {"name": "Сахар","description": "Сахар. Светик считает, что с ним ужин будет интереснее.","icon_path": "res://art/paper/kitchen_sugar.tres"}
}

var items: Array[Dictionary]:
	get:
		var result: Array[Dictionary] = []
		for item_id in GameState.inventory:
			var details: Dictionary = GameState.inventory_details.get(item_id, KNOWN_ITEMS.get(item_id, {}))
			var known: Dictionary = KNOWN_ITEMS.get(item_id, {})
			if ChapterItems.ITEMS.has(item_id) and (details.is_empty() or details.get("name") == item_id):
				details = ChapterItems.details(item_id)
			var icon_path: String = str(details.get("icon_path", ""))
			if icon_path.is_empty():
				icon_path = str(known.get("icon_path", ""))
			result.append({
				"id": item_id, 
				"name": details.get("name", item_id), 
				"description": details.get("description", ""),
				"icon_path": icon_path
			})
		return result


func _ready() -> void:
	GameState.inventory_updated.connect(func(): inventory_updated.emit())


# Добавили параметр icon_path
func add_item(item_id: String, item_name: String, description: String, icon_path: String = "") -> void:
	GameState.inventory_details[item_id] = {"name": item_name, "description": description, "icon_path": icon_path}
	if GameState.has_item(item_id):
		inventory_updated.emit()
	else:
		GameState.add_item(item_id)
		if GameState.svetik_has_appeared and item_id in ["chess_king", "evil_blaster", "super_weapon", "teddy", "secret_box", "red_drawer_key", "medallion", "yard_dark_feather", "yard_red_thread", "family_drawing"]:
			var key := "journal_pickup_" + item_id
			if not GameState.get_flag(key):
				GameState.set_flag(key)
				GameState.journal_event("Миша забрал находку — " + item_name + ".")


func remove_item(item_id: String) -> bool:
	if not GameState.has_item(item_id):
		return false
	GameState.remove_item(item_id)
	return true


# НОВАЯ ФУНКЦИЯ: Удаляет предмет по индексу из списка UI и возвращает его данные для спавна на пол
func remove_item_at(index: int) -> Dictionary:
	var current_items = items
	if index >= 0 and index < current_items.size():
		var removed_item = current_items[index]
		var item_id: String = removed_item["id"]
		GameState.remove_item(item_id)
		GameState.inventory_details.erase(item_id)
		GameState.set_flag("collected_" + item_id, false)
		return removed_item
	return {}


func has_item(item_id: String) -> bool:
	return GameState.has_item(item_id)
