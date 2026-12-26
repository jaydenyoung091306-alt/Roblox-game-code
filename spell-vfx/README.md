# SpellVFX: catch-spell animations for Spellbound Casters

A drop-in, **visuals-only** animation pack for all 35 catch spells. Each spell is an individually
choreographed sequence (gesture, travel path, focal shape and contact action), not a recoloured
particle preset.

The pack holds no spell data, prices, unlocks, inventory or outcomes. It cannot add a spell to
your game or change a result. Your existing spells pick up their animation by **name** (or an
alias you register), and your server stays the authority for success or failure.

> Status: built and tested outside Roblox (a Lune test harness plus geometry preview renders).
> It has **not** been run inside Roblox Studio yet. See [Limits](#limits-and-what-still-needs-studio).

## Install

Copy these two pieces into your place, by hand or with Rojo (`default.project.json`):

| Source | Destination |
|---|---|
| `src/SpellVFX` (folder of ModuleScripts) | `ReplicatedStorage.SpellVFX` |
| `src/Preview/SpellVFXPreview.client.lua` | `StarterPlayer.StarterPlayerScripts` (optional, Studio-only tool) |

```bash
rojo build spell-vfx/default.project.json -o SpellVFX.rbxlx
```

## Hook it into your existing casting code (client)

```lua
local SpellVFX = require(ReplicatedStorage.SpellVFX)

-- When the cast starts (the player pressed cast and the server accepted it):
local cast = SpellVFX.cast({
	spell = spellName,            -- e.g. "Glacier Cage"; case and punctuation are ignored
	caster = player.Character,
	target = petModel,            -- Model, BasePart, Attachment, CFrame or Vector3
	focus = wandTipAttachment,    -- optional; falls back to tool Tip/Handle, then RightHand
	holdForRelease = true,        -- optional: loop the preparation pose until cast:release()
})

-- Each accepted empowerment beat (Q/W/E). Pass the running total:
cast:empower(beatsSoFar)

-- When your input window closes (only needed with holdForRelease):
cast:release()

-- When the SERVER decides (call it as soon as you know; early results are held until contact):
cast:resolve(succeeded and "success" or "failure")

-- If the cast is interrupted:
cast:cancel("interrupted")
```

If a spell in your game uses a different name from the manifest, register an alias once:

```lua
SpellVFX.alias("Frost Prison", "Glacier Cage")
```

### Options for `SpellVFX.cast`

| Option | Default | Meaning |
|---|---|---|
| `spell` | (required) | Spell name or alias |
| `caster` | (required) | Character model |
| `target` | (required) | Model, BasePart, Attachment, CFrame or Vector3 |
| `focus` | auto | Attachment/BasePart/Vector3 the spell forms at |
| `quality` | auto | `"High"`, `"Medium"` or `"Low"` (auto reads the player's graphics level) |
| `spectator` | `false` | Other players' casts: half the particles, no camera accent |
| `camera` | `true` | Small FOV accent on release and contact (one owner at a time) |
| `reducedMotion` | `false` | Disables camera accents |
| `reducedFlashes` | `false` | Softens bright flashes |
| `duration` | per spell | Cast-to-contact time in seconds (scaled slightly by distance) |
| `holdForRelease` | `false` | Hold the preparation pose until `cast:release()` |
| `maxBeats` | `3` | Beats that count as full empowerment |
| `seed` | random | Fixes the small random variations |
| `speed` | `1` | Per-cast playback speed |
| `linger` | `0.35` | Seconds the finished catch stays before fading |
| `pendingTimeout` | `10` | If no result arrives this long after contact, the cast cancels (it never invents an outcome) |
| `exclusive` | `true` | A new cast by the same caster cancels their previous one |
| `onMarker(name)` | | `Anticipate`, `Form`, `Release`, `Travel`, `Touch`, `Contact`: sync caster animations and sounds here |
| `onContact()` | | Fires at the contact beat |
| `onResolved(outcome)` | | Fires when the resolve animation begins |
| `onResidual(part)` | | On success, the feather/petal/shard/wisp/star the reveal should start from |
| `onFinished(reason)` | | `"success"`, `"failure"`, `"cancel"`, `"timeout"`, `"target_removed"`, ... |

Other functions: `SpellVFX.list()`, `has(name)`, `get(name)`, `cancelAll()`, `setTimeScale(n)`,
`setPaused(bool)`, `stats()`.

### How a cast plays

Every spell runs on the same normalized timeline so caster animations can sync to the markers:

| Phase | Progress | What happens |
|---|---|---|
| Anticipation | 0.00 to 0.15 | Focus shape anchors at the hand; first school cue |
| Formation | 0.15 to 0.35 | The spell's defining shape assembles |
| Hold | 0.35 to 0.40 | Coiled pause; loops here with `holdForRelease` |
| Release / travel | 0.40 to 0.80 | Readable path to the target |
| Touch / contact | 0.80 to 0.86 | The signature catch action |
| Settle | 0.86 to 1.00 | Structure completes and holds while waiting for the server |

Empowerment maps beats to tiers 0 to 3. Tier 1 tightens the silhouette, tier 2 adds a
counter-motion, and tier 3 completes the spell's defining structure. Failure plays the school's
breakup: Fire gutters, Nature rides the wind, Ice faults and slides apart, Death drains down,
Star drifts back to the sky.

The pet's own rig is **never** moved or distorted. Spells only build effects around it, under it
or behind it. Midnight Marionette lifts a shadow copy, not the pet.

## Manifest (35 spells)

"Peak parts" is the most visible parts in one cast at High quality and full empowerment, measured
by the test harness. Medium and Low use fewer segments, and particles scale to 60% and 30%.

| # | Spell | School | Focal shape and contact | Peak parts |
|---|---|---|---|---|
| 1 | Ember Toss | Fire | Coal hops and skips; flame teeth hook over the top | 65 |
| 2 | Cinder Stitch | Fire | Needle laces a zigzag that cinches like a drawstring | 25 |
| 3 | Kiln Bell | Fire | Plated bell drops with a front window; clapper at tier 3 | 57 |
| 4 | Wildfire Fox | Fire | Running fox skids around the target inside a fire ring | 94 |
| 5 | Magma Fault | Fire | Fissure opens; basalt covers hinge closed over molten seams | 78 |
| 6 | Sunforge | Fire | Hammer strikes a brand that stamps down into a clasp | 21 |
| 7 | Phoenix Pyre (hero) | Fire | Folded launch, glide, braking flap; wings wrap with a front gap | 86 |
| 8 | Petal Cyclone | Nature | Lead petals set the wind; flower folds shut, open at the front | 18 |
| 9 | Briar Latch | Nature | Thorned runners bow and click shut like a latch | 81 |
| 10 | Dewdrop Cradle | Nature | Leaves grow and cup; the bead splits onto the leaf tips | 40 |
| 11 | Mothlight | Nature | Moths settle into an arch; big wing panels fold forward | 42 |
| 12 | Bamboo Refrain | Nature | Shoots pop on a rhythm and arc into a basket | 91 |
| 13 | Orchard Keeper | Nature | Lantern fruit swings on a branch; rind lobes cup the target | 24 |
| 14 | World Tree (hero) | Nature | Roots race in, trunk rises behind, canopy; gold sun at tier 3 | 94 |
| 15 | Glacier Cage (hero) | Ice | Frost line, staggered pillars (rear first), short front blades, capstone | 79 |
| 16 | Rime Needle | Ice | Straight cut, halt, snowflake arms fold down at the joints | 49 |
| 17 | Frozen Hourglass | Ice | Cones bracket the target; snow freezes into a bridge | 57 |
| 18 | Skater's Edge | Ice | Blade carves a figure eight; tracks rise and buckle | 66 |
| 19 | Frostjaw | Ice | Slab splits into jaws; offset teeth interleave, open front | 59 |
| 20 | Polar Compass | Ice | Rose expands, needle settles, cardinal walls flip up | 56 |
| 21 | Winter Cathedral (hero) | Ice | Pointed ribs lock overhead; rose window assembles behind | 104 |
| 22 | Wisp Toll | Death | Wisp loops back through the coin; the thread closes a shadow pouch | 52 |
| 23 | Grave Script | Death | Ink glyph crawls, rises as a scroll; curls close on a wax seal | 98 |
| 24 | Hollow Hands | Death | Spectral hands peel upright; fingers curl little to thumb | 71 |
| 25 | Raven's Bargain | Death | Raven banks while its shadow runs straight; winged clasp | 32 |
| 26 | Pale Ferryman | Death | Lantern boat on dark water; the wake lifts into hull sides | 86 |
| 27 | Midnight Marionette | Death | Strings lift the shadow into a curtain knotted overhead | 60 |
| 28 | Storm Crown (hero) | Death | Wings open; gold lightning sketches a crown that snaps on | 70 |
| 29 | Moon Mirror | Star | Crescent rolls in, turns face-on; reflection merges as it closes | 124 |
| 30 | Comet Hook | Star | Stone slings past; its tail hooks back to a pinpoint | 96 |
| 31 | Constellation Loom | Star | Points leap on a beat and fold into a 3D net | 39 |
| 32 | Saturn's Lock | Star | Edge-on ring; the moon drops into a notch, ring snaps vertical | 61 |
| 33 | Aurora Veil | Star | Pleated sheet; curtains sweep past, leaving a luminous seam | 82 |
| 34 | Gravity Well | Star | Streaks bend inward, fragments fall in; disk collapses to a line | 84 |
| 35 | Astral Leviathan (hero) | Star | Whale swims under a sky patch and arches over the target | 123 |

Your game's real spell list wasn't available while this was built. If a name differs, add an
alias. If your game has a spell with no matching animation, `SpellVFX.cast` logs a warning and
returns `nil`, so it can't break the existing cast.

## Assets

Every shape is built from parts (Block, Ball, Cylinder, Wedge), Beams and Trails, using only
built-in `rbxasset://` textures. No asset IDs were invented. If you later author meshes (a bird,
a whale, a fox), replace the matching part groups inside that spell's file. The timing and
contact logic don't depend on the shapes.

## Developer preview

Press Play in Studio and the preview panel appears. Pick a spell, then set empower (0 to 3),
outcome (success, failure, cancel or hold), quality, speed, pause, seed, reduced motion, target
size and near/far distance. Press **PLAY / REPLAY**. **Soak (50 casts)** reports whether the part
pool keeps growing. The script does nothing outside Studio.

## Tests

The tests run outside Roblox under [Lune](https://github.com/lune-org/lune) with a small Roblox
stub layer.

```bash
lune run spell-vfx/tests/run.luau
```

For every spell, the matrix covers:
- empower 0 and 3 with success and failure (markers, contact, residual and placement checks)
- cancel at six points in the timeline
- 30 fps Low with reduced motion, 144 fps Medium, and 60 fps High with frame hitches
- early resolve, hold-for-release, and seek (no particle replay)
- the target removed and the caster leaving mid-cast
- tiny/near, huge/far, uneven-ground, open-air, moving and coincident targets

It also runs rapid recast, four concurrent casts, and a 50-catch soak that checks for leaks,
connections, orphan folders and FOV drift. The latest run: **843 cases, all passed**.

Geometry previews (simple 3D renders of the parts, not Roblox renders):

```bash
lune run spell-vfx/tests/capture.luau /tmp/cap "" 3 success
python3 spell-vfx/tests/render_frames.py /tmp/cap /tmp/png
python3 spell-vfx/tests/sheet.py /tmp/png /tmp/sheet.png Glacier Phoenix
```

## Limits and what still needs Studio

- **Not run in Roblox yet.** Lighting, materials, Beams and Trails, and real frame times can only
  be judged in Studio. Use the preview tool and the MicroProfiler on a low-end device.
- **No character animations.** The pack doesn't play caster Animation assets. Use `onMarker` to
  start your existing caster animations on `Anticipate` and `Release`.
- **Creature reveals** (Rare / Mythic / Divine) are not part of this pack. `onResidual` hands
  your reveal the element to transform.
- **Camera** is limited to a small FOV accent. Composed shots and cuts belong to your game's
  camera system.
- **Sound** isn't included. `onMarker` and `onContact` are the hooks for it.
