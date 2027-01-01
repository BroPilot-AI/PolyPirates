# Sailing in PolyPirates v2.1

The camera now follows the interpolated ship pose between physics ticks. The hull, deck fittings, captain and crew use that pose while steering, collisions and cannon origins stay at physics time. Boarding and large position changes reset interpolation. The view can trail the simulation by up to one physics tick.

## Sailing at Bottle Reef

The same Godot 4.8 Windows engine read the embedded data from the published v2.0 executable and the v2.1 release executable. Both used the same native DLL, all 13 cached islands and the sailing depth index. Each launch used a fresh profile, seed 9337 and fixed 60 Hz simulation. The test sailed from 50 m short of Bottle Reef toward the wreck, warmed up for 120 physics ticks and recorded 1,200 intervals. The four trajectories matched down to the position hash, `156887315`.

| Run order | Median | 95th percentile | 99th percentile | Maximum | Above 16.666 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| v2.1 | 6.407 ms | 7.868 ms | 8.602 ms | 10.149 ms | 0 |
| v2.0 | 5.963 ms | 10.574 ms | 16.252 ms | 33.439 ms | 9 |
| v2.0 | 6.083 ms | 11.085 ms | 16.541 ms | 33.948 ms | 11 |
| v2.1 | 6.697 ms | 8.336 ms | 9.347 ms | 12.060 ms | 0 |

The median interval increased by about 0.53 ms. The average of the two 99th percentiles fell from 16.40 ms to 8.97 ms. These wall-clock intervals measure work between headless physics signals. They cannot predict the frame rate on a player's monitor.

The v2.0 helm repeated 240 of 480 camera positions at 120 samples per second and 280 at 144. The v2.1 release pack repeated zero at either rate. After a mid-run crew change, the projected gun station and its point on the hull stayed aligned. The deck moved at most 0.022 pixels per frame relative to the camera in straight travel. Turning and camera shake still move the view.

## Towns and the chart

Residents now plan walks in arrival order. The planner starts with 96 units of estimated work per update and adds ten per queued resident up to 176. An individual candidate can exceed the estimate. A danger response interrupts ordinary planning. Over 2,400 ticks, the 95th percentile of completed waits observed across frames fell from 96 ticks with the initial fixed budget to 30 with the adaptive budget. The maximum fell from 140 to 44. The walking check saw all 91 residents move with at least 0.72 m between them.

Offscreen prompts skip text drawing, and visible text has a maximum size. The minimap moves only when the ship approaches it and the opposite corner has space. In the same hard turn, the chart moved above the health bars at 1280 × 720 and stayed on the right at 1600 × 900. Nine sampled deck points cleared the chart in both captures.

## Storm combat at Port Royal

A Windows Vulkan run on a GeForce RTX 5070 Ti used a 1280 × 720 viewport, dummy audio and a storm. The test fired a broadside and return fire, registered five projectiles and took 52 HP off the target. The game rendered 600 frames over 600 physics ticks. The median interval between completed draws was 16.67 ms and the 99th percentile was 17.99 ms. GPU viewport time at the 95th percentile was 2.10 ms.

The first volley still produced a 66.7 ms frame, the only frame over 25 ms. Earlier runs without preparing the muzzle flash and smoke took 107–138 ms. The game now prepares those effects in a temporary offscreen viewport. Driver caches and background load can affect these numbers. Godot reports draw completion and viewport GPU time. This test does not measure monitor presentation latency, variable refresh or low-end hardware.

## Reproduce

Use a checkout with the required licensed assets, imports and [native build](BUILD.md). Run one command at a time from the project root with a fresh Godot profile for each run. On Windows, isolate both `APPDATA` and `LOCALAPPDATA`. Confirm 13 cache hits and an active depth index.

```text
godot --headless --audio-driver Dummy --fixed-fps 60 -s res://tools/bench_gameplay.gd -- pacing
godot --headless --audio-driver Dummy --fixed-fps 120 -s res://tools/bench_gameplay.gd -- camera 120
godot --headless --audio-driver Dummy --fixed-fps 144 -s res://tools/bench_gameplay.gd -- camera 144
godot --headless --audio-driver Dummy --fixed-fps 60 -s res://tools/bench_harbor.gd -- routes
godot --audio-driver Dummy --disable-vsync --windowed --resolution 1280x720 -s res://tools/bench_harbor.gd -- storm
godot --audio-driver Dummy --disable-vsync --fixed-fps 120 --windowed --resolution 1280x720 -s res://tools/bench_harbor.gd -- capture
```

The last two commands need a rendered window. Use `--resolution 1600x900` and `-- capture 900` for the larger capture. To replay a release, run the matching Godot engine alongside the game library, pass the exported executable to `--main-pack` and supply the absolute path to the external script.
