class_name EvoUiStyle
extends RefCounted

# ==============================================================================
# Obsidian Atlas — Dark Cartographic Glass Design System
# ==============================================================================

# Surface Elevation Palette
const BG_GLASS_BASE := Color("#0C1118E0")
const BG_SURFACE_CARD := Color("#131B26F0")
const BG_ELEVATED := Color("#1B2636F5")
const BG_MODAL_SHELL := Color("#0E151FF8")
const BG_BACKDROP := Color("#05080DAD")
const BG_INPUT := Color("#0B1017F0")

# Borders & Dividers
const BORDER_SUBTLE := Color("#233042CC")
const BORDER_DEFAULT := Color("#2F4057E0")
const BORDER_STRONG := Color("#465D7BFF")

# Accents
const ACCENT_BRASS := Color("#D4A959")
const ACCENT_GOLD_BRIGHT := Color("#F2C97D")
const ACCENT_BRASS_DARK := Color("#8A6B2F")

# Text Hierarchy
const TEXT_PRIMARY := Color("#F3F6FA")
const TEXT_SECONDARY := Color("#A5B4C7")
const TEXT_MUTED := Color("#708198")
const TEXT_ON_ACCENT := Color("#0E141C")
const TEXT_MESSAGE_WARM := Color("#F2E5C9")

# Map Message Parchment Tokens (Dual-Contrast Layer 4B)
const BG_MSG_PARCHMENT := Color("#F5EFE0F5")
const BG_MSG_PARCHMENT_DIM := Color("#E8E1D19E")
const TEXT_MSG_INK := Color("#1B2432")
const TEXT_MSG_INK_DIM := Color("#2B3647B8")
const BORDER_MSG_PARCHMENT := Color("#C9BEA6E6")

# Semantic Status Colors
const STATUS_OK := Color("#22C55E")
const STATUS_WARN := Color("#F2AE2E")
const STATUS_DANGER := Color("#E64553")
const STATUS_INFO := Color("#38BDF8")
const STATUS_CULTURE := Color("#A855F7")

# Delegated Single Source of Truth Palettes (Layer 0 EvoVisualPalette)
const BIOME_COLORS: Dictionary = EvoVisualPalette.BIOME_COLORS
const FACTION_SLOT_COLORS: Dictionary = EvoVisualPalette.FACTION_SLOT_COLORS
const LENS_COLORS: Dictionary = EvoVisualPalette.LENS_COLORS

# Radius & Typography Scale
const RADIUS_SM := 5
const RADIUS_MD := 8
const RADIUS_LG := 11
const RADIUS_PILL := 999

const FONT_SIZE_XS := 11
const FONT_SIZE_SM := 12
const FONT_SIZE_MD := 13
const FONT_SIZE_LG := 15
const FONT_SIZE_XL := 18

static var _cached_theme: Theme = null
static var _cached_display_font: Font = null
static var _cached_ui_font: Font = null
static var _cached_ui_semibold_font: Font = null
static var _cached_mono_font: Font = null
static var _stylebox_cache: Dictionary = {}


static func clear_cache() -> void:
	_cached_theme = null
	_cached_display_font = null
	_cached_ui_font = null
	_cached_ui_semibold_font = null
	_cached_mono_font = null
	_stylebox_cache.clear()


# ==============================================================================
# Typography (Cached SystemFont Stacks)
# ==============================================================================

static func _make_system_font(families: PackedStringArray, weight: int) -> Font:
	var sf := SystemFont.new()
	sf.font_names = families
	sf.font_weight = weight
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return sf


static func get_display_font() -> Font:
	if _cached_display_font == null:
		_cached_display_font = _make_system_font(PackedStringArray([
			"IBM Plex Serif",
			"Lato",
			"Liberation Serif",
			"DejaVu Serif",
			"Noto Color Emoji",
			"serif"
		]), 600)
	return _cached_display_font


static func get_ui_font() -> Font:
	if _cached_ui_font == null:
		_cached_ui_font = _make_system_font(PackedStringArray([
			"IBM Plex Sans",
			"Lato",
			"Liberation Sans",
			"DejaVu Sans",
			"Noto Color Emoji",
			"sans-serif"
		]), 400)
	return _cached_ui_font


static func get_ui_semibold_font() -> Font:
	if _cached_ui_semibold_font == null:
		_cached_ui_semibold_font = _make_system_font(PackedStringArray([
			"IBM Plex Sans",
			"Lato",
			"Liberation Sans",
			"DejaVu Sans",
			"Noto Color Emoji",
			"sans-serif"
		]), 600)
	return _cached_ui_semibold_font


static func get_mono_font() -> Font:
	if _cached_mono_font == null:
		_cached_mono_font = _make_system_font(PackedStringArray([
			"IBM Plex Mono",
			"DM Mono",
			"Liberation Mono",
			"DejaVu Sans Mono",
			"Noto Color Emoji",
			"monospace"
		]), 500)
	return _cached_mono_font


# ==============================================================================
# Core Theme
# ==============================================================================

static func get_theme() -> Theme:
	if _cached_theme == null:
		_cached_theme = build_theme()
	return _cached_theme


static func build_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = get_ui_font()
	theme.default_font_size = FONT_SIZE_SM

	var btn_normal := make_button_style(BG_ELEVATED, BORDER_DEFAULT, 1, 10, 5)
	var btn_hover := make_button_style(Color("#253449F8"), BORDER_STRONG, 1, 10, 5)
	var btn_pressed := make_button_style(Color("#121A26FA"), ACCENT_BRASS, 1, 10, 5)
	var btn_disabled := make_button_style(Color("#121A2490"), Color("#23304280"), 1, 10, 5)
	var btn_focus := make_button_style(Color("#223044F8"), ACCENT_BRASS, 2, 10, 5)

	for cls in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", cls, btn_normal)
		theme.set_stylebox("hover", cls, btn_hover)
		theme.set_stylebox("pressed", cls, btn_pressed)
		theme.set_stylebox("disabled", cls, btn_disabled)
		theme.set_stylebox("focus", cls, btn_focus)
		theme.set_color("font_color", cls, TEXT_PRIMARY)
		theme.set_color("font_hover_color", cls, ACCENT_GOLD_BRIGHT)
		theme.set_color("font_pressed_color", cls, ACCENT_GOLD_BRIGHT)
		theme.set_color("font_focus_color", cls, TEXT_PRIMARY)
		theme.set_color("font_disabled_color", cls, TEXT_MUTED)
		theme.set_font_size("font_size", cls, FONT_SIZE_SM)

	theme.set_color("font_color", "CheckBox", TEXT_PRIMARY)
	theme.set_color("font_hover_color", "CheckBox", ACCENT_GOLD_BRIGHT)
	theme.set_color("font_pressed_color", "CheckBox", TEXT_PRIMARY)
	theme.set_color("font_hover_pressed_color", "CheckBox", ACCENT_GOLD_BRIGHT)
	theme.set_font_size("font_size", "CheckBox", FONT_SIZE_SM)

	theme.set_color("font_color", "Label", TEXT_PRIMARY)
	theme.set_font_size("font_size", "Label", FONT_SIZE_SM)

	theme.set_color("default_color", "RichTextLabel", TEXT_PRIMARY)
	theme.set_font_size("normal_font_size", "RichTextLabel", FONT_SIZE_SM)

	theme.set_stylebox("panel", "TooltipPanel", style_tooltip_panel())
	theme.set_color("font_color", "TooltipLabel", TEXT_PRIMARY)
	theme.set_font_size("font_size", "TooltipLabel", FONT_SIZE_SM)

	theme.set_stylebox("panel", "PanelContainer", make_card_panel())

	var popup_hover := make_button_style(Color(ACCENT_BRASS, 0.22), Color(ACCENT_BRASS, 0.65), 1, 8, 4)
	theme.set_stylebox("panel", "PopupMenu", make_elevated_panel(6, 6, RADIUS_MD))
	theme.set_stylebox("hover", "PopupMenu", popup_hover)
	theme.set_color("font_color", "PopupMenu", TEXT_PRIMARY)
	theme.set_color("font_hover_color", "PopupMenu", ACCENT_GOLD_BRIGHT)
	theme.set_color("font_disabled_color", "PopupMenu", TEXT_MUTED)
	theme.set_font_size("font_size", "PopupMenu", FONT_SIZE_SM)

	var input_normal := make_button_style(BG_INPUT, BORDER_DEFAULT, 1, 8, 5)
	var input_focus := make_button_style(BG_INPUT, ACCENT_BRASS, 1, 8, 5)
	for cls in ["LineEdit", "TextEdit"]:
		theme.set_stylebox("normal", cls, input_normal)
		theme.set_stylebox("focus", cls, input_focus)
		theme.set_color("font_color", cls, TEXT_PRIMARY)
		theme.set_color("font_placeholder_color", cls, TEXT_MUTED)
		theme.set_color("caret_color", cls, ACCENT_GOLD_BRIGHT)
		theme.set_color("selection_color", cls, Color(ACCENT_BRASS, 0.35))
		theme.set_font_size("font_size", cls, FONT_SIZE_SM)

	theme.set_stylebox("background", "ProgressBar", make_progress_bg())
	theme.set_stylebox("fill", "ProgressBar", make_progress_fill(ACCENT_BRASS))
	theme.set_color("font_color", "ProgressBar", TEXT_PRIMARY)
	theme.set_font_size("font_size", "ProgressBar", FONT_SIZE_XS)

	var slider_track := _make_flat_box(BG_INPUT, BORDER_DEFAULT, 1, 3, 0, 0)
	slider_track.content_margin_top = 3
	slider_track.content_margin_bottom = 3
	theme.set_stylebox("slider", "HSlider", slider_track)
	theme.set_stylebox("grabber_area", "HSlider", _make_flat_box(ACCENT_BRASS, Color.TRANSPARENT, 0, 3, 0, 0))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _make_flat_box(ACCENT_GOLD_BRIGHT, Color.TRANSPARENT, 0, 3, 0, 0))

	var tab_unselected := _make_flat_box(Color(0.0, 0.0, 0.0, 0.0), Color.TRANSPARENT, 0, RADIUS_SM, 10, 6)
	var tab_hovered := _make_flat_box(Color("#1B2636AA"), Color.TRANSPARENT, 0, RADIUS_SM, 10, 6)
	var tab_selected := _make_flat_box(Color("#1B2636E8"), ACCENT_BRASS, 0, RADIUS_SM, 10, 6)
	tab_selected.border_width_bottom = 2
	theme.set_stylebox("tab_unselected", "TabBar", tab_unselected)
	theme.set_stylebox("tab_hovered", "TabBar", tab_hovered)
	theme.set_stylebox("tab_selected", "TabBar", tab_selected)
	theme.set_color("font_unselected_color", "TabBar", TEXT_SECONDARY)
	theme.set_color("font_hovered_color", "TabBar", TEXT_PRIMARY)
	theme.set_color("font_selected_color", "TabBar", ACCENT_GOLD_BRIGHT)
	theme.set_font("font", "TabBar", get_ui_semibold_font())
	theme.set_font_size("font_size", "TabBar", FONT_SIZE_SM)

	theme.set_stylebox("separator", "HSeparator", make_divider_style(true))
	theme.set_stylebox("separator", "VSeparator", make_divider_style(false))

	var sb_track := _make_flat_box(Color("#0A0F1680"), Color.TRANSPARENT, 0, 4, 2, 2)
	var sb_grabber := _make_flat_box(Color("#3B4E68CC"), Color.TRANSPARENT, 0, 4, 3, 3)
	var sb_grabber_hl := _make_flat_box(Color(ACCENT_BRASS, 0.85), Color.TRANSPARENT, 0, 4, 3, 3)
	for sb_cls in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", sb_cls, sb_track)
		theme.set_stylebox("grabber", sb_cls, sb_grabber)
		theme.set_stylebox("grabber_highlight", sb_cls, sb_grabber_hl)
		theme.set_stylebox("grabber_pressed", sb_cls, sb_grabber_hl)

	return theme


# ==============================================================================
# Anti-Aliased StyleBoxFlat Factories
# ==============================================================================

static func _make_flat_box(
	bg: Color,
	border: Color,
	border_w: int,
	radius: int,
	pad_h: int,
	pad_v: int
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	box.anti_aliasing_size = 1.0
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	return box


static func make_glass_panel(pad_h: int = 10, pad_v: int = 8, radius: int = RADIUS_LG) -> StyleBoxFlat:
	var key := "glass:%d:%d:%d" % [pad_h, pad_v, radius]
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := _make_flat_box(BG_GLASS_BASE, BORDER_DEFAULT, 1, radius, pad_h, pad_v)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	box.shadow_size = 12
	box.shadow_offset = Vector2(0, 4)
	_stylebox_cache[key] = box
	return box


static func make_card_panel(
	pad_h: int = 10,
	pad_v: int = 8,
	radius: int = RADIUS_MD,
	accent_left: Color = Color.TRANSPARENT
) -> StyleBoxFlat:
	var key := "card:%d:%d:%d:%s" % [pad_h, pad_v, radius, accent_left.to_html()]
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box: StyleBoxFlat
	if accent_left == Color.TRANSPARENT:
		box = _make_flat_box(BG_SURFACE_CARD, BORDER_SUBTLE, 1, radius, pad_h, pad_v)
	else:
		box = _make_flat_box(Color("#151F2EF2"), accent_left.lerp(BORDER_SUBTLE, 0.12), 0, radius, pad_h, pad_v)
		box.border_width_left = 3
	_stylebox_cache[key] = box
	return box


static func make_quote_panel(pad_h: int = 10, pad_v: int = 6) -> StyleBoxFlat:
	var key := "quote:%d:%d" % [pad_h, pad_v]
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := _make_flat_box(Color("#1A1F28F2"), ACCENT_BRASS, 0, RADIUS_SM, pad_h, pad_v)
	box.border_width_left = 2
	_stylebox_cache[key] = box
	return box


static func get_parchment_ink_color(accent: Color) -> Color:
	var c := accent
	if c.s > 0.25:
		c = Color.from_hsv(c.h, clampf(maxf(c.s, 0.74), 0.0, 0.92), minf(c.v, 0.56), 1.0)
	else:
		c = Color.from_hsv(c.h, c.s, minf(c.v, 0.34), 1.0)
	var lin := c.srgb_to_linear()
	var lum := 0.2126 * lin.r + 0.7152 * lin.g + 0.0722 * lin.b
	if lum > 0.105:
		var scale := pow(0.105 / lum, 0.4545)
		c = Color(c.r * scale, c.g * scale, c.b * scale, 1.0)
	return c


static func make_elevated_panel(pad_h: int = 10, pad_v: int = 8, radius: int = RADIUS_SM) -> StyleBoxFlat:
	var key := "elev:%d:%d:%d" % [pad_h, pad_v, radius]
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := _make_flat_box(BG_ELEVATED, BORDER_STRONG, 1, radius, pad_h, pad_v)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	box.shadow_size = 8
	box.shadow_offset = Vector2(0, 3)
	_stylebox_cache[key] = box
	return box


static func make_modal_panel(pad: int = 16) -> StyleBoxFlat:
	var key := "modal:%d" % pad
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := _make_flat_box(BG_MODAL_SHELL, Color(ACCENT_BRASS, 0.55), 1, 12, pad, pad)
	box.border_width_top = 2
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	box.shadow_size = 24
	box.shadow_offset = Vector2(0, 8)
	_stylebox_cache[key] = box
	return box


static func make_pill_style(
	tint: Color,
	border_alpha: float = 0.65,
	pad_h: int = 8,
	pad_v: int = 2
) -> StyleBoxFlat:
	var key := "pill:%s:%.2f:%d:%d" % [tint.to_html(), border_alpha, pad_h, pad_v]
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var bg := Color(tint.r, tint.g, tint.b, 0.18)
	var border := Color(tint.r, tint.g, tint.b, border_alpha)
	var box := _make_flat_box(bg, border, 1, RADIUS_PILL, pad_h, pad_v)
	_stylebox_cache[key] = box
	return box


static func make_divider_style(horizontal: bool = true) -> StyleBoxFlat:
	var key := "divider:%s" % str(horizontal)
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := StyleBoxFlat.new()
	box.bg_color = BORDER_SUBTLE
	if horizontal:
		box.content_margin_top = 1
		box.content_margin_bottom = 0
	else:
		box.content_margin_left = 1
		box.content_margin_right = 0
	_stylebox_cache[key] = box
	return box


static func make_progress_bg(radius: int = 4) -> StyleBoxFlat:
	var key := "prog_bg:%d" % radius
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := _make_flat_box(BG_INPUT, BORDER_SUBTLE, 1, radius, 0, 0)
	_stylebox_cache[key] = box
	return box


static func make_progress_fill(fill_color: Color, radius: int = 4) -> StyleBoxFlat:
	var key := "prog_fill:%s:%d" % [fill_color.to_html(), radius]
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := _make_flat_box(fill_color, Color.TRANSPARENT, 0, radius, 0, 0)
	_stylebox_cache[key] = box
	return box


static func style_tooltip_panel() -> StyleBoxFlat:
	var key := "tooltip"
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := _make_flat_box(BG_ELEVATED, Color(ACCENT_BRASS, 0.65), 1, 6, 10, 6)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	box.shadow_size = 8
	box.shadow_offset = Vector2(0, 3)
	_stylebox_cache[key] = box
	return box


static func make_button_style(
	bg: Color,
	border: Color,
	border_width: int = 1,
	padding_h: int = 8,
	padding_v: int = 4,
	border_left: int = -1
) -> StyleBoxFlat:
	var key := "btn:%s:%s:%d:%d:%d:%d" % [bg.to_html(), border.to_html(), border_width, padding_h, padding_v, border_left]
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := _make_flat_box(bg, border, border_width, RADIUS_SM, padding_h, padding_v)
	if border_left >= 0:
		box.border_width_left = border_left
	_stylebox_cache[key] = box
	return box


# ==============================================================================
# Clean Control Styling Helpers
# ==============================================================================

static func style_button(btn: Button, variant: String = "secondary") -> void:
	if btn.has_meta("_evo_btn_variant") and str(btn.get_meta("_evo_btn_variant")) == variant:
		return
	btn.set_meta("_evo_btn_variant", variant)
	match variant:
		"primary":
			btn.add_theme_stylebox_override("normal", make_button_style(ACCENT_BRASS, ACCENT_GOLD_BRIGHT, 1, 12, 5))
			btn.add_theme_stylebox_override("hover", make_button_style(ACCENT_GOLD_BRIGHT, Color("#FFF4D6"), 1, 12, 5))
			btn.add_theme_stylebox_override("pressed", make_button_style(ACCENT_BRASS_DARK, ACCENT_BRASS, 1, 12, 5))
			btn.add_theme_stylebox_override("focus", make_button_style(ACCENT_BRASS, Color("#FFF4D6"), 2, 12, 5))
			btn.add_theme_color_override("font_color", TEXT_ON_ACCENT)
			btn.add_theme_color_override("font_hover_color", TEXT_ON_ACCENT)
			btn.add_theme_color_override("font_pressed_color", TEXT_PRIMARY)
			btn.add_theme_font_override("font", get_ui_semibold_font())
			btn.add_theme_font_size_override("font_size", FONT_SIZE_SM)
		"ghost":
			btn.add_theme_stylebox_override("normal", make_button_style(Color(0.0, 0.0, 0.0, 0.0), Color.TRANSPARENT, 0, 8, 4))
			btn.add_theme_stylebox_override("hover", make_button_style(Color("#1E2B3CCC"), BORDER_SUBTLE, 1, 8, 4))
			btn.add_theme_stylebox_override("pressed", make_button_style(Color("#121A26EE"), BORDER_DEFAULT, 1, 8, 4))
			btn.add_theme_stylebox_override("focus", make_button_style(Color("#1E2B3CCC"), ACCENT_BRASS, 1, 8, 4))
			btn.add_theme_color_override("font_color", TEXT_SECONDARY)
			btn.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
			btn.add_theme_color_override("font_pressed_color", ACCENT_GOLD_BRIGHT)
			btn.add_theme_font_override("font", get_ui_font())
			btn.add_theme_font_size_override("font_size", FONT_SIZE_SM)
		"active":
			var active_norm := make_button_style(Color(ACCENT_BRASS, 0.22), ACCENT_BRASS, 2, 10, 5)
			var active_hov := make_button_style(Color(ACCENT_BRASS, 0.30), ACCENT_GOLD_BRIGHT, 2, 10, 5)
			btn.add_theme_stylebox_override("normal", active_norm)
			btn.add_theme_stylebox_override("hover", active_hov)
			btn.add_theme_stylebox_override("pressed", active_norm)
			btn.add_theme_stylebox_override("focus", active_hov)
			btn.add_theme_color_override("font_color", ACCENT_GOLD_BRIGHT)
			btn.add_theme_color_override("font_hover_color", Color("#FFF4D6"))
			btn.add_theme_color_override("font_pressed_color", ACCENT_GOLD_BRIGHT)
			btn.add_theme_font_override("font", get_ui_semibold_font())
			btn.add_theme_font_size_override("font_size", FONT_SIZE_SM)
		"danger":
			btn.add_theme_stylebox_override("normal", make_button_style(Color(STATUS_DANGER, 0.20), STATUS_DANGER, 1, 10, 5))
			btn.add_theme_stylebox_override("hover", make_button_style(Color(STATUS_DANGER, 0.34), Color("#FCA5A5"), 1, 10, 5))
			btn.add_theme_stylebox_override("pressed", make_button_style(Color("#7F1D1DEE"), STATUS_DANGER, 1, 10, 5))
			btn.add_theme_stylebox_override("focus", make_button_style(Color(STATUS_DANGER, 0.28), Color("#FCA5A5"), 2, 10, 5))
			btn.add_theme_color_override("font_color", Color("#FCA5A5"))
			btn.add_theme_color_override("font_hover_color", Color("#FEE2E2"))
			btn.add_theme_color_override("font_pressed_color", Color("#FEE2E2"))
			btn.add_theme_font_override("font", get_ui_semibold_font())
			btn.add_theme_font_size_override("font_size", FONT_SIZE_SM)
		_:
			btn.add_theme_stylebox_override("normal", make_button_style(BG_ELEVATED, BORDER_DEFAULT, 1, 10, 5))
			btn.add_theme_stylebox_override("hover", make_button_style(Color("#253449F8"), BORDER_STRONG, 1, 10, 5))
			btn.add_theme_stylebox_override("pressed", make_button_style(Color("#121A26FA"), ACCENT_BRASS, 1, 10, 5))
			btn.add_theme_stylebox_override("focus", make_button_style(Color("#223044F8"), ACCENT_BRASS, 2, 10, 5))
			btn.add_theme_color_override("font_color", TEXT_PRIMARY)
			btn.add_theme_color_override("font_hover_color", ACCENT_GOLD_BRIGHT)
			btn.add_theme_color_override("font_pressed_color", ACCENT_GOLD_BRIGHT)
			btn.add_theme_font_override("font", get_ui_font())
			btn.add_theme_font_size_override("font_size", FONT_SIZE_SM)


static func style_label(lbl: Label, role: String = "body") -> void:
	match role:
		"display":
			lbl.add_theme_font_override("font", get_display_font())
			lbl.add_theme_font_size_override("font_size", FONT_SIZE_XL)
			lbl.add_theme_color_override("font_color", ACCENT_GOLD_BRIGHT)
		"title":
			lbl.add_theme_font_override("font", get_display_font())
			lbl.add_theme_font_size_override("font_size", FONT_SIZE_LG)
			lbl.add_theme_color_override("font_color", TEXT_PRIMARY)
		"section":
			lbl.add_theme_font_override("font", get_ui_semibold_font())
			lbl.add_theme_font_size_override("font_size", FONT_SIZE_XS)
			lbl.add_theme_color_override("font_color", ACCENT_BRASS)
		"secondary":
			lbl.add_theme_font_override("font", get_ui_font())
			lbl.add_theme_font_size_override("font_size", FONT_SIZE_SM)
			lbl.add_theme_color_override("font_color", TEXT_SECONDARY)
		"muted":
			lbl.add_theme_font_override("font", get_ui_font())
			lbl.add_theme_font_size_override("font_size", FONT_SIZE_XS)
			lbl.add_theme_color_override("font_color", TEXT_MUTED)
		"mono":
			lbl.add_theme_font_override("font", get_mono_font())
			lbl.add_theme_font_size_override("font_size", FONT_SIZE_SM)
			lbl.add_theme_color_override("font_color", TEXT_PRIMARY)
		"kpi":
			lbl.add_theme_font_override("font", get_mono_font())
			lbl.add_theme_font_size_override("font_size", 16)
			lbl.add_theme_color_override("font_color", TEXT_PRIMARY)
		_:
			lbl.add_theme_font_override("font", get_ui_font())
			lbl.add_theme_font_size_override("font_size", FONT_SIZE_MD)
			lbl.add_theme_color_override("font_color", TEXT_PRIMARY)


static func style_option_button(opt: OptionButton) -> void:
	style_button(opt, "secondary")
	style_popup_menu(opt.get_popup())


static func style_line_edit(edit: Control) -> void:
	edit.add_theme_stylebox_override("normal", make_button_style(BG_INPUT, BORDER_DEFAULT, 1, 8, 5))
	edit.add_theme_stylebox_override("focus", make_button_style(BG_INPUT, ACCENT_BRASS, 1, 8, 5))
	edit.add_theme_color_override("font_color", TEXT_PRIMARY)
	edit.add_theme_color_override("font_placeholder_color", TEXT_MUTED)
	edit.add_theme_color_override("caret_color", ACCENT_GOLD_BRIGHT)
	edit.add_theme_font_override("font", get_ui_font())
	edit.add_theme_font_size_override("font_size", FONT_SIZE_SM)


static func style_tab_bar(tabs: TabBar) -> void:
	var tab_unselected := _make_flat_box(Color(0.0, 0.0, 0.0, 0.0), Color.TRANSPARENT, 0, RADIUS_SM, 10, 6)
	var tab_hovered := _make_flat_box(Color("#1B2636AA"), Color.TRANSPARENT, 0, RADIUS_SM, 10, 6)
	var tab_selected := _make_flat_box(Color("#1B2636E8"), ACCENT_BRASS, 0, RADIUS_SM, 10, 6)
	tab_selected.border_width_bottom = 2
	tabs.add_theme_stylebox_override("tab_unselected", tab_unselected)
	tabs.add_theme_stylebox_override("tab_hovered", tab_hovered)
	tabs.add_theme_stylebox_override("tab_selected", tab_selected)
	tabs.add_theme_color_override("font_unselected_color", TEXT_SECONDARY)
	tabs.add_theme_color_override("font_hovered_color", TEXT_PRIMARY)
	tabs.add_theme_color_override("font_selected_color", ACCENT_GOLD_BRIGHT)
	tabs.add_theme_font_override("font", get_ui_semibold_font())
	tabs.add_theme_font_size_override("font_size", FONT_SIZE_SM)


static func style_progress_bar(bar: ProgressBar, fill_color: Color) -> void:
	var key := fill_color.to_html()
	if bar.has_meta("_evo_progress_color") and str(bar.get_meta("_evo_progress_color")) == key:
		return
	bar.set_meta("_evo_progress_color", key)
	bar.add_theme_stylebox_override("background", make_progress_bg())
	bar.add_theme_stylebox_override("fill", make_progress_fill(fill_color))


static func style_popup_menu(popup: PopupMenu) -> void:
	popup.add_theme_stylebox_override("panel", make_elevated_panel(6, 6, RADIUS_MD))
	popup.add_theme_stylebox_override("hover", make_button_style(Color(ACCENT_BRASS, 0.22), Color(ACCENT_BRASS, 0.65), 1, 8, 4))
	popup.add_theme_color_override("font_color", TEXT_PRIMARY)
	popup.add_theme_color_override("font_hover_color", ACCENT_GOLD_BRIGHT)
	popup.add_theme_font_override("font", get_ui_font())
	popup.add_theme_font_size_override("font_size", FONT_SIZE_SM)


# ==============================================================================
# Delegated Semantic Palette & Domain Formatters (SSOT: EvoVisualPalette & EvoUiDomainMeta)
# ==============================================================================

static func tr_text(lang: String, es_text: String, en_text: String) -> String:
	return EvoUiDomainMeta.tr_text(lang, es_text, en_text)


static func get_interaction_color(event_type: String) -> Color:
	return EvoVisualPalette.get_interaction_color(event_type)


static func get_interaction_category(event_type: String) -> String:
	return EvoVisualPalette.get_interaction_category(event_type)


static func matches_interaction_filter(event_type: String, filter_id: String) -> bool:
	return EvoVisualPalette.matches_interaction_filter(event_type, filter_id)


static func get_interaction_tag(event_type: String) -> String:
	return EvoVisualPalette.get_interaction_tag(event_type)


static func get_interaction_callout(ev_type: String, lang: String = "es") -> Dictionary:
	return EvoVisualPalette.get_interaction_callout(ev_type, lang)


static func format_interaction_pill(ev_type: String, lang: String = "es") -> String:
	return EvoVisualPalette.format_interaction_pill(ev_type, lang)


static func get_event_type_label(event_type: String, lang: String = "es") -> String:
	return EvoVisualPalette.get_event_type_label(event_type, lang)


static func get_divergence_reason_label(reason: String, lang: String = "es") -> String:
	return EvoUiDomainMeta.get_divergence_reason_label(reason, lang)


static func get_biome_label(biome: String, lang: String = "es") -> String:
	return EvoUiDomainMeta.get_biome_label(biome, lang)


static func get_biome_color(biome: String) -> Color:
	return EvoVisualPalette.get_biome_color(biome)


static func get_vital_status_label(status: String, lang: String = "es") -> String:
	return EvoUiDomainMeta.get_vital_status_label(status, lang)


static func get_village_tier_label(
	population: int,
	lang: String = "es",
	merged_count: int = 0,
	defense_tier: int = 0,
	is_multi_hex: bool = false
) -> String:
	return EvoUiDomainMeta.get_village_tier_label(population, lang, merged_count, defense_tier, is_multi_hex)


static func get_defense_posture_label(posture: String, lang: String = "es") -> String:
	return EvoUiDomainMeta.get_defense_posture_label(posture, lang)
