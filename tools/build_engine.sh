#!/usr/bin/env bash
# Builds YALS's own Godot for Android: the same version as the editor, without the parts the
# game doesn't use (tools/godot_profile.py). tools/export_android.sh uses the result.
#   tools/build_engine.sh [debug|release|all] [jobs]
# Needs scons, the Android SDK with NDK, and the Godot source in ../godot (or $GODOT_SOURCE).
set -euo pipefail
cd "$(dirname "$0")/.."
project=$PWD
which=${1:-all}
jobs=${2:-4}
source=${GODOT_SOURCE:-$project/../godot}
out=$project/build/engine

die() { echo "build_engine: $*" >&2; exit 1; }
case $which in all) targets=(debug release) ;; debug | release) targets=("$which") ;;
	*) die "first argument is debug, release or all" ;; esac
[ -f "$source/SConstruct" ] || die "no Godot source at $source"
command -v scons > /dev/null || die "scons is not installed"
export ANDROID_HOME=${ANDROID_HOME:-/opt/android-sdk}
[ -d "$ANDROID_HOME" ] || die "no Android SDK at $ANDROID_HOME"

# The engine has to match the editor that exports the game.
wanted=$(cat android/.build_version)
got=$(python3 -c "
v = {}
exec(open('$source/version.py').read(), v)
patch = '.%d' % v['patch'] if v['patch'] else ''
print('%d.%d%s.%s' % (v['major'], v['minor'], patch, v['status']))")
[ "$got" = "$wanted" ] || die "the source is Godot $got, the project uses $wanted"

mkdir -p "$out"
for target in "${targets[@]}"; do
	echo "build_engine: compiling template_$target with $jobs jobs"
	(cd "$source" && nice scons platform=android arch=arm64 target="template_$target" \
		swappy=no profile="$project/tools/godot_profile.py" progress=no -j"$jobs")
	echo "build_engine: packing template_$target"
	(cd "$source/platform/android/java" && nice ./gradlew --quiet \
		":lib:assembleTemplate${target^}")
	cp "$source/platform/android/java/lib/build/outputs/aar/godot-lib.template_$target.aar" "$out/"
done
git -C "$source" rev-parse HEAD > "$out/commit.txt"
ls -l "$out"
