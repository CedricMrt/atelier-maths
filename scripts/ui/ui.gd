extends RefCounted
## Petits outils pour construire l'interface par code (boutons, étiquettes, styles).

## Palette tirée du logo : fond bleu-vert, boutons orange, étoile dorée, chapeau violet.
const SKY_TOP := Color(0.035, 0.18, 0.24)
const SKY_BOTTOM := Color(0.06, 0.33, 0.36)
const BACKGROUND := SKY_TOP
const ORANGE := Color(1.0, 0.48, 0.10)
const GOLD := Color(0.98, 0.72, 0.14)
const CREAM := Color(1.0, 0.95, 0.88)
const DARK_TEXT := Color(0.07, 0.14, 0.25)
const DARK := DARK_TEXT
const TEAL := Color(0.13, 0.82, 0.76)
const NEUTRAL_BUTTON := Color(0.10, 0.25, 0.33)   # « Annuler », « Retour »…
const TILE := Color(0.04, 0.26, 0.31)             # cartes des joueurs
const SOFT_TEXT := Color(0.86, 0.96, 1.0)         # texte secondaire sur le fond

const FONT_BOLD := "res://assets/fonts/static/Fredoka-Bold.ttf"

static var _bold_font: Font = null


## Police de l'appli : Fredoka Bold. Si le fichier est absent ou pas encore importé,
## on se rabat sur la police du système mise en gras.
static func bold_font() -> Font:
	if _bold_font == null:
		if ResourceLoader.exists(FONT_BOLD):
			_bold_font = load(FONT_BOLD)
		else:
			var variation := FontVariation.new()
			variation.base_font = ThemeDB.fallback_font
			variation.variation_embolden = 0.7
			_bold_font = variation
	return _bold_font


## Fond de l'appli : dégradé bleu-vert du haut vers le bas. À placer en premier, en plein écran.
static func sky() -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, SKY_TOP)
	gradient.set_color(1, SKY_BOTTOM)

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(0.0, 1.0)

	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func flat(
	color: Color,
	radius: int = 24,
	border: int = 0,
	border_color: Color = Color.WHITE,
	shadow: bool = true,
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)

	if border > 0:
		style.set_border_width_all(border)
		style.border_color = border_color

	if shadow:
		style.shadow_color = Color(0, 0, 0, 0.35)
		style.shadow_size = 6
		style.shadow_offset = Vector2(0, 6)

	return style


static func style_button(target: Button, color: Color, radius: int = 24) -> void:
	var normal := flat(color, radius)
	var hover := flat(color.lightened(0.12), radius)
	var pressed := flat(color.darkened(0.2), radius, 0, Color.WHITE, false)
	var disabled := flat(color.darkened(0.45), radius, 0, Color.WHITE, false)

	for style in [normal, hover, pressed, disabled]:
		style.content_margin_left = 28
		style.content_margin_right = 28
		style.content_margin_top = 12
		style.content_margin_bottom = 12

	target.add_theme_stylebox_override("normal", normal)
	target.add_theme_stylebox_override("hover", hover)
	target.add_theme_stylebox_override("pressed", pressed)
	target.add_theme_stylebox_override("disabled", disabled)
	target.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func button(
	text: String,
	font_size: int = 32,
	color: Color = ORANGE,
	text_color: Color = Color.WHITE,
) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", bold_font())
	b.add_theme_font_size_override("font_size", font_size)

	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(color_name, text_color)

	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.5))
	style_button(b, color)
	return b


static func label(
	text: String,
	font_size: int = 32,
	color: Color = Color.WHITE,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER,
) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", bold_font())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


## Les enfants d'un bouton ne doivent pas intercepter les touches.
static func ignore_mouse(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE

	for child in node.get_children():
		ignore_mouse(child)


# ---------- Style « parchemin et bois » du combat ----------

const PANEL_PARCHMENT := "res://assets/images/ui/panel_parchment.png"
const PANEL_WOOD := "res://assets/images/ui/panel_wood.png"
const BUTTON_WOOD := "res://assets/images/ui/button_wood.png"
const BUTTON_WOOD_HOVER := "res://assets/images/ui/button_wood_hover.png"
const BUTTON_WOOD_PRESSED := "res://assets/images/ui/button_wood_pressed.png"
const BUTTON_WOOD_DISABLED := "res://assets/images/ui/button_wood_disabled.png"

static var _ui_textures := {}

static func _ui_texture(texture_path: String) -> Texture2D:
	if _ui_textures.has(texture_path):
		return _ui_textures[texture_path]
	var img := Image.load_from_file(ProjectSettings.globalize_path(texture_path))
	if img == null:
		return load(texture_path)
	var tex := ImageTexture.create_from_image(img)
	_ui_textures[texture_path] = tex
	return tex

static func _nine(texture_path: String, margin: int, content: int) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = _ui_texture(texture_path)
	s.texture_margin_left = margin
	s.texture_margin_top = margin
	s.texture_margin_right = margin
	s.texture_margin_bottom = margin
	s.content_margin_left = content
	s.content_margin_top = content
	s.content_margin_right = content
	s.content_margin_bottom = content
	return s

static func parchment_style(content: int = 22) -> StyleBoxTexture:
	return _nine(PANEL_PARCHMENT, 54, content)

static func wood_panel_style(content: int = 14) -> StyleBoxTexture:
	return _nine(PANEL_WOOD, 46, content)

static func wood_button_style(state: String = "normal") -> StyleBoxTexture:
	var path := BUTTON_WOOD
	match state:
		"hover": path = BUTTON_WOOD_HOVER
		"pressed": path = BUTTON_WOOD_PRESSED
		"disabled": path = BUTTON_WOOD_DISABLED
	var s := _nine(path, 30, 12)
	return s

static func wood_button(text: String, font_size: int = 28) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", bold_font())
	b.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, CREAM)
	b.add_theme_color_override("font_disabled_color", Color(0.72, 0.62, 0.50))
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, wood_button_style(state))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b
