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


# ---------- Style « parchemin et bois » du combat (PNG de assets/interface_calcul) ----------

const IC := "res://assets/interface_calcul/numeria_"
const TEX_CARD := IC + "cadre_calcul_vierge.png"          # grand parchemin (question, popup)
const TEX_BAR := IC + "barre_message_vierge.png"          # bandeau parchemin (titre, messages)
const TEX_BOSS := IC + "panneau_boss_vierge.png"          # panneau en bois avec couronne
const TEX_ACTION := IC + "bouton_action_normal.png"       # bouton orange avec feuilles
const TEX_ACTION_OFF := IC + "bouton_action_desactive.png"
const TEX_PLANK := IC + "bouton_action_vierge.png"        # planche orange unie
const TEX_ANSWER := IC + "bouton_reponse_normal.png"
const TEX_ANSWER_HOVER := IC + "bouton_reponse_survole.png"
const TEX_ANSWER_PRESSED := IC + "bouton_reponse_presse.png"

const WOOD_OUTLINE := Color(0.33, 0.14, 0.03)
const BROWN_TEXT := Color(0.45, 0.24, 0.05)

static var _ui_textures := {}

## Charge un PNG, le réduit à l'échelle voulue (pour que les bordures gardent une taille
## raisonnable à l'écran et que la mémoire reste légère sur téléphone) et le garde en cache.
static func _ui_texture(texture_path: String, scale: float = 1.0) -> Texture2D:
	var key := "%s@%.3f" % [texture_path, scale]
	if _ui_textures.has(key):
		return _ui_textures[key]
	var img := Image.load_from_file(ProjectSettings.globalize_path(texture_path))
	if img == null:
		return load(texture_path)
	if scale != 1.0:
		img.resize(maxi(1, roundi(img.get_width() * scale)), maxi(1, roundi(img.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(img)
	_ui_textures[key] = tex
	return tex

## Cadre étirable : `margins` = (gauche, haut, droite, bas) en pixels APRÈS réduction,
## `content` = marges intérieures (gauche, haut, droite, bas) pour le texte.
static func _nine(texture_path: String, scale: float, margins: Vector4, content: Vector4, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = _ui_texture(texture_path, scale)
	s.texture_margin_left = margins.x
	s.texture_margin_top = margins.y
	s.texture_margin_right = margins.z
	s.texture_margin_bottom = margins.w
	s.content_margin_left = content.x
	s.content_margin_top = content.y
	s.content_margin_right = content.z
	s.content_margin_bottom = content.w
	s.modulate_color = tint
	return s

## Grand parchemin (carte du calcul, fenêtre de victoire).
static func parchment_style(pad: int = 0) -> StyleBoxTexture:
	return _nine(TEX_CARD, 0.65, Vector4(60, 62, 60, 52), Vector4(48 + pad, 66 + pad, 48 + pad, 46 + pad))

## Bandeau parchemin (titre de la zone, bulle du gardien, message).
static func bar_style(pad: int = 0) -> StyleBoxTexture:
	return _nine(TEX_BAR, 0.5, Vector4(44, 34, 44, 34), Vector4(40 + pad, 16 + pad, 40 + pad, 14 + pad))

## Panneau en bois à couronne (nom du gardien ou de la créature). À afficher à sa taille naturelle (345 × 174).
static func boss_panel_style() -> StyleBoxTexture:
	return _nine(TEX_BOSS, 0.55, Vector4(44, 41, 44, 33), Vector4(48, 54, 48, 38))

## Petite planche orange (plaque du mana).
static func wood_panel_style(pad: int = 0) -> StyleBoxTexture:
	return _nine(TEX_PLANK, 0.5, Vector4(24, 20, 24, 20), Vector4(28 + pad, 10 + pad, 28 + pad, 12 + pad))

static func action_style(state: String = "normal") -> StyleBoxTexture:
	var path := TEX_ACTION
	var tint := Color.WHITE
	match state:
		"hover": tint = Color(1.12, 1.08, 1.0)
		"pressed": tint = Color(0.78, 0.7, 0.66)
		"disabled": path = TEX_ACTION_OFF
	return _nine(path, 0.42, Vector4(26, 24, 26, 24), Vector4(26, 8, 26, 12), tint)

static func answer_style(state: String = "normal") -> StyleBoxTexture:
	var path := TEX_ANSWER
	match state:
		"hover": path = TEX_ANSWER_HOVER
		"pressed": path = TEX_ANSWER_PRESSED
	return _nine(path, 0.5, Vector4(28, 24, 28, 24), Vector4(20, 6, 20, 10))

static func _wood_text(b: Button, font_size: int) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", bold_font())
	b.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, CREAM)
	b.add_theme_color_override("font_disabled_color", Color(0.85, 0.85, 0.82))
	b.add_theme_color_override("font_outline_color", WOOD_OUTLINE)
	b.add_theme_constant_override("outline_size", maxi(3, font_size / 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

## Bouton d'action (QUITTER, INDICE, Rejouer…).
static func wood_button(text: String, font_size: int = 28) -> Button:
	var b := Button.new()
	b.text = text
	_wood_text(b, font_size)
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, action_style(state))
	return b

## Bouton de réponse (les quatre choix du calcul).
static func answer_button(font_size: int = 36) -> Button:
	var b := Button.new()
	_wood_text(b, font_size)
	b.add_theme_stylebox_override("normal", answer_style("normal"))
	b.add_theme_stylebox_override("hover", answer_style("hover"))
	b.add_theme_stylebox_override("pressed", answer_style("pressed"))
	b.add_theme_stylebox_override("disabled", answer_style("normal"))
	return b
