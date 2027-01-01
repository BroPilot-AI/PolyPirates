# Building foundations

The game uses [Rust](../../native/foundations/src/lib.rs) to sample floors and trace base edges. The final [terrain module](../../native/foundations/src/surface.rs) also samples the triangles under the building and returns all exposed foundation faces in one call. Godot transforms the vertices, moves buildings and creates the render meshes and collision shapes. Both backends exchange packed arrays and apply centimetre rounding after a lift. The editor can use the GDScript fallback before the first native build. Both packages include the native libraries.

## Final 2.0 comparison

| Backend | Median for all 51 buildings |
|---|---:|
| v1.5 reference | 703.1 ms |
| Optimized GDScript | 448.3 ms |
| 2.0 Rust | 174.5 ms |

The final Rust path saved **273.8 ms (61.1%)** against optimized GDScript. It won all 12 rounds. [All 36 measurements](foundations-v20.csv) include the v1.5 reference, and the order rotated every round after a warm-up for each backend. The timer includes sampling, edge tracing, placement and building the supports with their meshes and collisions.

The script paths use GDScript terrain queries as well as GDScript foundations. The Rust path uses the native height grid and batches the exposed faces. The reference checks found no changes to placement, support geometry or the 315,954 collision vertices. The [gameplay report](../GAMEPLAY_PERFORMANCE.md) measures loading and active play separately.

## Initial Rust pass against optimized GDScript on the merged game

| Backend | Median for 51 buildings |
|---|---:|
| Optimized GDScript | 436.6 ms |
| Rust | 296.3 ms |

Rust saved **140.3 ms (32.1%)** and won all 12 rounds. The [36 measurements](foundations-v2.csv) also include the v1.5 reference. Each path warmed up once. Order rotated across rounds and the same process ran every trial. The timer encloses the entire settlement pass, including physics and mesh creation. All 51 transforms and supports, render arrays and 315,954 collision vertices matched the reference. The check also compares floor points and edge order between the two current backends.

Windows measurements used the Godot 4.8 headless console and an optimized x86-64 Rust build. The separate [scene comparison](../ISLAND_SCENERY.md) measures the effect on loading. These times overlap. See [the final gameplay comparison](../GAMEPLAY_PERFORMANCE.md) for the additional terrain and sailing work.

## Earlier GDScript comparison with v1.5

| Whole foundation pass | Median | Range |
|---|---:|---:|
| Unmodified v1.5 | 677.9 ms | 663.7–716.5 ms |
| Current GDScript | 434.9 ms | 424.6–443.6 ms |

The foundation pass saved **243 ms (35.8%)**. [24 timed runs](timings-v15.csv) alternated which implementation went first. Each implementation had one untimed warm-up and twelve measured passes inside one headless Godot 4.8 process on a Windows i9-14900K.

Both methods settle the same 51 buildings on 13 islands. The reference script is identical to [v1.5](https://github.com/BroPilot-AI/PolyPirates/blob/v1.5/src/world/BuildingFooting.gd). Each pass starts from the same transforms. The timer covers all settlement work through creating render and physics nodes. World generation, warm-up, verification and resetting fixtures are outside the timer. After each pass the runner checks transforms, mesh arrays and collision faces against the reference. All 315,954 collision vertices matched exactly.

## Reproduction

Run `python tools/build_foundations.py` with Godot closed. To build both packages on Windows with Docker, add `--with-linux`. The helper stages the libraries and extension descriptor under `native/bin/`. Godot registers them on import. The runner verifies the reference file digest before timing.

From the project root in a new PowerShell process, use an empty `build/bench_foundations/` for this run. Remove the scratch directory after saving the results.

```powershell
$baseline = "refs/archive/pp-public/tags/v1.5"
git show-ref --verify --quiet $baseline
if ($LASTEXITCODE -ne 0) { $baseline = "refs/tags/v1.5" }
$dir = (New-Item -ItemType Directory -Path "build/bench_foundations" -Force).FullName
git archive --format=tar "--output=$dir/reference.tar" $baseline -- src/world/BuildingFooting.gd
tar.exe -xf "$dir/reference.tar" -C $dir
Copy-Item "$dir/src/world/BuildingFooting.gd" "$dir/BuildingFooting-v15.gd"
$env:APPDATA = (New-Item -ItemType Directory -Path "$dir/run-$([guid]::NewGuid())").FullName
$env:LOCALAPPDATA = $env:APPDATA
$null | Godot_console.exe --headless --audio-driver Dummy --path . --import
$null | Godot_console.exe --headless --audio-driver Dummy --path . --fixed-fps 60 -s res://tools/bench_foundations/run.gd -- with-rust
```

Append `check-only` after `with-rust` for just the warm-up and geometry comparison. TRIAL lines show zero-based round, variant and total microseconds. CSV rounds start at one. Require `FOUNDATION_DONE failures=0` and no script or engine errors.

The [original prototype measurements](timings.csv) include the former conversion back to nested edge arrays. The v2 comparison uses the same production `BuildingFooting.settle_island` for Rust and optimized GDScript.
