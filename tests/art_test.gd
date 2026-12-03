extends SceneTree

func _initialize() -> void:
	var image := Image.new()
	var status := image.load_svg_from_string(FileAccess.get_file_as_string("res://assets/twin_spades.svg"))
	if status != OK:
		printerr("FAIL: could not render Twin Spades SVG, ", error_string(status))
		print("RESULT art: 1 checks, 1 failed")
		quit(1)
		return
	var width := image.get_width()
	var height := image.get_height()
	var size_ok := width == 500 and height == 700
	var delta := 0.0
	var mismatched := 0
	var half := height >> 1
	for y in half:
		for x in width:
			var a := image.get_pixel(x, y)
			var b := image.get_pixel(width - x - 1, height - y - 1)
			var error := maxf(absf(a.a - b.a), maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))))
			delta += error
			if error > 0.12:
				mismatched += 1
	var total := width * (height / 2.0)
	var mean := delta / total
	# Allow subpixel antialiasing and edge-color differences after SVG rendering.
	var symmetric := mean < 0.015 and mismatched / total < 0.01
	var failures := int(not size_ok) + int(not symmetric)
	print("Twin Spades: %dx%d (5:7), 180° mean pixel delta %.5f, %d pixels above tolerance" % [width, height, mean, mismatched])
	print("RESULT art: 2 checks, %d failed" % failures)
	quit(0 if failures == 0 else 1)
