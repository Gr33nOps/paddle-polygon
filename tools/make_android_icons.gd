extends SceneTree
## Renders the Android launcher icons from the SVGs:
##   godot --headless --path . --script res://tools/make_android_icons.gd
## (tools/ is hidden from Godot's import, so this reads the files directly.)

const OUT := "res://assets/art/android/"


func _initialize() -> void:
	_render("res://assets/art/icon.svg", 192, "icon_192.png")
	_render("res://tools/icon_foreground.svg", 432, "icon_foreground_432.png")
	_render("res://tools/icon_background.svg", 432, "icon_background_432.png")
	quit()


func _render(svg_path: String, pixels: int, file_name: String) -> void:
	var svg := FileAccess.get_file_as_bytes(svg_path)
	var image := Image.new()
	image.load_svg_from_buffer(svg, 1.0)
	var natural := float(image.get_width())
	image.load_svg_from_buffer(svg, pixels / natural)
	image.save_png(ProjectSettings.globalize_path(OUT + file_name))
	print(file_name, " ", image.get_size())
