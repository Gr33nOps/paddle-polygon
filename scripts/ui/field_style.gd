extends StyleBox
## The text box frame: a dark plate with cut corners and an even outline that
## meets itself cleanly at every corner (the same shape as the player tags).

const Shapes = preload("res://scripts/ui/shapes.gd")

var fill := Color.BLACK
var line := Color.WHITE
var line_width := 4.0
var cut := 18.0


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var outer := Shapes.cut_rect(rect, cut)
	Shapes.fill_rid(to_canvas_item, outer, line)
	# The plate, inset by the outline's width: grow() with a negative amount
	# keeps the cut corners mitred, so the outline is the same width all round.
	var plate := Shapes.grow(outer, -line_width)
	Shapes.fill_rid(to_canvas_item, plate, fill)
