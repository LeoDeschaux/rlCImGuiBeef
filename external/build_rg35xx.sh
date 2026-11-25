#!/usr/bin/env bash
#
# Build the raylib Dear ImGui backend (`librlcimgui.a`) for the RG35XX
# (muOS, aarch64 Cortex-A53) and install it into lib/RG35XX.
#
# Sources: LeoDeschaux/raylib-cimgui, cloned into external/raylib-cimgui and
# pinned, compiled against the cimgui headers of the imgui-beef checkout and
# the raylib 5.5 headers.
#
# Usage:
#   ./external/build_rg35xx.sh            # build and install
#   ./external/build_rg35xx.sh --clean    # remove external/build first
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
BEEF_DIR="$(cd "${PROJECT_DIR}/.." && pwd)"

RLC_REPO="https://github.com/LeoDeschaux/raylib-cimgui"
RLC_REF="2da670268222fbfeb6eb94abac48665770e9b025"

RLC_DIR="${SCRIPT_DIR}/raylib-cimgui"
BUILD_DIR="${SCRIPT_DIR}/build/rg35xx"
OUTPUT_DIR="${PROJECT_DIR}/lib/RG35XX"

CC="${CC:-aarch64-linux-gnu-gcc}"
AR="${AR:-aarch64-linux-gnu-ar}"
CFLAGS="${CFLAGS:--O2 -fPIC -std=c99 -march=armv8-a -mtune=cortex-a53}"

log() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

for arg in "$@"; do
	case "$arg" in
		--clean) rm -rf "${SCRIPT_DIR}/build"; log "Removed ${SCRIPT_DIR}/build" ;;
		-h|--help) sed -n '2,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
		*) die "unknown argument '$arg' (try --help)" ;;
	esac
done

command -v git >/dev/null 2>&1 || die "git is required"
command -v "${CC}" >/dev/null 2>&1 || die "${CC} is required"
command -v "${AR}" >/dev/null 2>&1 || die "${AR} is required"

CIMGUI_DIR="${BEEF_DIR}/imgui-beef/cimgui"
[[ -f "${CIMGUI_DIR}/cimgui.h" ]] || die "cimgui headers not found in ${CIMGUI_DIR}"

# raylib 5.5 headers (raylib.h / rlgl.h). Reuse the checkout of a sibling
# library when available so the script does not download a second copy.
RAYLIB_INCLUDE=""
for candidate in \
	"${RAYLIB_SRC:-}" \
	"${BEEF_DIR}/raylib-beef/raylib-beef/external/raylib/src" \
	"${BEEF_DIR}/raylib-aseprite-beef/external/raylib-src/src"; do
	if [[ -n "${candidate}" && -f "${candidate}/raylib.h" ]]; then
		RAYLIB_INCLUDE="${candidate}"
		break
	fi
done
if [[ -z "${RAYLIB_INCLUDE}" ]]; then
	RAYLIB_INCLUDE="${SCRIPT_DIR}/raylib/src"
	if [[ ! -f "${RAYLIB_INCLUDE}/raylib.h" ]]; then
		log "Cloning raylib 5.5 for its headers"
		git clone --depth 1 --branch 5.5 https://github.com/raysan5/raylib.git \
			"${SCRIPT_DIR}/raylib" || die "could not fetch raylib headers"
	fi
fi

# ---------------------------------------------------------------------------
# raylib-cimgui sources
# ---------------------------------------------------------------------------
if [[ ! -d "${RLC_DIR}/.git" ]]; then
	log "Cloning ${RLC_REPO}"
	git clone "${RLC_REPO}" "${RLC_DIR}"
fi
if ! git -C "${RLC_DIR}" cat-file -e "${RLC_REF}^{commit}" 2>/dev/null; then
	git -C "${RLC_DIR}" fetch origin "${RLC_REF}" >/dev/null 2>&1 || true
fi
git -C "${RLC_DIR}" checkout --quiet --detach "${RLC_REF}" 2>/dev/null || \
	die "could not check out ${RLC_REF} in ${RLC_DIR}"

# The checkout uses the old return-by-value igGetContentRegionAvail(); the
# cimgui used by imgui-beef returns it through an out parameter.
if grep -q "ImVec2 area = igGetContentRegionAvail();" "${RLC_DIR}/rlcimgui.c"; then
	sed -i 's/ImVec2 area = igGetContentRegionAvail();/ImVec2 area;\n    igGetContentRegionAvail(\&area);/' \
		"${RLC_DIR}/rlcimgui.c"
fi

# RG35XX: raylib's SDL backend has no GetWindowScaleDPI(), so the backend
# prints "WARNING: GetWindowScaleDPI() not implemented on target platform" on
# every frame. The result is overridden to 1:1 right below anyway; skip the
# call on non-Apple targets.
if grep -q "Vector2 resolutionScale = GetWindowScaleDPI();" "${RLC_DIR}/rlcimgui.c"; then
	sed -i 's/Vector2 resolutionScale = GetWindowScaleDPI();/Vector2 resolutionScale = (Vector2){ 1.0f, 1.0f }; \/* RG35XX: no DPI query *\//' \
		"${RLC_DIR}/rlcimgui.c"
fi

# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------
rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}"

COMMON_FLAGS=(
	${CFLAGS}
	-I "${RLC_DIR}"
	-I "${CIMGUI_DIR}"
	-I "${RAYLIB_INCLUDE}"
	-DImTextureRef_c=ImTextureRef
)

log "Compiling raylib-cimgui for RG35XX"
"${CC}" "${COMMON_FLAGS[@]}" -c "${RLC_DIR}/imgui_impl_raylib.c" -o "${BUILD_DIR}/imgui_impl_raylib.o"
"${CC}" "${COMMON_FLAGS[@]}" -c "${RLC_DIR}/rlcimgui.c" -o "${BUILD_DIR}/rlcimgui.o"

"${AR}" rcs "${BUILD_DIR}/librlcimgui.a" \
	"${BUILD_DIR}/imgui_impl_raylib.o" \
	"${BUILD_DIR}/rlcimgui.o"

mkdir -p "${OUTPUT_DIR}"
cp "${BUILD_DIR}/librlcimgui.a" "${OUTPUT_DIR}/librlcimgui.a"
log "Installed ${OUTPUT_DIR}/librlcimgui.a"
