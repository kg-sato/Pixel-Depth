# Design v2 grades

Harsh scale: 5 average, 7 good, 8 rare. From 2026-12-01 01:00 Gemini and Codex are gone, so grades below that line are **self-grades** by Claude against the saved references (rubric in the overnight directive, section 0).

## Phase 1 — UI kit (Gemini 4 Hydrogen Low, harsh)

| Round | Board overall | F1 HUD | F2 Strike | F3 Atlas | F4 Tokens | Delve reference on the same scale |
|---|---|---|---|---|---|---|
| r1 | 6.5 | 6 | 7 | 6 | 7 | - |
| r2 | 6.8 | 6 | 7 | 7 | 7 | - |
| r3 | 6.0 | 6 | 7 | 6 | 5 | - |
| r4 | 6.3 | 6 | 7 | 6 | 6 | - |
| r5 | 6.8 | 7 | 7 | 7 | 6 | 4 |
| r6 | 6.5 | 7 | 6 | 7 | 6 | 5 |
| live p1b | 5.7 | cave 6 | strike 6 | bag 5 | - | 7 |

Plateau: marked blocked at 6.8 and built anyway (logs `Overnight/agy/20261201_00*_uiv2_board_r*.md` in the workspace).

## Phase 2 — Loading diorama board (self-grade, 2026-12-01 01:40)

Frame 1 (loading at 42%) vs `Delve_title.jpg`: **7**. Reads as a lit cross-section at a glance: logo, one tip, the cart on the rail, four strata bands, crystals on ledges, roots and stalactites. Faults: the lanterns hang empty (no flame or light pool on the board), the pet stands below the rail line, the crystal-seam band is uniform speckle with no larger veins.

Frame 2 (curtain lift): **6**. The idea reads, but the halves are a hard crop of the back wall rather than a shaped rock edge.

Frame 3 (layers): **7**. Clear kit, each layer named and sized.

Built anyway at 7 with the lantern flames and pools added in game (the board's own faults are fixed in the Roblox build, not on the board).

## Overnight 2026-12-01 live self-grades (stills in `captures/night/`)

| Piece | Still | Self-grade | Worst faults |
|---|---|---|---|
| Cave HUD after P0 fixes | `p0a_cave.png`, `p3c_camp.png` | 6.5 | round radar and centred pills now; top-left still holds four pills (the board's 3-anchor relayout is not built); captions small (11-13 px) |
| Strike dial | `p1c_strike.png` | 6.5 | brass ring, gold band in the track and ember needle read; the band is thin; the 3D ore behind is dark |
| Loading diorama | `p2load2_0.png`, `p2load2_2.png` | 7 | reads as Delve-like cavern, the cart moves with the load; the jelly-pink logo fights the warm palette; on the ultra-wide Studio view the scene is flat and wide |
| Cave brazier | `p2a_cold.png`, `p2a_lit.png` | 6 | lights correctly, warm flame; the pedestal is a plain stack of blocks |
| Death lunge | `captures/motion/p2deathm_death.jpg` | 5 | the crack sprites draw; the voxel Gloomling reads as dark blocks at 1.8 fps capture, its outline is not clear |
| Town | `p3c_town.png` | 6 | string lights read as laser streaks from the town camera: removed |
