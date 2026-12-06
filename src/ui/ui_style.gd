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
const TEXT_PRIMARY := Color("#F1F5F9")
const TEXT_SECONDARY := Color("#94A3B8")
const TEXT_MUTED := Color("#64748B")
const TEXT_ON_ACCENT := Color("#0E141C")

# Semantic Status Colors
const STATUS_OK := Color("#22C55E")
const STATUS_WARN := Color("#F59E0B")
const STATUS_DANGER := Color("#EF4444")
const STATUS_INFO := Color("#38BDF8")
const STATUS_CULTURE := Color("#A855F7")

# Spacing, Radius & Typography Scale
const SPACE_XS := 4
const SPACE_SM := 8
const SPACE_MD := 12
const SPACE_LG := 16

const RADIUS_SM := 5
const RADIUS_MD := 8
const RADIUS_LG := 11
const RADIUS_PILL := 999

const FONT_SIZE_XS := 11
const FONT_SIZE_SM := 12
const FONT_SIZE_MD := 13
const FONT_SIZE_LG := 15
const FONT_SIZE_XL := 18

# Legacy Compatibility Aliases (for Wave 1 untouched HUD/modal files)
const COLOR_WOOD_BG := Color("#131B26")
const COLOR_WOOD_DARK := Color("#D4A959")
const COLOR_WOOD_LIGHT := Color("#1B2636")
const COLOR_WOOD_PLANK := Color("#0C1118")
const COLOR_GOLD_BEVEL := ACCENT_BRASS
const COLOR_GOLD_BRIGHT := ACCENT_GOLD_BRIGHT

const COLOR_PARCHMENT := Color("#131B26")
const COLOR_PARCHMENT_ALT := Color("#1B2636")
const COLOR_PARCHMENT_DARK := Color("#0B1017")
const COLOR_PARCHMENT_BORDER := Color("#2F4057")

const COLOR_SLOT_BG := Color("#172130")
const COLOR_SLOT_HOVER := Color("#223044")
const COLOR_SLOT_ACTIVE := Color("#2B2416")
const COLOR_SLOT_BORDER := Color("#374861")

const COLOR_BTN_NORMAL := Color("#1B2636")
const COLOR_BTN_HOVER := Color("#243347")
const COLOR_BTN_PRESSED := Color("#111923")
const COLOR_BTN_ACTIVE_BG := Color("#2B2416")
const COLOR_BTN_ACTIVE_BORDER := ACCENT_BRASS

const COLOR_INK := TEXT_PRIMARY
const COLOR_SEPIA := TEXT_SECONDARY
const COLOR_MUTED := TEXT_MUTED
const COLOR_CREAM_TEXT := TEXT_PRIMARY
const COLOR_GOLD_TEXT := ACCENT_GOLD_BRIGHT

const COLOR_GREEN_OK := STATUS_OK
const COLOR_AMBER_WARN := STATUS_WARN
const COLOR_GOLD_WARN := STATUS_WARN
const COLOR_RED_DANGER := STATUS_DANGER
const COLOR_BLUE_INFO := STATUS_INFO
const COLOR_PURPLE_CULTURE := STATUS_CULTURE

# Single Source of Truth — Semantic Interaction Palette (shared by UI & 3D World)
const INTERACTION_COLORS: Dictionary = {
	# Conflict
	"war": Color("#EF4444"),
	"conquer": Color("#EF4444"),
	"conflict": Color("#EF4444"),
	"siege": Color("#DC2626"),
	"raid": Color("#F97316"),
	"pillage": Color("#EA580C"),
	"betrayal": Color("#F43F5E"),
	"betray": Color("#F43F5E"),
	"revolt": Color("#FB7185"),
	"vendetta": Color("#E11D48"),
	"feud": Color("#E11D48"),
	"war_repelled": Color("#38BDF8"),
	"raid_repelled": Color("#38BDF8"),
	"fortify": Color("#0EA5E9"),
	"defense": Color("#0EA5E9"),
	"ally_support": Color("#60A5FA"),
	# Diplomacy
	"pact": Color("#10B981"),
	"accept_pact": Color("#10B981"),
	"diplomacy": Color("#10B981"),
	"offer_pact": Color("#34D399"),
	"aid": Color("#2DD4BF"),
	"cooperate": Color("#2DD4BF"),
	"truce": Color("#67E8F9"),
	"break_pact": Color("#FB923C"),
	"proposal_rejected": Color("#94A3B8"),
	"envoy": Color("#FCD34D"),
	"vassal": Color("#C084FC"),
	"walled_union": Color("#EAB308"),
	"union": Color("#EAB308"),
	"merge": Color("#EAB308"),
	"absorption": Color("#EAB308"),
	"offer_union": Color("#FACC15"),
	"accept_union": Color("#EAB308"),
	"unite": Color("#EAB308"),
	# Economy
	"trade": Color("#F59E0B"),
	"exchange": Color("#F59E0B"),
	"trade_blocked": Color("#B45309"),
	"tribute": Color("#D97706"),
	"demand_tribute": Color("#F59E0B"),
	"pay_tribute": Color("#D97706"),
	"symbiosis": Color("#14B8A6"),
	"economy": Color("#84CC16"),
	"harvest": Color("#22C55E"),
	"forage": Color("#22C55E"),
	"intensify": Color("#F59E0B"),
	"overexploit": Color("#EA580C"),
	# Ecology & Evolution
	"colonize": Color("#0EA5E9"),
	"settle": Color("#0EA5E9"),
	"migration": Color("#0EA5E9"),
	"migrate": Color("#0EA5E9"),
	"refugee_flight": Color("#38BDF8"),
	"city_split": Color("#F59E0B"),
	"epidemic": Color("#84CC16"),
	"epidemic_spread": Color("#A3E635"),
	"plague": Color("#84CC16"),
	"epidemic_recovered": Color("#06B6D4"),
	"famine": Color("#EA580C"),
	"tragedy_of_commons": Color("#D97706"),
	"extinction": Color("#B91C1C"),
	"total_extinction": Color("#991B1B"),
	"baldwin_trait": Color("#14B8A6"),
	"baldwin": Color("#14B8A6"),
	"cultural_innovation": Color("#A855F7"),
	"innovate": Color("#A855F7"),
	"cultural_schism": Color("#C084FC"),
	"cultural_loss": Color("#C2410C"),
	"allopatric_speciation": Color("#3B82F6"),
	"speciation": Color("#3B82F6"),
	"weather": Color("#7DD3FC"),
	"single_survivor": Color("#F2C97D"),
	"ecological_equilibrium": Color("#10B981"),
	"milestone": Color("#F2C97D"),
	"none": Color("#64748B")
}

const INTERACTION_CATEGORIES: Dictionary = {
	# Conflict
	"war": "conflict",
	"conquer": "conflict",
	"conflict": "conflict",
	"siege": "conflict",
	"raid": "conflict",
	"pillage": "conflict",
	"betrayal": "conflict",
	"betray": "conflict",
	"revolt": "conflict",
	"vendetta": "conflict",
	"feud": "conflict",
	"war_repelled": "conflict",
	"raid_repelled": "conflict",
	"fortify": "conflict",
	"defense": "conflict",
	"ally_support": "conflict",
	# Diplomacy
	"pact": "diplomacy",
	"offer_pact": "diplomacy",
	"accept_pact": "diplomacy",
	"diplomacy": "diplomacy",
	"aid": "diplomacy",
	"cooperate": "diplomacy",
	"truce": "diplomacy",
	"break_pact": "diplomacy",
	"proposal_rejected": "diplomacy",
	"envoy": "diplomacy",
	"vassal": "diplomacy",
	"walled_union": "diplomacy",
	"union": "diplomacy",
	"merge": "diplomacy",
	"absorption": "diplomacy",
	"offer_union": "diplomacy",
	"accept_union": "diplomacy",
	"unite": "diplomacy",
	# Economy
	"trade": "economy",
	"exchange": "economy",
	"trade_blocked": "economy",
	"tribute": "economy",
	"demand_tribute": "economy",
	"pay_tribute": "economy",
	"symbiosis": "economy",
	"economy": "economy",
	"harvest": "economy",
	"forage": "economy",
	"intensify": "economy",
	"overexploit": "economy",
	# Ecology & Evolution
	"colonize": "ecology",
	"settle": "ecology",
	"migration": "ecology",
	"migrate": "ecology",
	"refugee_flight": "ecology",
	"city_split": "ecology",
	"epidemic": "ecology",
	"epidemic_spread": "ecology",
	"plague": "ecology",
	"epidemic_recovered": "ecology",
	"famine": "ecology",
	"tragedy_of_commons": "ecology",
	"extinction": "ecology",
	"total_extinction": "ecology",
	"baldwin_trait": "ecology",
	"baldwin": "ecology",
	"cultural_innovation": "ecology",
	"innovate": "ecology",
	"cultural_schism": "ecology",
	"cultural_loss": "ecology",
	"allopatric_speciation": "ecology",
	"speciation": "ecology",
	"weather": "ecology",
	"single_survivor": "ecology",
	"ecological_equilibrium": "ecology",
	"milestone": "ecology"
}

const INTERACTION_TAGS: Dictionary = {
	"war": "WAR",
	"conquer": "WAR",
	"conflict": "WAR",
	"siege": "SGE",
	"raid": "RAD",
	"pillage": "PLG",
	"betrayal": "BTR",
	"betray": "BTR",
	"revolt": "RVL",
	"vendetta": "FUD",
	"feud": "FUD",
	"war_repelled": "REP",
	"raid_repelled": "REP",
	"fortify": "DEF",
	"defense": "DEF",
	"ally_support": "SUP",
	"pact": "PCT",
	"offer_pact": "OFR",
	"accept_pact": "PCT",
	"diplomacy": "DIP",
	"aid": "AID",
	"cooperate": "COP",
	"truce": "TRC",
	"break_pact": "BRK",
	"proposal_rejected": "REJ",
	"envoy": "ENV",
	"vassal": "VAS",
	"walled_union": "UNI",
	"union": "UNI",
	"merge": "UNI",
	"absorption": "ABS",
	"offer_union": "UNI",
	"accept_union": "UNI",
	"unite": "UNI",
	"trade": "TRD",
	"exchange": "TRD",
	"trade_blocked": "BLK",
	"tribute": "TRB",
	"demand_tribute": "TRB",
	"pay_tribute": "TRB",
	"symbiosis": "SYM",
	"economy": "ECO",
	"harvest": "HRV",
	"forage": "FOR",
	"intensify": "INT",
	"overexploit": "OVX",
	"colonize": "COL",
	"settle": "COL",
	"migration": "MIG",
	"migrate": "MIG",
	"refugee_flight": "REF",
	"city_split": "SPL",
	"epidemic": "EPI",
	"epidemic_spread": "EPI",
	"plague": "EPI",
	"epidemic_recovered": "IMM",
	"famine": "FAM",
	"tragedy_of_commons": "ECO",
	"extinction": "EXT",
	"total_extinction": "EXT",
	"baldwin_trait": "BLD",
	"baldwin": "BLD",
	"cultural_innovation": "INN",
	"innovate": "INN",
	"cultural_schism": "SCH",
	"cultural_loss": "LOS",
	"allopatric_speciation": "SPC",
	"speciation": "SPC",
	"weather": "WTH",
	"single_survivor": "HEG",
	"ecological_equilibrium": "EQL",
	"milestone": "MIL",
	"none": "IDL"
}

static var _cached_theme: Theme = null
static var _cached_display_font: Font = null
static var _cached_ui_font: Font = null
static var _cached_ui_semibold_font: Font = null
static var _cached_mono_font: Font = null
static var _icon_cache: Dictionary = {}
static var _stylebox_cache: Dictionary = {}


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

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_stylebox("focus", "Button", btn_focus)
	theme.set_color("font_color", "Button", TEXT_PRIMARY)
	theme.set_color("font_hover_color", "Button", ACCENT_GOLD_BRIGHT)
	theme.set_color("font_pressed_color", "Button", ACCENT_GOLD_BRIGHT)
	theme.set_color("font_focus_color", "Button", TEXT_PRIMARY)
	theme.set_color("font_disabled_color", "Button", TEXT_MUTED)
	theme.set_font_size("font_size", "Button", FONT_SIZE_SM)

	theme.set_stylebox("normal", "OptionButton", btn_normal)
	theme.set_stylebox("hover", "OptionButton", btn_hover)
	theme.set_stylebox("pressed", "OptionButton", btn_pressed)
	theme.set_stylebox("disabled", "OptionButton", btn_disabled)
	theme.set_stylebox("focus", "OptionButton", btn_focus)
	theme.set_color("font_color", "OptionButton", TEXT_PRIMARY)
	theme.set_color("font_hover_color", "OptionButton", ACCENT_GOLD_BRIGHT)
	theme.set_color("font_pressed_color", "OptionButton", ACCENT_GOLD_BRIGHT)
	theme.set_color("font_disabled_color", "OptionButton", TEXT_MUTED)
	theme.set_font_size("font_size", "OptionButton", FONT_SIZE_SM)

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
	var slider_fill := _make_flat_box(ACCENT_BRASS, Color.TRANSPARENT, 0, 3, 0, 0)
	theme.set_stylebox("slider", "HSlider", slider_track)
	theme.set_stylebox("grabber_area", "HSlider", slider_fill)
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

	var sep_h := make_divider_style(true)
	var sep_v := make_divider_style(false)
	theme.set_stylebox("separator", "HSeparator", sep_h)
	theme.set_stylebox("separator", "VSeparator", sep_v)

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
	var border := BORDER_SUBTLE if accent_left == Color.TRANSPARENT else accent_left.lerp(BORDER_SUBTLE, 0.25)
	var box := _make_flat_box(BG_SURFACE_CARD, border, 1, radius, pad_h, pad_v)
	if accent_left != Color.TRANSPARENT:
		box.border_width_left = 3
	_stylebox_cache[key] = box
	return box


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


# ==============================================================================
# Clean Control Styling Helpers
# ==============================================================================

static func style_panel(ctrl: Control, tier: String = "glass") -> void:
	match tier:
		"card":
			ctrl.add_theme_stylebox_override("panel", make_card_panel())
		"elevated":
			ctrl.add_theme_stylebox_override("panel", make_elevated_panel())
		"modal":
			ctrl.add_theme_stylebox_override("panel", make_modal_panel())
		_:
			ctrl.add_theme_stylebox_override("panel", make_glass_panel())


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
			btn.add_theme_stylebox_override("normal", _make_flat_box(Color(0.0, 0.0, 0.0, 0.0), Color.TRANSPARENT, 0, RADIUS_SM, 8, 4))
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
# Single Source of Truth — Semantic Interaction Palette
# ==============================================================================

static func get_interaction_color(event_type: String) -> Color:
	if INTERACTION_COLORS.has(event_type):
		return INTERACTION_COLORS[event_type] as Color
	return TEXT_SECONDARY


static func get_interaction_category(event_type: String) -> String:
	if INTERACTION_CATEGORIES.has(event_type):
		return str(INTERACTION_CATEGORIES[event_type])
	return "ecology"


static func matches_interaction_filter(event_type: String, filter_id: String) -> bool:
	if filter_id == "all" or filter_id == "":
		return true
	return get_interaction_category(event_type) == filter_id


static func get_interaction_tag(event_type: String) -> String:
	if INTERACTION_TAGS.has(event_type):
		return str(INTERACTION_TAGS[event_type])
	return "EVT"


static func get_event_type_color(event_type: String) -> Color:
	return get_interaction_color(event_type)


# ==============================================================================
# Domain Text & Label Formatters
# ==============================================================================

static func tr_text(lang: String, es_text: String, en_text: String) -> String:
	return en_text if lang == "en" else es_text


static func get_event_type_label(event_type: String, lang: String = "es") -> String:
	match event_type:
		"all":
			return tr_text(lang, "Todos", "All")
		"war", "conquer":
			return EvoI18n.t(lang, "event_war")
		"war_repelled":
			return tr_text(lang, "Guerra Repelida", "War Repelled")
		"raid_repelled":
			return tr_text(lang, "Saqueo Repelido", "Raid Repelled")
		"raid":
			return EvoI18n.t(lang, "event_raid")
		"pillage":
			return tr_text(lang, "Saqueo Rural", "Rural Pillage")
		"pact", "accept_pact":
			return EvoI18n.t(lang, "event_pact")
		"offer_pact":
			return tr_text(lang, "Oferta de Pacto", "Pact Offer")
		"break_pact":
			return tr_text(lang, "Pacto Roto", "Pact Broken")
		"betrayal", "betray":
			return EvoI18n.t(lang, "event_betrayal")
		"vendetta", "feud":
			return tr_text(lang, "Vendetta", "Feud")
		"revolt":
			return tr_text(lang, "Rebelión", "Revolt")
		"ally_support":
			return tr_text(lang, "Refuerzo Aliado", "Allied Support")
		"fortify", "defense":
			return EvoI18n.t(lang, "event_fortify")
		"merge":
			return EvoI18n.t(lang, "event_merge")
		"absorption":
			return tr_text(lang, "Absorción Urbana", "Urban Absorption")
		"offer_union":
			return tr_text(lang, "Propuesta de Unión", "Union Offer")
		"walled_union", "union":
			return tr_text(lang, "Unión Amurallada", "Walled Union")
		"colonize", "settle":
			return tr_text(lang, "Colonización", "Colonization")
		"refugee_flight":
			return tr_text(lang, "Huida de Refugiados", "Refugee Flight")
		"city_split":
			return tr_text(lang, "Escisión Urbana", "City Split")
		"trade", "exchange":
			return tr_text(lang, "Comercio", "Trade")
		"trade_blocked":
			return tr_text(lang, "Comercio Bloqueado", "Trade Blocked")
		"aid":
			return tr_text(lang, "Ayuda Alimentaria", "Food Aid")
		"envoy":
			return tr_text(lang, "Enviado Diplomático", "Diplomatic Envoy")
		"proposal_rejected":
			return tr_text(lang, "Propuesta Rechazada", "Proposal Rejected")
		"tribute", "pay_tribute":
			return EvoI18n.t(lang, "event_tribute")
		"demand_tribute":
			return tr_text(lang, "Exigencia de Tributo", "Tribute Demand")
		"vassal":
			return tr_text(lang, "Vasallaje", "Vassalage")
		"siege":
			return EvoI18n.t(lang, "event_siege")
		"baldwin_trait", "baldwin":
			return tr_text(lang, "Efecto Baldwin", "Baldwin Effect")
		"cultural_innovation":
			return tr_text(lang, "Innovación Cultural", "Cultural Innovation")
		"cultural_schism":
			return tr_text(lang, "Cisma Cultural", "Cultural Schism")
		"allopatric_speciation", "speciation":
			return tr_text(lang, "Especiación Alopátrica", "Allopatric Speciation")
		"symbiosis":
			return tr_text(lang, "Simbiosis", "Symbiosis")
		"tragedy_of_commons":
			return tr_text(lang, "Tragedia de los Comunes", "Tragedy of the Commons")
		"famine":
			return tr_text(lang, "Hambruna", "Famine")
		"cultural_loss":
			return tr_text(lang, "Pérdida Cultural", "Cultural Loss")
		"extinction":
			return tr_text(lang, "Extinción", "Extinction")
		"epidemic", "plague":
			return tr_text(lang, "Epidemia", "Epidemic")
		"epidemic_spread":
			return tr_text(lang, "Contagio Epidémico", "Epidemic Contagion")
		"epidemic_recovered":
			return tr_text(lang, "Inmunidad Adquirida", "Immunity Acquired")
		"weather":
			return tr_text(lang, "Cambio Climático", "Weather Shift")
		"total_extinction":
			return EvoI18n.t(lang, "chronicle.type.total_extinction")
		"single_survivor":
			return tr_text(lang, "Hegemonía Evolutiva", "Evolutionary Hegemony")
		"ecological_equilibrium":
			return tr_text(lang, "Equilibrio Ecológico", "Ecological Equilibrium")
	return event_type


static func get_divergence_reason_label(reason: String, lang: String = "es") -> String:
	match reason:
		"initial":
			return tr_text(lang, "Ancestral", "Ancestral")
		"allopatric_speciation":
			return tr_text(lang, "Especiación Alopátrica", "Allopatric Speciation")
		"baldwin_assimilation":
			return tr_text(lang, "Asimilación Baldwin", "Baldwin Assimilation")
		"cultural_schism":
			return tr_text(lang, "Cisma Cultural", "Cultural Schism")
	return reason


static func get_biome_label(biome: String, lang: String = "es") -> String:
	match biome:
		"tropical_forest":
			return tr_text(lang, "Bosque Tropical", "Tropical Forest")
		"savanna":
			return tr_text(lang, "Sabana", "Savanna")
		"arid_steppe":
			return tr_text(lang, "Estepa Árida", "Arid Steppe")
		"tundra":
			return tr_text(lang, "Tundra", "Tundra")
		"high_mountain":
			return tr_text(lang, "Alta Montaña", "High Mountain")
		"coastal_shallows":
			return tr_text(lang, "Bajíos Costeros", "Coastal Shallows")
		"ocean":
			return tr_text(lang, "Océano", "Ocean")
	return biome


static func get_biome_color(biome: String) -> Color:
	match biome:
		"tropical_forest":
			return Color("#10B981")
		"savanna":
			return Color("#F59E0B")
		"arid_steppe":
			return Color("#D97706")
		"tundra":
			return Color("#94A3B8")
		"high_mountain":
			return Color("#78716C")
		"coastal_shallows":
			return Color("#2DD4BF")
		"ocean":
			return Color("#1E40AF")
	return TEXT_SECONDARY


static func get_archetype_label(archetype: String, lang: String = "es") -> String:
	match archetype:
		"forage":
			return tr_text(lang, "Recolección (forage)", "Foraging (forage)")
		"overexploit":
			return tr_text(lang, "Sobreexplotación (overexploit)", "Overexploitation (overexploit)")
		"migrate":
			return tr_text(lang, "Migración (migrate)", "Migration (migrate)")
		"cooperate":
			return tr_text(lang, "Cooperación (cooperate)", "Cooperation (cooperate)")
		"exchange":
			return tr_text(lang, "Intercambio / Simbiosis (exchange)", "Exchange / Symbiosis (exchange)")
		"dispute":
			return tr_text(lang, "Disputa Territorial (dispute)", "Territorial Dispute (dispute)")
		"innovate":
			return tr_text(lang, "Exploración / Innovación (innovate)", "Exploration / Innovation (innovate)")
		"custom":
			return tr_text(lang, "Personalizado (custom)", "Custom (custom)")
	return archetype


static func get_vital_status_label(status: String, lang: String = "es") -> String:
	match status:
		"thriving":
			return tr_text(lang, "Prosperando", "Thriving")
		"stable":
			return tr_text(lang, "Estable", "Stable")
		"struggling", "declining":
			return tr_text(lang, "En apuros", "Struggling")
		"starving":
			return tr_text(lang, "Hambruna", "Starving")
	return status


static func get_vital_status_heart(status: String) -> String:
	match status:
		"thriving":
			return "●"
		"stable":
			return "●"
		"struggling", "declining":
			return "▲"
		"starving":
			return "◆"
	return "●"


static func get_vital_status_color(status: String) -> Color:
	match status:
		"thriving":
			return STATUS_OK
		"stable":
			return STATUS_INFO
		"struggling", "declining":
			return STATUS_WARN
		"starving":
			return STATUS_DANGER
	return TEXT_SECONDARY


static func get_village_tier_label(
	population: int,
	lang: String = "es",
	merged_count: int = 0,
	defense_tier: int = 0,
	is_multi_hex: bool = false
) -> String:
	if population >= 380 or (population >= 280 and (defense_tier >= 2 or merged_count >= 1 or is_multi_hex)):
		return tr_text(lang, "IV · Metrópolis", "IV · Metropolis")
	if population >= 240 or (population >= 170 and (defense_tier >= 1 or merged_count >= 1)):
		return tr_text(lang, "III · Villa", "III · Town")
	if population >= 120 or defense_tier >= 1:
		return tr_text(lang, "II · Aldea", "II · Village")
	return tr_text(lang, "I · Campamento", "I · Camp")


static func get_defense_posture_label(posture: String, lang: String = "es") -> String:
	match posture:
		"patrol_fields":
			return tr_text(lang, "Patrullando cultivos", "Patrolling fields")
		"mobilized_garrison":
			return tr_text(lang, "Guarnición movilizada", "Mobilized garrison")
	return tr_text(lang, "Cosecha abierta", "Open harvest")


static func evaluate_thermodynamics(vec: EvoTypes.BiophysicalVector, free_sandbox: bool = false) -> Dictionary:
	var metrics := EvoThermodynamics.evaluate_thermodynamics(vec)
	var is_balanced: bool = free_sandbox or bool(metrics["is_balanced"])
	var balanced_vec := EvoThermodynamics.validate_and_balance_thermodynamics(vec, free_sandbox)
	return {
		"a_plus": metrics["positive_advantages"],
		"c_actual": metrics["current_cost"],
		"c_req": metrics["required_cost"],
		"is_balanced": is_balanced,
		"balanced_vector": balanced_vec
	}


static func balance_vector(vec: EvoTypes.BiophysicalVector) -> EvoTypes.BiophysicalVector:
	return EvoThermodynamics.validate_and_balance_thermodynamics(vec, false)


# ==============================================================================
# Thin Backwards-Compatibility Shims (Wave 1 transitional support)
# ==============================================================================

static func make_button_style(
	bg: Color,
	border: Color,
	border_width: int = 1,
	padding_h: int = 8,
	padding_v: int = 4
) -> StyleBoxFlat:
	var key := "btn:%s:%s:%d:%d:%d" % [bg.to_html(), border.to_html(), border_width, padding_h, padding_v]
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := _make_flat_box(bg, border, border_width, RADIUS_SM, padding_h, padding_v)
	_stylebox_cache[key] = box
	return box


static func make_wood_frame_box(padding: int = 8) -> StyleBoxFlat:
	return make_glass_panel(padding, padding, RADIUS_LG)


static func make_wood_header_box(padding_h: int = 10, padding_v: int = 6) -> StyleBoxFlat:
	return make_elevated_panel(padding_h, padding_v, RADIUS_MD)


static func make_hotbar_frame_box(padding_h: int = 8, padding_v: int = 5) -> StyleBoxFlat:
	return make_glass_panel(padding_h, padding_v, RADIUS_LG)


static func make_parchment_panel(padding: int = 8, alt: bool = false) -> StyleBoxFlat:
	return make_elevated_panel(padding, padding, RADIUS_MD) if alt else make_card_panel(padding, padding, RADIUS_MD)


static func make_parchment_card(
	bg: Color = BG_SURFACE_CARD,
	border: Color = BORDER_SUBTLE,
	padding: int = 8
) -> StyleBoxFlat:
	var resolved_bg := BG_SURFACE_CARD if bg.get_luminance() > 0.60 else bg
	var key := "pcard:%s:%s:%d" % [resolved_bg.to_html(), border.to_html(), padding]
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := _make_flat_box(resolved_bg, border, 1, RADIUS_MD, padding, padding)
	_stylebox_cache[key] = box
	return box


static func make_badge_style(bg_color: Color, border_color: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	if border_color == Color.TRANSPARENT:
		return make_pill_style(bg_color, 0.70, 7, 2)
	var key := "badge:%s:%s" % [bg_color.to_html(), border_color.to_html()]
	if _stylebox_cache.has(key):
		return _stylebox_cache[key]
	var box := _make_flat_box(bg_color, border_color, 1, RADIUS_SM, 7, 2)
	_stylebox_cache[key] = box
	return box


static func apply_button_active(btn: Button, is_active: bool) -> void:
	if btn.has_meta("_evo_active") and bool(btn.get_meta("_evo_active")) == is_active:
		return
	btn.set_meta("_evo_active", is_active)
	style_button(btn, "active" if is_active else "secondary")


static func apply_hotbar_slot_style(btn: Button, is_active: bool) -> void:
	if btn.has_meta("_evo_hotbar_active") and bool(btn.get_meta("_evo_hotbar_active")) == is_active:
		return
	btn.set_meta("_evo_hotbar_active", is_active)
	style_button(btn, "active" if is_active else "secondary")


static func get_pixel_icon(icon_key: String) -> ImageTexture:
	if _icon_cache.has(icon_key):
		return _icon_cache[icon_key]
	var sprite_map := {
		"inspect": "tool_inspect",
		"slot_inspect": "tool_inspect",
		"set_biome": "tool_biome",
		"adjust_altitude": "tool_altitude",
		"adjust_carrying_capacity": "tool_fertility",
		"sea_level": "tool_sealevel",
		"slot_sealevel": "tool_sealevel",
		"tropical_forest": "tree_tropical",
		"slot_tropical": "tree_tropical",
		"savanna": "tree_savanna",
		"slot_savanna": "tree_savanna",
		"arid_steppe": "bush_arid",
		"slot_arid": "bush_arid",
		"tundra": "tree_tundra",
		"slot_tundra": "tree_tundra",
		"high_mountain": "rock_mountain",
		"coastal_shallows": "coastal_reeds",
		"status_starving": "status_starving",
		"icon_forage": "icon_forage",
		"icon_cooperate": "icon_cooperate",
		"icon_dispute": "icon_dispute",
		"icon_innovate": "icon_innovate",
		"icon_war": "icon_war",
		"icon_raid": "icon_raid",
		"icon_pact": "icon_pact",
		"icon_vendetta": "icon_vendetta",
		"icon_merge": "icon_merge",
		"icon_tribute": "icon_tribute",
		"icon_epidemic": "icon_epidemic",
		"icon_immune": "icon_immune"
	}
	if sprite_map.has(icon_key):
		var tex_from_gen := EvoPixelArtGen.get_texture(str(sprite_map[icon_key]))
		if tex_from_gen != null:
			_icon_cache[icon_key] = tex_from_gen
			return tex_from_gen
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fill := ACCENT_BRASS if icon_key != "ocean" else STATUS_INFO
	for y in range(4, 16):
		for x in range(4, 16):
			if Vector2(float(x) - 9.5, float(y) - 9.5).length() <= 5.5:
				img.set_pixel(x, y, fill)
	var tex := ImageTexture.create_from_image(img)
	_icon_cache[icon_key] = tex
	return tex
