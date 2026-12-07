# Project: text-based life sim (Godot, Android + iOS)

## Tools
- Godot executable: `/home/ragoon/App/godot472b4.x86_64` (Godot 4.7 beta4, standard/GDScript build).
  It's not on PATH, so use the full path, e.g.
  `/home/ragoon/App/godot472b4.x86_64 --headless --path . -s <script>`.
- Don't use `/home/ragoon/App/GodotMono/` (C#/Mono build). This project uses GDScript.

## Commands
- First run / after adding class_names: `/home/ragoon/App/godot472b4.x86_64 --headless --path . --import`
- Tests (GUT 9.7.1, config in `.gutconfig.json`):
  `/home/ragoon/App/godot472b4.x86_64 --headless --path . -s addons/gut/gut_cmdln.gd`
  - Single test file: append `-gselect=test_name.gd`. Single test: `-gunit_test_name=test_func`.
- Content lint (exit 1 on problems): `... --headless --path . -s tools/lint_content.gd`
- Balance simulation: `... --headless --path . -s tools/simulate.gd -- --lives 1000 --seed 1`

## Godot guidelines
Follow the official Godot docs (stable):
[GDScript style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html)
and [Best practices](https://docs.godotengine.org/en/stable/tutorials/best_practices/index.html).
- Naming: `snake_case` files/functions/vars, `PascalCase` class_name/nodes, `CONSTANT_CASE`
  constants and enum values, `_` prefix for private members and virtual overrides.
- Script order: `@tool`, `class_name`, `extends`, `##` doc comment, signals, enums, constants,
  `@export` vars, public vars, private vars, `@onready` vars, built-in virtuals (`_init`,
  `_ready`…), public methods, private methods, inner classes.
- Format: tabs, two blank lines between functions, trailing commas in multiline collections.
- Use static typing everywhere (typed vars, params, returns, typed arrays).
  Enforced in `project.godot`: `untyped_declaration`, `unsafe_property_access` and
  `unsafe_method_access` are errors. Raw JSON values may stay `Variant`/`Array`; cast them
  to a typed local before calling methods on them (`var list: Array = d.get("x", [])`).
- Scenes: each scene should work on its own without depending on its parents. "Call down,
  signal up": parents call methods on children, children emit signals to parents.
- Use autoloads only for real global state/services (GameManager, SaveManager, ProfileManager).
  Game logic lives in `core/` as `RefCounted` classes, not in Nodes.
- Use Resources/JSON for data and Nodes only for things in the scene tree. Build UI from
  Control containers and a shared Theme, not hard-coded positions.

## Plan
- Design and roadmap: `PLAN.md` (keep the roadmap status current). Progress notes: `.claude/notes/life-sim.md`. Both are gitignored.
