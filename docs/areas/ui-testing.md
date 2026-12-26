# UI: Screenshots, input tests, screen tests

- Screenshots in the cloud: `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -s <script>`. If llvmpipe crashes with "Illegal instruction": `GALLIUM_OVERRIDE_CPU_CAPS=avx`. `-s` scripts reach autoloads via `root.get_node("/root/RunState")`.
- Input tests with real events need `xvfb-run` and `root.warp_mouse` (headless drops report a wrong position); drags need `relative` on the motion events.
- Screen tests load scripts that need autoloads with `load()`, not by class name.
