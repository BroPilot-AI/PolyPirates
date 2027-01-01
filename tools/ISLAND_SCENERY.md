# Island scenery

## Cache contents

The 13 resources in `src/world/baked` are inputs to a normal Godot export. Each contains a procedural terrain mesh, the height grid used by placement and physics queries, a layout of grass transforms and gradients, and a list of prop candidates. Prop entries contain a scene index, position, scale and yaw. They reference the current biome’s ordered scene lists. No prefab geometry or player state is stored.

## Changing an island

Use a project checkout with the game assets installed. After editing the island data or biome, run these commands from the project root using Godot 4.8. Set the Godot user data directory to a disposable profile first. On Windows, use a new PowerShell process.

```powershell
$env:APPDATA = (New-Item -ItemType Directory -Path "build/check-$([guid]::NewGuid())" -Force).FullName
$env:LOCALAPPDATA = $env:APPDATA
$null | Godot_console.exe --headless --audio-driver Dummy --path . -s res://tools/bake_islands.gd
$null | Godot_console.exe --headless --audio-driver Dummy --path . -s res://tools/check_islands.gd
```

Review the generated resource changes with the corresponding source changes. Rebuild before exporting. If placement rules, height math, or the order of random draws change, increment `SceneryCache.REVISION` and rebake. Keep version-specific resources under their stable island IDs. Remove the matching bake when retiring an island.

## Runtime behavior

- The recipe includes engine version, terrain parameters, scatter settings, ordered scene paths and the incoming random state. Missing or stale resources fall back to live generation. A cache miss leaves the generator and random stream untouched.
- Generated layouts restore the outgoing random state. Mesh instances, terrain collision, grounding, foliage trimming, building foundations and gameplay still run in the live scene. Nothing writes to player saves or the game directory.
- The checker compares every terrain array and placement field with live generation. It also verifies misses after changing the seed, biome count, scene order or random state. Use it as an external script with `--main-pack` for a headless export check.
- Releases use the native library for terrain queries, depth checks and foundations. The editor can use the GDScript fallback. See the [foundation comparison](bench_foundations/README.md).
