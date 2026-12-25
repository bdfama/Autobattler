# UI: Screenshots, input tests, screen tests

- Input tests with real events need `xvfb-run` and `root.warp_mouse`: headless drops report a wrong position.
- Screenshots in the cloud: `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -s <script>` (if llvmpipe crashes with "Illegal instruction": `GALLIUM_OVERRIDE_CPU_CAPS=avx`; drags need `relative` on the motion events); `-s` scripts reach autoloads via `root.get_node("/root/RunState")`.
- Screen tests in `tests/bond_ui_tests.gd` load scripts that need autoloads with `load()`, not by class name.
