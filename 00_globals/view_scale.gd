extends Node
## Portrait phones draw the game at the phone's own width. The project is laid
## out for 640x480 ("viewport" stretch, aspect "expand"), which on a 390-wide
## phone held upright gave a 640 x ~1385 screen drawn at about 0.6x: the HUD,
## chat box and cards were tiny. In portrait the base becomes the CSS width
## (clamped to PORTRAIT_MIN_WIDTH..PORTRAIT_MAX_WIDTH), so a 390-wide phone gets a
## 390 x ~720 screen at 1:1 CSS pixels. Landscape and desktop keep 640x480.
## Screens that listen to size_changed lay themselves out again by themselves.

const PORTRAIT_MIN_WIDTH := 360.0
const PORTRAIT_MAX_WIDTH := 640.0

var _applying := false


## The content scale size for a window of `window` device pixels whose CSS size
## is `css` (equal to `window` off the web and on desktops).
static func base_size(window: Vector2, css: Vector2) -> Vector2i:
	var design := Vector2i(MobileSafeLayout.DESIGN_SIZE)
	if window.x <= 0.0 or window.y <= 0.0 or window.y <= window.x:
		return design
	var width := css.x if css.x > 0.0 else window.x
	var side := roundi(clampf(width, PORTRAIT_MIN_WIDTH, PORTRAIT_MAX_WIDTH))
	# Square: aspect "expand" then grows the height to fill the tall screen.
	return Vector2i(side, side)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size_changed.connect(apply)
	apply()


func apply() -> void:
	if _applying:
		return
	_applying = true
	var win := get_window()
	var size := Vector2(win.size)
	# Desktop windows: device pixels are the CSS size (and the display server's
	# own size can lag behind the Window's).
	var css := size
	if OS.has_feature("web") or OS.has_feature("mobile"):
		css = MobileSafeLayout.css_screen_size()
	var want := base_size(size, css)
	if win.content_scale_size != want:
		win.content_scale_size = want
		print("✅ ViewScale: base size ", want)
	_applying = false
