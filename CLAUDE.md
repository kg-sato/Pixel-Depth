# Pixel Depth (`Games/Pixel Depth/`)

Voxel hub + subterranean multi-layer horror/mining game in Roblox Studio (branch `main`, remote `https://github.com/kg-sato/Pixel-Depth`, place `Pixel Depth.rbxl`). Loads alongside `..\..\CLAUDE.md`.

## 1. Hard Invariants
- **Single Studio owner (`NIGHT_SERIAL=1`):** Never run two Studio scripts or pushes in parallel. Stop Play cleanly when switching modes. Never start git worktrees.
- **Never kill background infra:** Do not stop `StudioMCP.exe`, `blender-mcp.exe`, `mcp-for-blender.exe`, `pico-display`, or `pd_hud/server.py`.
- **Script & part budgets:** Keep `src/PixelClient.client.luau` strictly **`< 185,000` chars** (`200,000` Roblox limit). Build client features as `ReplicatedStorage.Shared.*` modules (`M.start(E)`). Register new `ServerScriptService` modules in `spike/night.py`'s `SSS` list. Keep cave counted parts (`L1 + live L2 + Clay`) **`< 12,000`**.
- **Server authority:** Server owns currency, cooldowns (`coolLeft`/`coolSet`), purchases, quest progression, proximity distance (`nearPrompt`), and boss states (`ProfileStore`). Never trust the client.
- **Patch & compile hygiene:** Never insert a `-- comment` mid-line (swallows closing parens/ends). Run `pcall(require, ...)` or `spike/errs.py` after every push.
- **Persistence & commits:** Push via `..\..\tools\overnight\checkpoint.py --repo "Games/Pixel Depth" --push` (max 20 commits/calendar day), rebuild HUD atlas via `..\..\tools\pd_atlas.py`, exit Play to Edit mode, run `save_place`, and verify `.rbxl` mtime + clear temporary `Dev*` Studio attributes.
- **Local read-only subagents (`.claude/agents/`):** `canvas-planner` (Sonnet: Director's Canvas / structural blueprints + edit plans), `rig-math-auditor` (Sonnet: rig joints, bone triangles, script budget), `code-reviewer` (Haiku: pre-push diff check). They only read; the main session owns every edit, Studio action and commit.

## 2. Creative Craft Bar & Director's Canvas Protocol
Permanent rules for every cutscene, reveal, emotion, transition, travel sequence, or event:
- **One creative pillar per focused pass.** Never bundle ten unrelated systems into one edit pass.
- **Build conventions (2026-12-01):** flat detail is a picture, never a loop of Parts or Frames (tiling `Texture`, one-off `Decal`/`SurfaceGui` image, `MaterialVariant`, `SurfaceAppearance`; UI bezels 9-slice `ImageLabel`s, icons/dials/ticks/cracks/gems as sprites). Centre with `AnchorPoint (0.5, 0.5)` + scale 0.5 or a `UIListLayout` row; round masks are a fixed unrotated `CanvasGroup`. Full rules and this game's conversion list: `..\..\Roblox Dev\Research\Process and Tools\Roblox Build Conventions (2026-12-01).md`. Gemini and Codex expired 2026-12-01: self-grade, say so.
- **Banned stubs:** Flat 2D `Frame` overlays pretending to be 3D eyes/portals/glitches/world FX; sub-5° micro-tilts as emotions; full-screen `Lighting.BlurEffect` blurring active 3D characters; single point-to-point linear `Lerp` camera transitions; bare unlit grey rooms; static single-mesh swaps.
- **Single-Prompt Director's Canvas Blueprint:** Whenever the user gives any short creative prompt (even 2–5 words like `"dragon cutscene"`), author a **5-Part Blueprint** before writing code:
  1. **Story & Emotional Arc (3–5 Beats + Terse Captions):** *Stalk -> Foreshadow -> Reveal/Impact -> Settle* with `<= 5`-word captions and SFX cues per beat.
  2. **Whole 3D Canvas & Bespoke Setpieces:** Full 3D props, silhouettes, multi-light rigs (`PointLight`/`SpotLight` key + rim + beam accents), and 3D particles (`ParticleEmitter`, voxel shards/rings).
  3. **Shot-by-Shot Cinematography:** Per-beat curved camera blocking via `Shared.Cine` (Bézier / C1 cubic paths + damped-spring trauma). Hero/NPC/cutscene shots use `DepthOfFieldEffect` (`NearIntensity = 0`, `FocusDistance` & `InFocusRadius` locked to camera-subject distance).
  4. **4-Beat Motion Craft:** **Anticipation -> Overshoot (Action) -> Hitstop/Hold -> Secondary Follow-Through** with bold `20°–75°` joint/rig arcs, `0.4–0.8` stud hops, `±6°–10°` FOV kicks, and ear/tail/cloak lag.
  5. **Multi-Frame Motion Verification:** Tag beats with `Shared.Cine.mark(name)` and prove visible motion via `5 fps` bursts (`0.0, 0.2, 0.4, 0.8, 1.4 s`) in `spike/motion_verify.py` — inspect every strip visually; never treat boolean flags (`TitleState == "done"`) as proof.

## 3. Pre-Build Structural Blueprint (Any Zone, Cave, Building, Arena, or Complex UI)
Before building spatial geometry or major UI, write a 6-part blueprint:
1. **Floorplan & stud dimensions** (main corridors `>= 10` studs wide, compression necks vs. release chambers).
2. **Cross-section & kit assemblies** (`CaveKit`: `TimberPortalFrame`, `StoneButtressArch`, `WallFootTalus`, `RimstoneCurb`, `PlankBridge` — no raw 90° box walls meeting bare floors).
3. **3-band vertical stratification** (`0–4` floor/talus, `4–14` ribs/ore/sconces, `14+` vaults/roots/speleothems).
4. **Lighting hierarchy (`LightingStyle = Realistic` set in Edit mode):** Cool ambient vs. warm main-route pools vs. accent shafts; never place PointLights `>= 1.0` within 3 studs of pale parts (`Rubber` first-person viewmodels, walk-up lamps `0.3–0.45`).
5. **Gameplay coupling:** Zipline clearance `>= 8` studs, clear boss sightlines/lanes, NPC portrait clearance `5.5–7` studs, deposits grounded on visible solid rock (`GroundSnap`).
6. **Camera checkpoints:** Exact still/motion frames verified before moving on.

## 4. Current Architecture Snapshot (Active Systems Only)
- **Camera & World:** Third-person elevated Town (`HubBuilder`); first-person procedural voxel Caves (`CaveV2` + `CaveKit` + `GroundSnap` + Terrain pools + `ClayCaves`). Spatial menus tilt `3.2°`; `RoofFade` fades per station (`0.25 s`, `RoofFadeTarget`).
- **Native Typography & UI:** `C.GUM.on = false`, `C.UI_TEXT = "native"`. `Shared.UiType` assigns `FredokaOne` (display), `Nunito` Bold (body), `RobotoMono` Bold (digits) (`UiRole` overrides, `NoType` skips). `Shared.TextFloor` enforces min readable size + `TextTruncate.AtEnd` (`NoTruncate` for typewriters) + `ClipsDescendants` / `UIPadding`.
- **Cinematics & Movement:** `Shared.Cine`, `Shared.UiMotion`, `Shared.NpcStage`, `Shared.TitleMenu`, `Shared.LoadingScreen` (+ `ReplicatedFirst.Splash`), `Shared.Sprint` (`1.5×` / `1.25×` heavy), `Shared.ToastManager`, `Shared.JourneyUI`, `Shared.PetCompanion`.
- **Voxel Rigs:** High-density articulated pets (`design3d/pets/pet_vox.py` -> `Shared.PetRigData`, attribute `Voxel`) and 13 NPCs/Bosses/Enemies (`design3d/chars/npcs_vox.py` -> `Shared.CharRigData`, `Shared.CharRigs`, attribute `Npc`, never `Voxel`). Every bone `< 20,000` triangles.

## 5. Verification Gates
- **Live control & build check:** `python spike/night.py push|play|stop|sizes` (`warn_check.py` + `errs.py` -> `0` errors).
- **UI Doctor (`1914×741` Desktop AND `1274×619` Phone):** `python spike/ui_doctor.py selftest` + `python spike/ui_doctor.py tour <tag>` (`0` H findings).
- **Animation & Rig Doctor:** `python spike/anim_doctor.py selftest` + `rigs` + `scan <tag> [--fx <event>]` (`0` H findings).
- **Terrain Doctor:** `python spike/terrain_doctor.py selftest` + `audit-seeds` + `gate <tag> --vs <old>` (`0` H findings, `zfight_scan.luau`, `cave_mesh_audit.luau`).
- **Motion Proof (`5 fps` bursts):** `NIGHT_SERIAL=1 ..\..\Hunyuan3D\.venv\Scripts\python.exe -I spike/motion_verify.py <scene> <tag>` (visually inspect `captures/motion/<tag>_*.jpg`).
- **End-of-milestone save:** `checkpoint.py --repo "Games/Pixel Depth" --push` -> `pd_atlas.py` -> Studio Edit mode -> `save_place`.

## 6. On-Demand Vault References (Read When Needed — Do Not Duplicate Here)
- **`Dev*` test hooks, Studio/Luau/Rig lessons & full script flags:** `..\..\Roblox Dev\Projects\Pixel-_\Dev Reference and Test Hooks.md` (full pre-2026-11-29 history: `CLAUDE.md Archive (2026-11-29).md`)
- **Project Hub, Systems, Progression & Bugs:** `..\..\Roblox Dev\Projects\Pixel-_\Pixel-_ Hub.md`, `Systems.md`, `Catalog.md`, `Backlog.md`, `Bug Log.md`, `Briefs/`
- **Shared Tooling & Art Research:** `..\..\Roblox Dev\Research\Index.md`, `..\..\Roblox Dev\Research\Process and Tools\Tool Connections.md`
