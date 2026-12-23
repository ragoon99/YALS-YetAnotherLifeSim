# Build options for YALS's own Godot: only what the game uses (2D, OpenGL, text, SVG).
# Used by tools/build_engine.sh. If something is missing at run time, turn it back on here.
production = "yes"
lto = "none"
debug_symbols = "no"

# Drawing: the game uses gl_compatibility only.
rendering_device = "no"
vulkan = "no"
forward_plus_renderer = "no"
forward_mobile_renderer = "no"

disable_3d = "yes"
disable_physics_2d = "yes"
disable_physics_3d = "yes"
disable_navigation_2d = "yes"
disable_navigation_3d = "yes"
disable_xr = "yes"

modules_enabled_by_default = "no"
module_gdscript_enabled = "yes"
module_freetype_enabled = "yes"
module_text_server_adv_enabled = "yes"
module_svg_enabled = "yes"
module_webp_enabled = "yes"
