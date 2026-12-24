extends Node

var global_theme: Theme

func _ready() -> void:
	global_theme = _build_strategy_theme()
	get_tree().root.theme = global_theme

func _build_strategy_theme() -> Theme:
	var t := Theme.new()

	# PanelContainer style (Deep Slate Navy with subtle steel border)
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.08, 0.11, 0.16, 0.94)
	panel_sb.border_color = Color(0.24, 0.34, 0.48, 0.95)
	panel_sb.set_border_width_all(1)
	panel_sb.set_corner_radius_all(6)
	panel_sb.set_content_margin_all(10)
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# Normal Button
	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = Color(0.13, 0.18, 0.26, 1.0)
	btn_norm.border_color = Color(0.28, 0.40, 0.56, 1.0)
	btn_norm.set_border_width_all(1)
	btn_norm.set_corner_radius_all(5)
	btn_norm.content_margin_left = 10
	btn_norm.content_margin_right = 10
	btn_norm.content_margin_top = 6
	btn_norm.content_margin_bottom = 6
	t.set_stylebox("normal", "Button", btn_norm)

	# Hover Button
	var btn_hover := btn_norm.duplicate()
	btn_hover.bg_color = Color(0.19, 0.27, 0.39, 1.0)
	btn_hover.border_color = Color(0.45, 0.68, 0.95, 1.0)
	t.set_stylebox("hover", "Button", btn_hover)

	# Pressed / Active Toggle Button (Cyan-Gold Accent)
	var btn_pressed := btn_norm.duplicate()
	btn_pressed.bg_color = Color(0.14, 0.34, 0.52, 1.0)
	btn_pressed.border_color = Color(0.35, 0.85, 1.0, 1.0)
	btn_pressed.set_border_width_all(2)
	t.set_stylebox("pressed", "Button", btn_pressed)

	# Disabled Button
	var btn_dis := btn_norm.duplicate()
	btn_dis.bg_color = Color(0.09, 0.11, 0.14, 0.7)
	btn_dis.border_color = Color(0.18, 0.22, 0.28, 0.7)
	t.set_stylebox("disabled", "Button", btn_dis)

	# Button & Label Typography Colors
	t.set_color("font_color", "Button", Color(0.92, 0.95, 0.99, 1.0))
	t.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0, 1.0))
	t.set_color("font_pressed_color", "Button", Color(0.55, 0.95, 1.0, 1.0))
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.50, 0.58, 1.0))
	t.set_color("font_color", "Label", Color(0.90, 0.93, 0.98, 1.0))
	t.set_font_size("font_size", "Label", 14)
	t.set_font_size("font_size", "Button", 13)

	return t