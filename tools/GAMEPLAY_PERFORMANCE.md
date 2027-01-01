# PolyPirates 2.0 gameplay performance

Against optimized GDScript, Rust saved **293 ms on scene load** and **0.20 ms per typical sailing tick** on this machine. The [51 building foundations](bench_foundations/README.md) account for most of the loading gain. The slowest sailing frames still vary. These figures cover v2.0. See the [sailing report](SAILING_PERFORMANCE.md) for the v2.1 camera and route changes.

## What changed

The [Rust extension](../native/foundations/src/surface.rs) reads the same triangle heights as the terrain collider. Each of the 13 islands shares its height grid with the foundation builder and the ship depth sampler. The builder submits all exposed edges for a building at once. The ship sampler checks the fixed island positions and returns the highest seabed where islands overlap. Godot still owns the scene, rendering and physics.

A new voyage builds a fresh depth index. Rebuild the index if future gameplay changes an island's transform or adds or removes islands. GDScript remains available for source checkouts without the native extension and for custom ground probes.

## Final Rust build against optimized GDScript

[The direct comparison](gameplay-backends.csv) uses the same 2.0 source tree, scenery caches and route for both modes. Each of six pairs ran the entire game scene once per backend in separate Godot processes. The order alternated. Before each GDScript process the generated extension list was temporarily empty. The original list was restored byte for byte, and the Rust process used the release library. Each process started with an empty player profile. The logs confirm the script runs started without the extension and the native runs used the Rust depth index. All 24 routes across both comparisons reached the same checkpoints.

| Wall time | Optimized GDScript | Rust 2.0 | Change | Rust faster |
|---|---:|---:|---:|---:|
| Main scene ready | 5,667.74 ms | 5,374.30 ms | −5.18% | 6/6 |
| Port median | 12.711 ms | 12.481 ms | −1.81% | 5/6 |
| Port 95th percentile | 18.592 ms | 18.074 ms | −2.78% | 5/6 |
| Sailing median | 8.674 ms | 8.474 ms | −2.31% | 6/6 |
| Sailing 95th percentile | 12.325 ms | 12.373 ms | **+0.39%** | 3/6 |
| Diving median | 8.698 ms | 8.553 ms | −1.66% | 6/6 |
| Diving 95th percentile | 13.491 ms | 13.452 ms | −0.29% | 4/6 |

Rust won all six pairs on typical sailing time. Slow frames were mixed. The median of the six worst sailing samples per backend rose from 15.050 to 16.329 ms. Each maximum represents a single tick out of 150. These short runs do not establish a reduction in stutter.

These source launches load loose project resources. The separate export comparison below uses embedded packs. Compare times within a table because the cost of loading the scene differs between those two setups.

## Export comparison against 2.0-dev

The comparison starts at local 2.0-dev (`4d40a46`), which already had the [scenery cache](ISLAND_SCENERY.md) and [initial Rust foundation work](bench_foundations/README.md). The gains below measure the additional terrain, building and sailing changes. Do not add percentages across the different comparisons.

| Wall time | 2.0-dev | 2.0 | Change | Faster pairs |
|---|---:|---:|---:|---:|
| Main scene ready | 3,388.86 ms | 3,262.20 ms | −3.74% | 6/6 |
| Port median | 12.831 ms | 12.272 ms | −4.36% | 6/6 |
| Port 95th percentile | 18.683 ms | 18.097 ms | −3.14% | 4/6 |
| Sailing median | 8.590 ms | 8.394 ms | −2.28% | 6/6 |
| Sailing 95th percentile | 12.214 ms | 12.335 ms | **+0.99%** | 3/6 |
| Diving median | 8.736 ms | 8.571 ms | −1.88% | 5/6 |
| Diving 95th percentile | 13.677 ms | 13.204 ms | −3.46% | 6/6 |

[Raw results in microseconds](gameplay-v20.csv) cover six alternating pairs of Windows processes on Godot 4.8. Each used its own empty profile, the corresponding exported pack and matching native library. Each pair ran once per version. The loading timer spans the main scene change through the cache check. Each launch recorded 13 cache hits.

The [route](bench_gameplay.gd) seeds the game with 9337, starts in port with 17 ships, sails from Bottle Reef toward the wreck and dives after leaving the helm. Each section waits 90 physics ticks before timing 150 intervals. All 12 runs ended each section at identical positions. For each run, the script sorts the 150 samples and reads indices 75 and 142 for the median and 95th percentile. Each table cell reports the median across the six runs, with changes computed before rounding. The 5,400 headless intervals measure elapsed processing time at fixed simulation steps. They cannot predict displayed FPS.

## Where Rust helped

The initial Godot script profile counted roughly 420,000 terrain queries during load, including 191,000 from foundations. In a sampled sailing tick, 39 shoreline checks spent about 0.20 ms in script. The [prototype timings](gameplay-kernels.csv) compare the original path (`stock`) with a native prototype before integration. They include ten alternating rounds per operation and eight for complete foundations.

| Work per round | Original median | Prototype median | Time saved |
|---|---:|---:|---:|
| TERRAIN · 4,096 triangle heights | 1.358 ms | 0.260 ms | 80.9% |
| SHORE · 4,160 seabed probes | 20.105 ms | 1.829 ms | 90.9% |
| TRIAL · 51 foundations, starting with the initial Rust version | 292.922 ms | 172.815 ms | 41.0% |
| WAVE · 4,096 long-wave heights | 7.114 ms | 0.860 ms | 87.9% |

The isolated native probes bypass the final script wrappers. The gameplay table includes the wrappers. The integrated checks matched 53,248 terrain samples, 4,160 shoreline queries and 315,954 collision vertices across 51 buildings. The scenery check matched 55,900 grass blades and 2,993 prop candidates on 13 islands.

## Water and GPU costs

The wave prototype matched all 40,960 heights. Only five of 65 swell requests in a sampled sailing tick needed the full wave calculation because distant objects skip it. The observed total cost was about 0.019 ms. We kept that calculation in GDScript.

Vulkan Forward+ on the RTX 5070 Ti at 1600 × 900 gave the following median viewport GPU times. A separate run hid the ocean mesh for diagnosis. The difference includes changes to what the camera can see through the water.

| View | Normal | Ocean mesh hidden |
|---|---:|---:|
| Port | 1.690 ms | 1.642 ms |
| Sailing | 3.881 ms | 1.087 ms |
| Diving | 1.300 ms | 1.075 ms |

The sailing view showed the largest difference at 2.79 ms. Rust on the CPU cannot remove that GPU work. A shader experiment at a fixed camera saved about 0.05 ms across six warmed comparisons. The gain was too small to justify changing the water's appearance. The final game uses the original shader.

## Repeating the measurements

From the project directory, use an isolated PowerShell process and the matching Godot 4.8 console. The executable and native library must stay together. For archived builds, put the matching Godot test engine next to the extracted native library and pass the game's executable as `--main-pack` in place of `--path .`. Keep the benchmark script outside the game pack.

```powershell
$env:APPDATA = (New-Item -ItemType Directory -Path "build/bench-$([guid]::NewGuid())").FullName
$env:LOCALAPPDATA = $env:APPDATA
$null | Godot_console.exe --headless --audio-driver Dummy --fixed-fps 60 --path . -s "$PWD/tools/bench_gameplay.gd"
```

Use a fresh profile for each launch and run timing tests one at a time. Check for `hits=13 depth_index=true`, the three TIME lines and a swimming dive endpoint. Use the [foundation benchmark](bench_foundations/README.md) separately to check the GDScript fallback and collision geometry.
