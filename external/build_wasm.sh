#!/usr/bin/env bash
#
# Build the raylib Dear ImGui backend (`librlcimgui.a`) for wasm32 and
# install it into lib/wasm.
#
# Sources: LeoDeschaux/raylib-cimgui, cloned into external/raylib-cimgui and
# pinned, compiled against the cimgui headers of the imgui-beef checkout and
# the raylib 5.5 headers.
#
# Usage:
#   source <emsdk>/emsdk_env.sh
#   ./external/build_wasm.sh            # build and install
#   ./external/build_wasm.sh --clean    # remove external/build first
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
BEEF_DIR="$(cd "${PROJECT_DIR}/.." && pwd)"

RLC_REPO="https://github.com/LeoDeschaux/raylib-cimgui"
RLC_REF="3970dd6e656e448bfaa667b495c375867f90b1d1"

RLC_DIR="${SCRIPT_DIR}/raylib-cimgui"
BUILD_DIR="${SCRIPT_DIR}/build/wasm"
OUTPUT_DIR="${PROJECT_DIR}/lib/wasm"

CC="${CC:-emcc}"
AR="${AR:-emar}"
CFLAGS="${CFLAGS:--O2 -fPIC}"

log() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

for arg in "$@"; do
	case "$arg" in
		--clean) rm -rf "${SCRIPT_DIR}/build"; log "Removed ${SCRIPT_DIR}/build" ;;
		-h|--help) sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
		*) die "unknown argument '$arg' (try --help)" ;;
	esac
done

command -v git >/dev/null 2>&1 || die "git is required"
command -v "${CC}" >/dev/null 2>&1 || die "${CC} is required (source emsdk_env.sh first)"
command -v "${AR}" >/dev/null 2>&1 || die "${AR} is required"

CIMGUI_DIR="${BEEF_DIR}/imgui-beef/cimgui"
[[ -f "${CIMGUI_DIR}/cimgui.h" ]] || die "cimgui headers not found in ${CIMGUI_DIR}"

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

if [[ ! -d "${RLC_DIR}/.git" ]]; then
	log "Cloning ${RLC_REPO}"
	git clone "${RLC_REPO}" "${RLC_DIR}"
fi
if ! git -C "${RLC_DIR}" cat-file -e "${RLC_REF}^{commit}" 2>/dev/null; then
	git -C "${RLC_DIR}" fetch origin "${RLC_REF}" >/dev/null 2>&1 || true
fi
git -C "${RLC_DIR}" checkout --quiet --detach "${RLC_REF}" 2>/dev/null || \
	die "could not check out ${RLC_REF} in ${RLC_DIR}"

if grep -q "ImVec2 area = igGetContentRegionAvail();" "${RLC_DIR}/rlcimgui.c"; then
	sed -i 's/ImVec2 area = igGetContentRegionAvail();/ImVec2 area;\n    igGetContentRegionAvail(\&area);/' \
		"${RLC_DIR}/rlcimgui.c"
fi

rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}"

COMMON_FLAGS=(
	${CFLAGS}
	-I "${RLC_DIR}"
	-I "${CIMGUI_DIR}"
	-I "${RAYLIB_INCLUDE}"
	-DImTextureRef_c=ImTextureRef
)

log "Compiling raylib-cimgui for wasm32"
"${CC}" "${COMMON_FLAGS[@]}" -c "${RLC_DIR}/imgui_impl_raylib.c" -o "${BUILD_DIR}/imgui_impl_raylib.o"
"${CC}" "${COMMON_FLAGS[@]}" -c "${RLC_DIR}/rlcimgui.c" -o "${BUILD_DIR}/rlcimgui.o"

"${AR}" rcs "${BUILD_DIR}/librlcimgui.a" \
	"${BUILD_DIR}/imgui_impl_raylib.o" \
	"${BUILD_DIR}/rlcimgui.o"

mkdir -p "${OUTPUT_DIR}"
cp "${BUILD_DIR}/librlcimgui.a" "${OUTPUT_DIR}/librlcimgui.a"
log "Installed ${OUTPUT_DIR}/librlcimgui.a"
