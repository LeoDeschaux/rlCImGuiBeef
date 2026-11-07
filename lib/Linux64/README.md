# Linux64 rlcimgui library

`librlcimgui.a` is the C backend library used by the `rlCImGuiBeef` project on
Linux. It contains `imgui_impl_raylib.c` and `rlcimgui.c` from
[LeoDeschaux/raylib-cimgui](https://github.com/LeoDeschaux/raylib-cimgui).

It is built against the same cimgui headers that the `imgui-beef` project uses
(`../imgui-beef/cimgui`, Dear ImGui 1.92.1 docking) and raylib 5.5, matching the
`libraylib.so.550` shipped with `raylib-beef`.

## Rebuilding

```sh
git clone https://github.com/LeoDeschaux/raylib-cimgui /tmp/raylib-cimgui
cd /tmp/raylib-cimgui

# This checkout's `igGetContentRegionAvail` still uses the old return-by-value
# API; the cimgui version used by imgui-beef returns it through an out param.
sed -i 's/ImVec2 area = igGetContentRegionAvail();/ImVec2 area;\n    igGetContentRegionAvail(\&area);/' rlcimgui.c

RLC=$PWD
CIMGUI=/path/to/imgui-beef/cimgui
RAYLIB=/path/to/raylib-5.5/src   # contains raylib.h and rlgl.h
OUT=/tmp/rlcimgui-linux64
mkdir -p "$OUT" && cd "$OUT"

gcc -c -g -O2 -fPIC -I"$RLC" -I"$CIMGUI" -I"$RAYLIB" \
    -DImTextureRef_c=ImTextureRef "$RLC/imgui_impl_raylib.c" -o imgui_impl_raylib.o
gcc -c -g -O2 -fPIC -I"$RLC" -I"$CIMGUI" -I"$RAYLIB" \
    -DImTextureRef_c=ImTextureRef "$RLC/rlcimgui.c" -o rlcimgui.o

ar rcs librlcimgui.a imgui_impl_raylib.o rlcimgui.o
cp librlcimgui.a /path/to/rlCImGuiBeef/lib/Linux64/
```

The `-DImTextureRef_c=ImTextureRef` define adapts the newer cimgui type name
used by raylib-cimgui to the name used by the cimgui version in `imgui-beef`.

When linking, cimgui is a C++ static library, so the final executable needs
`-lstdc++` (and `-lm`). The `rlCImGuiBeef` project adds these through
`OtherLinkFlags` in its `Linux64` configurations.
