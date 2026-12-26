#!/usr/bin/env bash
# Exports YALS for Android and checks the result.
#   tools/export_android.sh [--release] [--aab] [--official] [--install]
#     --release   a build for players, signed with your key (see below); default is debug
#     --aab       an app bundle for Google Play (with --release) instead of an APK
#     --official  the normal Godot engine, not YALS's own (tools/build_engine.sh)
#     --install   updates the game on the connected phone; lives are kept
# Release builds need these, which Godot reads itself; the script never prints them:
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER and _PASSWORD
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT:-/home/ragoon/App/Godot_v4.8-stable_linux.x86_64}
kind=debug engine=custom format=apk install=no
for arg in "$@"; do
	case $arg in
		--release) kind=release ;;
		--aab) format=aab ;;
		--official) engine=official ;;
		--install) install=yes ;;
		*) sed -n '2,10p' "$0"; exit 2 ;;
	esac
done

die() { echo "export_android: $*" >&2; exit 1; }
[ -x "$godot" ] || die "no Godot at $godot (set \$GODOT)"
[ -f export_presets.cfg ] || die "export_presets.cfg is missing (it isn't in git)"
[ -d android/build ] || die "android/build is missing: Project > Install Android Build Template"
[ "$format" = apk ] || [ "$kind" = release ] || die "--aab needs --release"
[ "$format" = apk ] || [ "$install" = no ] || die "an app bundle can't be installed; drop --aab"
if [ "$kind" = release ]; then
	for name in PATH USER PASSWORD; do
		key=GODOT_ANDROID_KEYSTORE_RELEASE_$name
		[ -n "${!key:-}" ] || die "$key is not set"
	done
fi

version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
grep -q "^version/name=\"$version\"" export_presets.cfg \
	|| die "export_presets.cfg has another version than project.godot ($version)"
grep -q '^include_filter=.*assets/\*\.txt' export_presets.cfg \
	|| die "include_filter in export_presets.cfg must hold assets/*.txt (the licence texts)"

grep -q '@drawable/yals_letters' export_presets.cfg \
	|| die "export_presets.cfg lacks the opening letters in gradle_build/custom_theme_attributes"

# The letters that move while the game opens. GodotApp.java belongs to this Godot version only.
[ "$(cat android/.build_version)" = 4.8.stable ] \
	|| die "bring tools/android/GodotApp.java up to date with the new Godot's own first"
app=android/build/dataLib/src/main
cp tools/android/GodotApp.java "$app/java/com/godot/game/"
cp -r tools/android/res/. "$app/res/"

# Godot packs the engine it finds in android/build/libs. The official one is kept next to it.
name=godot-lib.template_$kind.aar
used=android/build/libs/$kind/$name
kept=build/engine/official/$name
if [ ! -f "$kept" ]; then
	mkdir -p "$(dirname "$kept")"
	cp "$used" "$kept"
fi
wanted=$kept
[ "$engine" = official ] || wanted=build/engine/$name
[ -f "$wanted" ] || die "no $wanted: run tools/build_engine.sh $kind, or use --official"
cmp -s "$wanted" "$used" || cp "$wanted" "$used"

echo "export_android: YALS $version, $kind, $engine engine"
"$godot" --headless --path . --import > /dev/null 2>&1 || true
"$godot" --headless --path . -s tools/lint_content.gd > /dev/null || die "lint_content found problems"
file=$PWD/build/android/YALS-$version-$kind.$format
mkdir -p "$(dirname "$file")"
rm -f "$file"
log=build/android/export.log
preset=export_presets.cfg
if [ "$format" = aab ]; then
	cp "$preset" "$preset.bak"
	trap 'mv "$preset.bak" "$preset"' EXIT
	sed -i 's/^gradle_build\/export_format=0/gradle_build\/export_format=1/' "$preset"
fi
"$godot" --headless --path . "--export-$kind" Android "$file" > "$log" 2>&1 || true
[ -s "$file" ] || { tail -20 "$log"; die "the export failed, see $log"; }

# What went missing before without an error.
contents=$(unzip -l "$file")
for part in 'assets/licences/sentry-godot.txt' 'data/about.json' 'ui/start.gdc' 'libgodot_android.so'; do
	grep -q "$part" <<< "$contents" || die "$part is not in $file"
done
echo "export_android: $file ($(du -h "$file" | cut -f1))"

if [ "$install" = yes ]; then
	# -r updates the game in place. Never uninstall it: that deletes the lives.
	adb install -r "$file"
fi
