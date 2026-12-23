# Project: text-based life sim (Godot, Android + iOS)

## Tools
- Godot executable: `/home/ragoon/App/Godot_v4.8-stable_linux.x86_64` (Godot 4.8 stable, standard/GDScript build).
  It's not on PATH, so use the full path, e.g.
  `/home/ragoon/App/Godot_v4.8-stable_linux.x86_64 --headless --path . -s <script>`.
- Don't use `/home/ragoon/App/GodotMono/` (C#/Mono build). This project uses GDScript.

## Commands
- First run / after adding class_names: `/home/ragoon/App/Godot_v4.8-stable_linux.x86_64 --headless --path . --import`
- Tests (GUT 9.7.1, config in `.gutconfig.json`):
  `/home/ragoon/App/Godot_v4.8-stable_linux.x86_64 --headless --path . -s addons/gut/gut_cmdln.gd`
  - Single test file: append `-gselect=test_name.gd`. Single test: `-gunit_test_name=test_func`.
- Content lint (exit 1 on problems): `... --headless --path . -s tools/lint_content.gd`
- Balance simulation: `... --headless --path . -s tools/simulate.gd -- --lives 1000 --seed 1`
- Android export: `tools/export_android.sh` (options in its header). Own engine: `tools/build_engine.sh`;
  parts it leaves out are in `tools/godot_profile.py`.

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
- No autoloads: GameManager and ProfileManager are static classes, so the start screen (`ui/start.gd`)
  can show the menu before the rest of the game is loaded. Keep what it uses light (`test_start.gd`).
  Game logic lives in `core/` as `RefCounted` classes, not in Nodes.
- Use Resources/JSON for data and Nodes only for things in the scene tree. Build UI from
  Control containers and a shared Theme, not hard-coded positions.

## Plan
- Design and roadmap: `PLAN.md` (keep the roadmap status current). Progress notes: `.claude/notes/life-sim.md`. Both are gitignored.

<!-- cce-block-version: 4 -->
## Context Engine (CCE)

This project uses Code Context Engine for intelligent code retrieval and
cross-session memory.

### Searching the codebase

**You MUST use `context_search` instead of reading files directly** when
exploring the codebase, answering questions about code, or understanding how
things work. This is a hard requirement, not a suggestion. `context_search`
returns the most relevant code chunks with confidence scores instead of whole
files, and tracks token savings automatically.

When to use `context_search`:
- Answering questions about the codebase ("how does X work?", "where is Y?")
- Exploring structure or architecture
- Finding related code, functions, or patterns
- Any time you would otherwise read a file just to understand it

When to use `Read` instead:
- You need to edit a specific file (read before editing)
- You need the exact, complete content of a known file path

Other search tools:
- `expand_chunk` — get full source for a compressed result
- `related_context` — find what calls/imports a function

### Cross-session memory — use it actively

This project has persistent memory across Claude Code sessions. **You must
use it both ways: recall before answering, record after deciding.** Memory
that is not recorded is lost; memory that is not recalled does nothing.

**Before answering a non-trivial question, call `session_recall`.**
Especially when:
- The question touches architecture, design, or naming choices
- The user asks "what / why / how did we ..."
- You are about to recommend an approach the team may have already chosen
  or already rejected

Pass a topic phrase, not a single word — e.g. `session_recall("auth flow")`,
not `session_recall("auth")`. Recall is vector-similarity-based, so paraphrases
match. If recall returns relevant entries, lead with them ("Per a prior
decision: ...") instead of re-deriving the answer.

**After making a non-obvious decision, call `record_decision`.** Especially:
- Choosing one library / pattern / approach over another
- Resolving an ambiguity in the spec or requirements
- Establishing a convention the project should follow going forward
- Anything you would not want to re-litigate next session

Format: `record_decision(decision="...", reason="...")`. Keep both fields
short and specific — they are surfaced verbatim at the start of future
sessions.

**After meaningful work in a file, call `record_code_area`.** Especially when:
- You added or substantially modified a function/class
- You traced through a non-obvious flow and want future-you to find it fast

Format: `record_code_area(file_path="...", description="...")`.

Skip recording for trivial reads, formatting changes, or one-off lookups —
the goal is durable signal, not an event log.

### Drilling deeper from a recall hit

`session_recall` results are tagged with the source session id, e.g.
`[turn sid:abc123|n:5]`. To drill in:

- `session_timeline(session_id="abc123")` — walk the per-turn summaries of
  that session in order. Use this when the user asks "what was the
  reasoning?" or "how did we get there?".
- `session_event(event_id=N)` — fetch a specific tool event's raw input
  and output (capped at 4 KB at read time). Use this when a turn summary
  references a tool result you actually need to inspect.

Both are read-only and cheap. Prefer them over re-running tool calls or
asking the user to re-paste context.

### Output style

Respond in compressed style. Drop articles (a, an, the) in prose. Use
sentence fragments over full sentences. Use short synonyms (fix not resolve,
check not investigate). Pattern: [thing] [action] [reason]. [next step].
No filler, hedging, pleasantries, trailing summaries, or restating what
the user said. One sentence if one sentence is enough.

When suggesting code changes, show only the changed lines with 3 lines of
context. Never rewrite entire files. Multiple changes in one file: show each
change separately. Never echo back unchanged code the user already has.

Code blocks, file paths, commands, error messages: always written in full.
Security warnings and destructive action confirmations: use full clarity.
<!-- /cce-block -->
