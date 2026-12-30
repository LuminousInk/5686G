# Yard material sources

The game carries the complete runtime library in `src/afterstorm/landscape/maps`. Its license records the CC0 authors, sources, and SHA-256 values of all inputs and the reduced mesh. `manifest.json` lists the exact Poly Haven files. Neither a network connection nor these build tools is required to play.

From the repository root, verify the installed maps with the Python standard library.

```sh
python tools/afterstorm/landscape/rebuild.py
```

To regenerate a separate copy, use Python 3.12 with NumPy 2.3.5, Node.js 24 and meshoptimizer 0.24.0. The working cache and output in this example are temporary and separate from the checkout.

```sh
work="$(mktemp -d)"
python -m venv "$work/env"
"$work/env/bin/python" -m pip install numpy==2.3.5
npm install --prefix "$work/cache" --ignore-scripts --no-save meshoptimizer@0.24.0
"$work/env/bin/python" tools/afterstorm/landscape/rebuild.py \
  --cache "$work/cache" --output "$work/maps"
```

The rebuild verifies each input, remaps Dario Barresi's Rock Face 01 scan from 20,174 to 677 triangles, orients the cut and verifies the final GLB before writing a fresh output directory. For repeat builds, `--offline` uses the populated cache. Godot retains the map import settings and identifiers in the checkout.
