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

## Plan
- Full design and roadmap: `.claude/notes/life-sim-plan.md`. Progress notes: `.claude/notes/life-sim.md` (both gitignored).

## Git
- Commit messages must not include a `Co-Authored-By` line or any other AI/co-author attribution.
