# Voyage HUD and physics review

## Play the route

Start a new voyage, watch or skip the wreck and answer Mara. The gold rim marker gives the bearing to the current objective. North stays at the top. The blue arrow shows the captain’s heading. Press **M** for the archipelago chart or hold **Alt** for the pointer and select **Chart**. On the default pad use **D-pad Up**. Use **Close**, **Esc** or the pad’s cancel button to return. The chart shortcut follows rebinding. Alt only releases the pointer if no gameplay action uses it.

At sea the first sailing lesson shows steering, sails and the local disembark action. Hull damage takes priority. Anchor with **X**, press **R** once per leak, then **C** to bail until dry. The prompts track keyboard and pad bindings. Patch leaks before bailing so the hold stays dry. A full repair clears damage instructions. Reading a chart, log or crew roster leaves time running. A live warning shows the flood level and remaining time if the ship is sinking. Close the screen to act.

At five discovered islands the chart moves island names into a numbered list. The list uses blue for a nearby island. The numbers below the chart key identify ports that need supplies. Press **L** or the indicated controller button to switch between symbols and faction names. The gold diamond marks the course. During a swim the controls show how to rise or dive, with an ascent prompt at a quarter of your breath or sooner if depth and vertical swim speed call for a longer ascent.

### Stop at a tavern

Walk inside until the drink prompt appears. Order rum with the interact button. The captain puts away the weapon and takes a free stool within reach or drinks standing. The price comes out once and the drink restores up to 15 health. Leave with the dialogue button to draw the same weapon again. Keep an eye on the street. Damage interrupts the drink.

### Read a fight

Draw the cutlass and face the attacker. The arrow shows where the earliest threatening swing comes from relative to the camera. The guard checks the captain’s facing. The ends of the bar meet on impact. Press block during **PARRY**, then strike on **COUNTER**. A successful parry turns the cutlass aside and staggers the attacker. You can counter as soon as the cue appears, even while the captain is finishing the motion. A stationary captain turns toward the parried blade. Moving gives you control of facing again. **PARRIED** alone means the guard succeeded without a clear return strike. After a recent press, **BLOCK** signals a partial guard. With too little stamina, move clear instead. Solid cover at chest height interrupts a cut. A new windup takes priority over readings from a previous hit.

The gauges show health and stamina ashore. At the helm the same space shows hull condition, sail trim and the requested turn. The firing side is independent. Underwater they show health, remaining air in seconds and depth. The rise action replaces depth when air runs low. Routine notices wait during an urgent ascent and resume when you can breathe.

## Replay the checks

With a disposable profile and closed stdin, run `Godot_console.exe --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://test/integration/test_combat_readout.gd`. The replay checks three sword animations and four simulated controller duels, including both edges of the guard and remapped buttons. It also measures the gun carriage, muzzle position, case lantern and sinking net. The duel runs on a separate test deck with background encounters disabled. The voyage routes keep the rest of the world active.

With a disposable profile, run `Godot_console.exe --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://test/integration/test_voyage_hud.gd` and pipe in closed stdin. The replay checks north wrap, course direction, pointer events on both chart buttons, competing notices, a breach while the chart is open, repair order, changed Alt bindings, the Settings exit, death and control after revival. It samples 640×360, 800×450, 960×540, 1280×720 and 1600×900.

The opening, controller and full gameplay routes use separate profiles. Use headless tests during development. Graphical Godot runs can confine the Windows cursor even on a separate desktop. Save native capture checks for a dedicated test machine or an explicitly requested graphical session. With a long shortcut such as BracketRight the button keeps the word Chart and its tooltip gives the binding. Check a physical controller and the audio mix on hardware before a public release.

## Bob physics in Godot

The port and starboard carriages sample an inward displacement of 0.1995 m at 0.20 s. The muzzles stay fixed for shot calculations. At the nursery the visible mesh drops 1.05 m while the quest stops accepting cuts immediately. The salvage case has a brass latch, clear-coated emissive lens and one shadowless light with a 2.6 m radius. Its light fades from 12 to 17 m.

Rebuild the two motion curves with Bob 2.0 in the ignored build directory. The scripts model a sliding carriage and a falling weight. The bake keeps displacement along the intended axis. Godot owns collision, hits and quest state.

```powershell
bob eval --scene --out build/recoil.glb tools/cannon_recoil.pipe
bob eval --scene --out build/net.glb tools/net_sink.pipe
# Use an isolated Godot profile as above.
$null | & Godot_console.exe --headless --audio-driver Dummy --path . -s res://tools/bake_action_motion.gd -- "$PWD/build/recoil.glb" "$PWD/build/net.glb"
```


Tested the [Bob 2.0 release](https://github.com/Bndrwe/bob/releases/tag/v2.0) separately from the installed Bob 1.4 tools. Seven small original scenes used `render(frames=24,fps=24)`. Each went through `bob eval --scene --out example.glb example.pipe`, then Godot 4.8’s GLTFDocument and AnimationPlayer. For each clip the check counted tracks with at least one key different from the first, advanced playback by 0.4 seconds and counted physics bodies and joints in the generated scene.

| Test object | GLB bytes | Changing tracks | Suggested use |
|---|---:|---:|---|
| Falling crate, drop | 3,316 | 2 | Breakaway cargo in a scripted wreck |
| Lid, hinge | 3,224 | 2 | A treasure chest opening |
| Drawer, slider | 2,240 | 1 | A scripted reveal at the customs desk |
| Pushed crate, push | 4,100 | 3 | A dockside collision in a cutscene |
| Hanging cord, rope | 63,288 | 38 | Short decorative tackle |
| Pinned flag, cloth | 56,180 | 25 | A background pennant after checking its loop |
| Deforming ball, soft | 100,124 | 25 | Low priority for this game |

Every GLB contained animation. None created a PhysicsBody3D or Joint3D. The rope used rotation tracks. Cloth and soft used 25 blend shapes each. These sizes describe these samples only. They do not measure game frame time. Keep interactive collisions, wind, moving decks, rigging that must react to the player and ship motion in Godot. The Skull Cove stash uses the simulated rotation of a lid with its hinge on the back edge. Opening and closing the chest plays the curve in both directions. The original mesh and collision shape stay together. A change in the captain's purse refreshes the choices without restarting the lid.

To rebuild the clip, use Bob 2.0 to run `bob eval --scene --out build/lid.glb tools/haven_lid.pipe`. With an isolated profile run Godot headless with `-s res://tools/bake_haven_lid.gd -- res://build/lid.glb`. The game needs only [the rotation curve](../src/campaign/haven_lid.tres).

Port Royal and Tortuga use [a smaller lid](loft_lid.pipe) with a 78-degree stop. Rebuild it with `bob eval --scene --out build/loft.glb tools/loft_lid.pipe` and the same headless baker with `-- res://build/loft.glb loft`. [ChestLid](../src/campaign/ChestLid.gd) reverses from the current angle when the player quickly cancels or reopens a stash.

## Godot Asset Store integrations

The review covered the first 24 [listings](https://store.godotengine.org/search/?query=&uses_ai=0&sort=reviews_desc). These three MIT add-ons now run in the game. Their GDScript sources and licenses are in `addons/`. Editor plugins are optional.

- [Dialogue Manager](https://store.godotengine.org/asset/nathanhoad/dialogue-manager/) 4.3.0 loads the ten books listed in [VoyageDialogue](../src/story/VoyageDialogue.gd). Story scenes, encounters, lessons, crew exchanges and street dialogue use the same cue lookup. The shared panel accepts a DialogueLine. Replies use named outcomes or numbered shortcuts. The game fills in generated inventories, player names and prices after parsing so they remain literal text. After editing a dialogue book, run the headless engine with `-s res://tools/bake_voyage_dialogue.gd` in an isolated profile and save the regenerated `src/story/compiled_dialogue.res`.
- [YARD](https://store.godotengine.org/asset/elliotfontaine/yard-yet-another-resource-database/) 1.3.2 indexes [quests](../src/quests/catalog.tres) by title and [items](../src/items/catalog.tres) by type. Preserve the save key and item sort order, import the resources and run Godot headless with `-s res://tools/index_quests.gd`. The logbook can look up objectives before a director spawns.
- [Godot State Charts](https://store.godotengine.org/asset/godotneers/godot-state-charts/) 0.22.5 routes [12 input states](../src/world/VoyageChart.gd) across the captain, helm, small craft, map and interaction prompts. The [HUD replay](../test/integration/test_voyage_hud.gd) checks the chart, settings, death and revival. Boarding, anchoring, swimming, diving and opening a conversation can all change the available interaction within one frame. [Reef guidance](../test/integration/test_reef_guidance_smoke.gd) checks the overlap with floating cargo. [Coastal stories](../test/e2e/test_e2e_coastal_stories.gd) covers both receipts outcomes, a reload and the pilot round trip.

## Other candidates

| Store listing | Where it could help | What would justify adopting it |
|---|---|---|
| [LimboAI](https://store.godotengine.org/asset/limbonaut/limboai/) 1.8.1, Godot 4.6+ | Give one boarding party a lookout, a flanker and a retreat decision. Inspect decisions with the behavior tree debugger. | Confirm native extension loading on Windows and Linux. Compare missed attacks, stuck enemies and physics frame times with the same crew and encounter seed. |
| [Phantom Camera](https://store.godotengine.org/asset/ramokz/phantom-camera/) 0.12.1.1, Godot 4.4.1+ | Frame a captain and a merchant together in a new shore conversation. | Return control without a jump, skip cleanly and leave [Wreckage](../src/cinematic/Wreckage.gd) and the moving helm camera intact. |
| [Sky3D](https://store.godotengine.org/asset/tokisangames/sky3d/) 2.1, Godot 4.3+ | Test moonlit smuggling and a squall over the harbor. | Feed one world clock and [weather system](../src/world/Weather.gd) into the sky. Compare fog, sail readability and GPU frame time on a dedicated graphics test machine. |

### Keep, defer or skip

| Listings | Decision for PolyPirates |
|---|---|
| [GUT](https://store.godotengine.org/asset/bitwes/gut/) | The development checkout used GUT 9.7.1 with Godot 4.8 to run 1,401 unit tests. The public headless replays above work without GUT. |
| [Terrain3D](https://store.godotengine.org/asset/tokisangames/terrain3d/), [TerraBrush](https://store.godotengine.org/asset/spimort/terrabrush/), [Road Generator](https://store.godotengine.org/asset/theduckcow/road-generator/) | Defer a terrain conversion. Authored heightmaps and roads would need to preserve the generated shorelines, building foundations, landing positions and Rust sampling. There is no measured speedup here. |
| [GodotSteam](https://store.godotengine.org/asset/godotsteam/godotsteam-gdextension/), [GD-Sync](https://store.godotengine.org/asset/gd-sync/gd-sync-godot-multiplayer-plugin/) | Revisit with a Steam distribution plan or an explicit multiplayer requirement. |
| [@icons](https://store.godotengine.org/asset/voxy/at-icons/), [Little Camera Preview](https://store.godotengine.org/asset/anthonyec/little-camera-preview/), [Lit](https://store.godotengine.org/asset/fading-lantern-games/lit-2d-lighting-engine/) | These target editor node icons, editor camera previews and 2D lighting. The preview lists support through 4.7.x. None directly solves the 3D sailing HUD. |
| [Cogito](https://store.godotengine.org/asset/philip-drobar/cogito/), [Sound FX Starter Pack](https://store.godotengine.org/asset/ovani-sound/sound-fx-starter-pack-vol/) | The first-person template overlaps existing player systems. Review the sound pack’s proprietary license and audition individual effects only if a specific sound is missing. |
| [Script-IDE](https://store.godotengine.org/asset/maran23/script-ide/), [GDScript Formatter](https://store.godotengine.org/asset/gdquest/gdscript-formatter/), [Kanban Tasks](https://store.godotengine.org/asset/holonproduction/kanban-tasks/) | Optional editor conveniences. Avoid a repository-wide reformat or a second task board during gameplay work. |
| [Ziva](https://store.godotengine.org/asset/ziva/ziva/), [Godot AI](https://store.godotengine.org/asset/dlight/godot-ai/), [Orca](https://store.godotengine.org/asset/cold-atom/orca-ai-agent-for-godot/), [Godot MCP Toolkit](https://store.godotengine.org/asset/npgamedev/godot-mcp-toolkit/) | These assist editor automation. Keep the current headless testing workflow and avoid another editor process. |
