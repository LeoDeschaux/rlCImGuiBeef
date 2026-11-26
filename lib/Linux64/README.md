# Linux64 rlcimgui library

`librlcimgui.a` is the C backend library used by the `rlCImGuiBeef` project on
Linux. It contains `imgui_impl_raylib.c` and `rlcimgui.c` from
[LeoDeschaux/raylib-cimgui](https://github.com/LeoDeschaux/raylib-cimgui),
pinned to a specific commit by `external/build_linux64.sh`.

It is built against the same cimgui headers that the `imgui-beef` project uses
(`../imgui-beef/cimgui`, Dear ImGui 1.92.1 docking) and raylib 5.5, matching the
`libraylib.so.550` shipped with `raylib-beef`.

## Rebuilding

```sh
./external/build_linux64.sh           # build and install lib/Linux64/librlcimgui.a
./external/build_linux64.sh --clean   # also remove external/build first
```

The script clones `https://github.com/LeoDeschaux/raylib-cimgui` into
`external/raylib-cimgui` when it is missing, checks out the pinned commit and
compiles with `-g -O2 -fPIC -DImTextureRef_c=ImTextureRef`. The define adapts
the newer cimgui type name used by raylib-cimgui to the name used by the cimgui
version in `imgui-beef`.

## Keyboard layout

`rlcimgui.c` translates physical raylib keys to the active keyboard layout
before feeding them to ImGui, so `Ctrl+A`, `Ctrl+Z`, cut/copy/paste and undo
follow the key labels on AZERTY, QWERTZ and other layouts. On Linux it
dlopen()s `libX11.so.6` and queries XKB at runtime, so the library keeps no X11
link dependency and works under XWayland.

When linking, cimgui is a C++ static library, so the final executable needs
`-lstdc++` (plus `-lm` and `-ldl`). The `rlCImGuiBeef` project adds these
through `OtherLinkFlags` in its `Linux64` configurations.
