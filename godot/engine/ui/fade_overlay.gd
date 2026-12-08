## FadeOverlay — Full-screen black fade for scene transitions.
##
## Add as a CanvasLayer (layer=99) child in main.tscn.
## Listens to EventBus.fade_screen(fade_in: bool, duration: float).
##   fade_in=true  → fade TO black (before scene swap)
##   fade_in=false → fade FROM black (after scene swap)

extends CanvasLayer

var _rect: ColorRect

func _ready() -> void:
	layer = 99  # Always on top of everything

	_rect = ColorRect.new()
	_rect.color = Color(0, 0, 0, 0)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)

	EventBus.fade_screen.connect(_on_fade_screen)

func _on_fade_screen(fade_in: bool, duration: float) -> void:
	var target_alpha: float = 1.0 if fade_in else 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_rect, "color:a", target_alpha, duration)
