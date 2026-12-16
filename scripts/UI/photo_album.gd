extends ChapterView

const SPREAD := preload("res://art/items/corridor/album_open.png")
# Bounds of the two prints on the supplied 1774 × 887 spread.
const PHOTOS := [Rect2(168, 96, 698, 539), Rect2(1007, 46, 500, 772)]
var page := Control.new()
var enlarged: TextureRect

func _ready() -> void:
	design_size = Vector2(887, 510)
	super()
	canvas.add_child(page)
	picture(SPREAD, Rect2(0, 33, 887, 443.5), page)
	for i in range(PHOTOS.size()):
		var region: Rect2 = PHOTOS[i]
		var rect := Rect2(region.position / 2 + Vector2(0, 33), region.size / 2)
		var button := hotspot("Увеличить фотографию", rect, _zoom.bind(region))
		button.reparent(page, false)

func _zoom(region: Rect2) -> void:
	var photo := AtlasTexture.new()
	photo.atlas = SPREAD
	photo.region = region
	page.hide()
	enlarged = picture(photo, Rect2(Vector2.ZERO, design_size))
	close_button.text = "К альбому"
	_layout()

func close_view() -> void:
	if is_instance_valid(enlarged):
		enlarged.queue_free()
		enlarged = null
		page.show()
		close_button.text = "Закрыть"
		_layout()
	else:
		super()
