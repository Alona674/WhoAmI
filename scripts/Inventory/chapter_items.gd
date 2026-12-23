class_name ChapterItems
extends RefCounted

const RULER_MATERIAL := preload("res://art/items/bedroom/ruler_cutout.tres")

# Item data is also used for the wardrobe-style loot cards and dropped objects.
const ITEMS := {
	"soap": ["Мыло", "Душистый кусок мыла из ванной.", "bathroom"],
	"toothbrush": ["Зубная щётка", "Щётка с деревянной ручкой.", "bathroom"],
	"plate": ["Тарелка", "Керамическая тарелка с цветочным узором.", "kitchen"],
	"ladle": ["Поварёшка", "Большая поварёшка с украшенной ручкой.", "kitchen"],
	"old_button": ["Старая пуговица", "Потёртая пуговица с узором по краю.", "corridor"],
	"paperclip": ["Скрепка", "Обычная металлическая скрепка.", "corridor"],
	"rubber_band": ["Резинка", "Тонкая резинка из заевшего ящика.", "corridor"],
	"toy_car": ["Игрушечная машинка", "Красная машинка с маленькими колёсами.", "corridor"],
	"red_drawer_key": ["Красный ключ", "Небольшой красный ключ от ящика комода.", "corridor"],
	"photo_album": ["Старый фотоальбом", "Семейный альбом в потёртом переплёте.", "corridor"],
	"secret_box": ["Секретная шкатулка", "На крышке девять поворотных фрагментов.", "bedroom"],
	"medallion": ["Медальон", "Медальон из тайника в шкатулке.", "bedroom"],
	"family_drawing": ["Детский рисунок семьи", "Михаил нарисовал себя рядом с мамой и папой.", "bedroom"],
	"pencil": ["Карандаш", "Красный карандаш с письменного стола.", "bedroom"],
	"ruler": ["Линейка", "Длинная деревянная линейка с делениями.", "bedroom"],
	"bent_fork": ["Погнутая вилка", "Зубцы погнулись, когда Михаил пытался достать коробку.", "bedroom"],
	"toy_robot": ["Игрушечный робот", "Маленький робот из коробки под кроватью.", "bedroom"],
	"jump_rope": ["Скакалка", "Плетёная скакалка с деревянными ручками.", "bedroom"],
}

# The medallion source includes a large transparent border.
static func icon_texture(id: String, path: String) -> Texture2D:
	var paper := "res://art/paper/" + id + ".tres"
	if id.is_valid_identifier() and ResourceLoader.exists(paper):
		return load(paper)
	var texture: Texture2D = load(path)
	if id != "medallion":
		return texture
	var cropped := AtlasTexture.new()
	cropped.atlas = texture
	cropped.region = Rect2(345, 132, 596, 815)
	return cropped

static func details(id: String) -> Dictionary:
	var entry: Array = ITEMS[id]
	var path := "res://art/paper/" + id + ".tres"
	return {"id": id, "name": entry[0], "description": entry[1], "icon_path": path, "texture": icon_texture(id, path)}

static func taken(id: String) -> bool:
	var drops: Dictionary = GameState.flags.get("chapter_item_drops", {})
	return GameState.get_flag("collected_" + id) or GameState.has_item(id) or drops.has(id)

static func take(id: String) -> void:
	if taken(id):
		return
	var item := details(id)
	GameState.set_flag("collected_" + id)
	InventoryManager.add_item(id, item.name, item.description, item.icon_path)

static func remaining(ids: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in ids:
		if not taken(id):
			result.append(details(id))
	return result

static func mat_for(texture: Texture2D) -> Material:
	if texture is AtlasTexture and texture.atlas.resource_path.ends_with("props.png"):
		var cut := ShaderMaterial.new()
		cut.shader = preload("res://scripts/effects/cutout.gdshader")
		return cut
	return null
