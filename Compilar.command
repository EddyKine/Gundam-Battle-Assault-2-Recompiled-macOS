#!/bin/bash
set -euo pipefail

kit="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
base="${GUNDAM_OUTPUT_DIR:-$kit/.work}"

revision=078f730a76ed3d8f7225ae4e5c75efb3592d3d80
disc_name='Gundam Battle Assault 2 [NTSC-U] [SLUS-01418]'
cue="${1:-$PWD/$disc_name.cue}"
jobs="${GUNDAM_BUILD_JOBS:-4}"

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" || $# -eq 0 ]]; then
    printf 'Uso: bash %s /ruta/al/disco.cue\n' "$0"
    printf 'Imagen compatible: Gundam Battle Assault 2 USA (SLUS-01418), CUE + BIN de dos pistas.\n'
    exit 0
fi
[[ $# -eq 1 ]] || fail "Se requiere un solo archivo CUE."
[[ "$jobs" =~ ^[1-9][0-9]*$ ]] || fail "GUNDAM_BUILD_JOBS debe ser un número entero positivo."
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] ||
    fail "Ejecuta el script desde la Terminal nativa de tu Mac Apple Silicon."
[[ -f "$cue" ]] || fail "No encuentro $cue. Ejecuta el script desde la carpeta del disco."
cue="$(cd "$(dirname "$cue")" && pwd -P)/$(basename "$cue")"

for tool in git cmake ninja python3 pkg-config lipo sips iconutil xcrun codesign; do
    command -v "$tool" >/dev/null || fail "Falta $tool en el PATH."
done
xcode-select -p >/dev/null || fail "Instala las herramientas de Apple con xcode-select --install."
if command -v brew >/dev/null; then
    sdl_prefix="$(brew --prefix sdl3 2>/dev/null || true)"
    sdl_config="$sdl_prefix/lib/cmake/SDL3"
else
    sdl_config=""
fi
sdl_args=()
if [[ -n "$sdl_config" && -f "$sdl_config/SDL3Config.cmake" ]]; then
    sdl_args+=("-DSDL3_DIR=$sdl_config")
fi

mkdir -p "$base"
project="$(mktemp -d "$base/Gundam-macOS.XXXXXX")"
project="$(cd "$project" && pwd -P)"
source="$project/fuente"
mkdir -p "$project/tmp"
export TMPDIR="$project/tmp/"
log="$(mktemp "$project/compilacion.XXXXXX")"
printf 'Registro: %s\n' "$log"

(
    set -euo pipefail
    if [[ ! -e "$source" ]]; then
        git clone https://github.com/omegakatana92/GundamBattleAssault2Recomp.git "$source"
        git -C "$source" checkout --detach "$revision"
    fi
    cd "$source"
    [[ -d .git && "$(git rev-parse HEAD)" == "$revision" ]] ||
        fail "La carpeta fuente no está en la revisión esperada: $source"
    git submodule update --init psxrecomp
    [[ "$(git -C psxrecomp rev-parse HEAD)" == 001ea94717874704a925b85be9739265e0d60477 ]] ||
        fail "La revisión del motor no coincide."

    # Usa la extracción ISO9660 del framework y conserva íntegro el BIN original.
    python3 - "$cue" <<'PY'
import hashlib
import mmap
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path("psxrecomp/tools").resolve()))
from prepare_disc import extract_via, read_user_bin

cue = Path(sys.argv[1])
text = cue.read_text(encoding="utf-8-sig")
names = re.findall(r'^\s*FILE\s+"([^"]+)"\s+BINARY\s*$', text, re.M | re.I)
tracks = re.findall(r"^\s*TRACK\s+(\d+)\s+(\S+)\s*$", text, re.M | re.I)
indices = re.findall(r"^\s*INDEX\s+01\s+(\d\d:\d\d:\d\d)\s*$", text, re.M)
tracks = [(n, kind.upper()) for n, kind in tracks]
if (len(names) != 1 or tracks != [("01", "MODE2/2352"), ("02", "AUDIO")]
        or indices != ["00:00:00", "23:02:16"]):
    sys.exit("El CUE no tiene la distribución de pistas del BIN combinado verificado.")

name = Path(names[0])
if name.name != names[0] or names[0] in (".", "..") or "\\" in names[0]:
    sys.exit("El CUE debe referirse únicamente a un BIN en su misma carpeta.")
bin_path = cue.parent / name
if not bin_path.is_file():
    sys.exit(f"No se encuentra el BIN que pide el CUE: {bin_path.name}")
data_size = 243822432
with bin_path.open("rb") as stream, mmap.mmap(stream.fileno(), 0, access=mmap.ACCESS_READ) as data:
    if len(data) <= data_size or len(data) % 2352:
        sys.exit("Al BIN le falta la pista de audio o termina en un sector incompleto.")
    with memoryview(data) as view:
        if hashlib.sha1(view[:data_size]).hexdigest() != "e586735b7da7d9097968aa29d514afd33092d5cd":
            sys.exit("El SHA-1 de la pista de datos no coincide con SLUS-01418.")
    _, files = extract_via(read_user_bin, data, "SLUS_014.18")
    boot = files["SLUS_014.18"]
    if boot[:8] != b"PS-X EXE":
        sys.exit("La cabecera de SLUS_014.18 no es un ejecutable de PlayStation.")
    Path("input").mkdir(exist_ok=True)
    Path("input/SLUS_014.18").write_bytes(boot)
print("Disco USA validado. Ejecutable SLUS_014.18 extraído.")
PY

    tools_build="$source/build-recompiler"
    cmake -S psxrecomp/recompiler -B "$tools_build" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64 \
        -DPSXRECOMP_ENABLE_CHD=OFF -DBUILD_TESTING=OFF
    cmake --build "$tools_build" --parallel "$jobs" --target psxrecomp-game psxrecomp-bios

    "$tools_build/psxrecomp-game" --config game.toml
    (
        cd psxrecomp
        "$tools_build/psxrecomp-bios" --config bios/OpenBIOS.toml
    )
    mkdir -p bios-generated
    cp psxrecomp/generated/OpenBIOS_full.c psxrecomp/generated/OpenBIOS_dispatch.c bios-generated/

    cmake -S . -B build-arm64 -G Ninja \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64 \
        -DPSX_ENABLE_VULKAN=OFF -DPSX_NETPLAY=OFF -DPSX_REWIND=OFF \
        -DPSX_SDL3_FETCH=ON ${sdl_args[@]+"${sdl_args[@]}"}
    cmake --build build-arm64 --parallel "$jobs" --target psx-runtime
) 2>&1 | tee "$log"

build="$source/build-arm64"
IFS= read -r executable_name < "$build/psxrecomp_exe_name-psx-runtime.txt"
executable="$build/$executable_name"
[[ -x "$executable" ]] || fail "No encuentro el ejecutable generado: $executable"
lipo -verify_arch arm64 "$executable" 2>&1 | tee -a "$log"

stage="$(mktemp -d "$project/.gundam-icono.XXXXXX")"
portable="$project/Gundam-Battle-Assault-2-OpenGL-3x-M4.${stage##*.}"
app="$stage/Gundam Battle Assault 2.app"
runtime="$stage/Runtime"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$runtime/saves"

python3 "$kit/Copiar-Bibliotecas.py" "$build/$executable" "$runtime/Gundam_Battle_Assault_2" 2>&1 | tee -a "$log"
for resource in assets bios mods; do
    [[ -d "$build/$resource" ]] || fail "Falta $build/$resource."
    ditto "$build/$resource" "$runtime/$resource"
done
[[ -f "$runtime/bios/openbios.bin" && -f "$runtime/bios/OpenBIOS.LICENSE" ]] ||
    fail "Falta OpenBIOS o su licencia."
cp "$source/game.toml" "$runtime/game.toml"
cat > "$runtime/settings.toml" <<'TOML'
[video]
renderer = "opengl"
supersampling = 3
TOML
printf '%s' "$cue" > "$runtime/disc-path.txt"

iconset="$stage/Mecha.iconset"
mkdir "$iconset"
for size in 16 32 128 256 512; do
    double=$((size * 2))
    sips -z "$size" "$size" "$kit/Icono-Mecha.png" \
        --out "$iconset/icon_${size}x${size}.png" >/dev/null
    sips -z "$double" "$double" "$kit/Icono-Mecha.png" \
        --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/Mecha.icns"
mv "$iconset" "$project/tmp/Mecha.${stage##*.}.iconset"

xcrun clang -arch arm64 -O2 -fobjc-arc -framework AppKit "$kit/Jugar.m" \
    -o "$app/Contents/MacOS/Jugar"
lipo -verify_arch arm64 "$app/Contents/MacOS/Jugar"

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>CFBundleName</key><string>Gundam Battle Assault 2</string>
    <key>CFBundleDisplayName</key><string>Gundam Battle Assault 2</string>
    <key>CFBundleExecutable</key><string>Jugar</string>
    <key>CFBundleIdentifier</key><string>cl.emuportal.gundam-battle-assault-2.opengl</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>Mecha.icns</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app/Contents/MacOS/Jugar"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
codesign --verify --strict "$runtime/Gundam_Battle_Assault_2"
[[ ! -e "$portable" && ! -L "$portable" ]] || fail "Ya existe $portable."
mv "$stage" "$portable"
printf '\nVersión portable: %s\nCompilación: %s\n' "$portable" "$log"
printf 'Abre esta app desde Finder: %s\n' "$portable/Gundam Battle Assault 2.app"
