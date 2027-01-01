# Island scenery and foundation performance

## Initial v2 foundation comparison on the merged game

Rust reduced median time to the main scene by **192 ms (5.5%)**. It was faster in all 12 pairs. The median within-pair saving was 177 ms, with a range of 66 to 255 ms. [Raw launch data](bench_foundations/scene-v2.csv) uses microseconds for scene measurements.

| Windows, Godot 4.8 headless | Scene ready | Through eight physics ticks |
|---|---:|---:|
| Optimized GDScript | 3.512 s | 5.090 s |
| Rust geometry | 3.321 s | 4.848 s |

Both paths used the same Windows export of the merged v1.6 game with the Rust extension installed. Each launch built 14,995 nodes and hit all 13 scenery caches. After one warm-up per mode, 12 pairs alternated which ran first. Every launch ran in a separate process with an empty profile. The pack displayed 1.6 during measurement. [The final comparison](GAMEPLAY_PERFORMANCE.md) measures 2.0 against 2.0-dev.

The [scene timer](bench_island_load.gd) starts at the scene change. It excludes engine startup, extension initialization, the menu and the opening film. Both paths paid the same library startup cost. Process time in the CSV includes startup and shutdown. These headless tests measure loading and give no estimate of rendered FPS. The [foundation pass](bench_foundations/README.md) occurs during the scene load, so the two savings overlap.

To repeat a pair, use a fresh profile under `build/` for each command and the same Windows export both times. From the project with the built extension, run the editor console with `--headless --audio-driver Dummy --path . --fixed-fps 60 --main-pack <absolute-exe-path> -s <absolute-path-to-tools/bench_island_load.gd>`. Append `-- gdscript` or `-- rust`. Check the backend, island count, cache hits and node count on every SCENE_BENCH line.

For package checks outside the project, unpack the archive in a temporary directory under `build/`. Place a matching Godot editor binary beside the extracted executable and native library. Run that editor headless with `--main-pack` and the absolute path to the test script. This checks the library inside the archive.

## Earlier combined build against v1.5

The earlier build used cached scenery and optimized GDScript foundations. Over six launches per build, the two changes reduced median scene loading by **943 ms (21.7%)**. The table uses the median of each build’s six timings.

| Windows pack | Scene ready | Observed range | Through eight physics ticks | Time saved vs v1.5 |
|---|---:|---:|---:|---:|
| Published v1.5 | 4.346 s | 4.122–5.404 s | 5.930 s | — |
| v1.5 plus scenery cache | 3.630 s | 3.523–3.859 s | 5.212 s | 716 ms (16.5%) |
| Cache plus optimized GDScript | 3.403 s | 3.225–3.753 s | 4.956 s | 943 ms (21.7%) |

The combined build beat v1.5 in every round and the cache-only build in five of six. It cut the cache-only median by another 227 ms (6.2%). In round five it trailed cache alone by 48 ms. This round also had the slowest v1.5 time. All samples are included in the [18 launch measurements](island_load_v15.csv).

### Method and scope

- The [v1.5 release](https://github.com/BroPilot-AI/PolyPirates/releases/tag/v1.5) at `9855bd7` supplied the actual Windows baseline. The ZIP matched GitHub’s SHA-256 digest `293c782dbdf0ba2b89fad8a02bc6ff6ae0e37239c6f5dc261f3b5522c225bb9f`.
- The two local packs used the same v1.5 staging directory, runtime assets, 128-pixel compass import and Godot 4.8 release templates. Only `src/world/BuildingFooting.gd` changed between the two exports. Both local builds keep the v1.5 version string for comparison. Neither is a published release.
- Each of the six possible orders ran once. Each launch used a new process, a fresh profile and the same Windows Godot 4.8 headless executable on an i9-14900K. The filesystem cache stayed warm. Every pack produced 13 islands and 14,995 nodes. Both experimental packs hit all 13 caches. The Rust extension was absent from every timed run.
- The [timer](bench_island_load.gd) measures the main scene change until `scene_changed`, then takes a second reading after eight physics ticks. Both columns start at the same instant. These CPU measurements exclude the menu and opening sequence. They cannot predict rendered frame rate.
- The local Windows ZIP grew from 117,106,399 to 120,278,094 bytes, about 3.17 MB. The Linux archive grew from 109,987,968 to 113,160,873 bytes. Both used the v1.5 level-9 packaging script. The Linux pack was read with the Windows engine.

### Gameplay and geometry checks

The published Windows pack and the combined Windows pack matched on the height grids, terrain surfaces, grass transforms and gradients, scatter random state, and every foundation’s world transform, render surface and collision faces. The comparison covered 51 supports and 315,954 collision vertices. The combined game also passed the 18-step free-roam test through the dive, recovery, reboarding and delivery to Jocelyn.

Set `$projectRoot` to this checkout and `$absoluteScriptPath` to the absolute path to `tools/bench_island_load.gd`. Enter the folder containing the extracted game and use a new profile for each invocation.

```powershell
$env:APPDATA = (New-Item -ItemType Directory -Path "$projectRoot/build/bench-$([guid]::NewGuid())").FullName
$env:LOCALAPPDATA = $env:APPDATA
Godot_console.exe --headless --audio-driver Dummy --main-pack .\PolyPirates.exe --fixed-fps 60 -s $absoluteScriptPath
```

## Cache contents

The 13 resources in `src/world/baked` are inputs to a normal Godot export. Each contains a procedural terrain mesh, the height grid used by placement and physics queries, a layout of grass transforms and gradients, and a list of prop candidates. Prop entries contain a scene index, position, scale and yaw. They reference the current biome’s ordered scene lists. No prefab geometry or player state is stored.

## Changing an island

Use a project checkout with the game assets installed. After editing the island data or biome, run these commands from the project root using Godot 4.8. Set the Godot user data directory to a disposable profile first. On Windows, use a new PowerShell process.

```powershell
$env:APPDATA = (New-Item -ItemType Directory -Path "build/check-$([guid]::NewGuid())" -Force).FullName
Godot_console.exe --headless --audio-driver Dummy --path . -s res://tools/bake_islands.gd
Godot_console.exe --headless --audio-driver Dummy --path . -s res://tools/check_islands.gd
```

Review the generated resource changes with the corresponding source changes. Rebuild before exporting. If placement rules, height math, or the order of random draws change, increment `SceneryCache.REVISION` and rebake. Keep version-specific resources under their stable island IDs. Remove the matching bake when retiring an island.

## Runtime behavior

- The recipe includes engine version, terrain parameters, scatter settings, ordered scene paths and the incoming random state. Missing or stale resources fall back to live generation. A cache miss leaves the generator and random stream untouched.
- Generated layouts restore the outgoing random state. Mesh instances, terrain collision, grounding, foliage trimming, building foundations and gameplay still run in the live scene. Nothing writes to player saves or the game directory.
- The checker compares every terrain array and placement field with live generation. It also verifies misses after changing the seed, biome count, scene order or random state. Use it as an external script with `--main-pack` for a headless export check.
- The project needs no native library to build or play. The optional foundation benchmark has its own ignored directory and runs only on explicit invocation.

## Earlier cache-only comparison against v1.4

Six fresh Windows pack launches per version on an i9-14900K, alternating the order in each pair. The same Windows Godot 4.8 headless executable ran both embedded packs with dummy audio and a fresh profile each time. All runs produced 13 islands and 14,995 scene nodes. All v2 runs used every bake.

| Version | Median main scene load | Observed range |
|---|---:|---:|
| v1.4 | 4.377 s | 4.283–5.437 s |
| v2 cache | 3.645 s | 3.571–3.724 s |

The median difference was 732 ms (16.7%). A separate v2 timer smoke check took 4.873 s. It had no v1.4 partner and prompted two extra matched runs. The original four pairs showed a similar 16.0% reduction. The measurements include the slowest paired v1.4 launch.

The 13 compressed resources total 3,336,099 bytes. Both Windows and Linux packs passed the same data comparison under the Windows engine. The Linux test reads the embedded pack and does not exercise the Linux executable.

Use [the scene timer](bench_island_load.gd) with a fresh profile per launch. Set the script path before changing to the directory containing the extracted game. Run from there to avoid the editor project’s files.

```powershell
Godot_console.exe --headless --audio-driver Dummy --main-pack .\PolyPirates.exe --fixed-fps 60 -s $absoluteScriptPath
```

The timer starts at the main scene change and stops on `scene_changed`. It excludes process startup, menus, opening cinematic, eight settling ticks and rendering. The machine’s filesystem cache stayed warm. [Raw launch measurements](island_load_timings.csv) and the separate [foundation comparison](bench_foundations/README.md) cover different scopes. Only the scenery cache is active in these builds.
