# Current State

Snapshot: 2026-11-28

## Repository reset — D-026 (HISTORICAL CHECKPOINT; NOT THE CURRENT TREE)
- The user explicitly requested a PMCS-only source reset. That reset was committed directly to main as 6f19acfe1b05edd9d668705498a588b161db2d57; at that exact commit, the inspected tree contained PMCS/ only.
- The PMCS-only state was subsequently superseded by the new source reconstruction beginning at 33c0cba37f2554d60c598f03c30d1a5bf916fbeb. The current main tree now contains a fresh Godot project, gameplay source, tests and Android workflow.
- Pre-reset source was not restored wholesale. The current implementation is a new post-reset reconstruction based on PMCS and the detailed The Final Earth 2 reference audit.
- Current CI evidence and the active source SHA are recorded in the later "Initial city foundation — CI VERIFIED" and subsequent feature checkpoint sections below. The successful initial source CI run is 46188415591; this build is not physical-device validated and does not complete the City Completion Gate.
- Historical module maps/source notes must not be confused with the post-reset source map additions at the end of PMCS/CODE_MAP.md.
- Continue directly on main in small, tested vertical slices, as required by AI_RULES.md. Do not restore old code wholesale.
- Detailed The Final Earth 2 systems research is recorded in PMCS/REFERENCE_AUDIT_THE_FINAL_EARTH_2.md. D-027 requires the original city UI to yield to a future playable space context in the same persistent world session.


## Current implementation priority — D-024
- The user changed the implementation sequence: finish the city/colony management phase, with broad feature coverage described in PMCS/CITY_PHASE.md, before implementing playable space systems.
- D-020's local-system v1 destination remains accepted; this is a sequencing decision, not a deletion of space scope.
- During the city phase the game must stay in the city/local surface view. Existing rocket/flight code is dormant and must not be exposed as playable UI or trigger the planet reveal.
- The eventual city-to-space experience remains one persistent world/session under D-023 and modular under D-022.
- City completion is not claimed until every item in the City Completion Gate has been implemented, tested, and accepted by the user.
Default branch: `main`
Repository: DreamingbullyYT/my-engine-

## Historical pre-reset baseline — NOT CURRENT SOURCE
The following implementation notes and CI references record what was present before D-026. They are retained for continuity and forensic comparison only. They are not claims about the current main tree.

## Historical verified baseline
- Official Godot 4.7.2-stable project; Godot source is not forked or modified.
- M1 baseline run #5 succeeded: https://github.com/DreamingbullyYT/my-engine-/actions/runs/46042193393.
- Latest pre-gameplay M1 run #24 succeeded after removing the redundant editor-import process: https://github.com/DreamingbullyYT/my-engine-/actions/runs/46066459602.
- Run #24 Android ARM64 artifact: dream-engine-m2-b7ae7e6b829bd71be60d1b8b2b644a309ca931ba-android-arm64, artifact ID 15230074820, 29,650,481 bytes; expires 2026-12-27.
- M1 physical-device launch, visible UI, touch, pause/resume remain pending user confirmation.
- GDScript is the accepted primary language for ordinary `.dmod` mods (D-010). Mods are trusted code, not sandboxed.
- Modular-by-default architecture is accepted (D-022). The colony/production/rocket domain logic exists, and its original headless smoke test passed on commit 51e2fc43bacba6432c8d841a0e28e7ec426cac2b (Actions run 46136155425). The planet-first circular overview in rendering/planet_view.gd is explicitly REJECTED as the main player view under D-023. The replacement city-first world camera, launch-pad reveal, single-scene diagnostics overlay, and rocket camera-follow/return behavior are now implemented in source on main; the updated CI smoke test and Android export are pending. The nearest additional celestial destination and mission-return rewards are not implemented because no authored body catalogue/exploration service exists yet.
- All work after the one-time M2 transition PR is committed directly to `main`.

## M2 — Dream Runtime GDExtension
- Separate C++ GDExtension in `native/dream_runtime/`; official Godot source remains untouched.
- Official `godot-cpp 10.0.0-stable`, pinned to `507ed9d840c01a3c5b2a39af8bb4000bfac30bf5`.
- SCons build helper compiles Linux x86_64 and Android arm64-v8a.
- Diagnostic GDScript probe checks native class registration, string return, and `20 + 22 = 42`.
- Boot screen reports native loading status.
- M2 Actions run #12 succeeded: https://github.com/DreamingbullyYT/my-engine-/actions/runs/46052597705.
- Run #12 compiled both native targets, exported and validated the Android ARM64 debug APK, and uploaded artifact ID 15224884512 (29,635,841 bytes).
- M2 integration PR #1 was merged into `main` as commit `c79b5d8cb48f70fe845da4e09f870b256d371aff`, after both required PR checks passed.
- CI deliberately does not run Godot headless runtime tests. The APK must still be installed on a physical Android device to prove native loading.
- **M2 status: CI compile/export VERIFIED; Android device load PENDING.** Do not call M2 fully complete until the user confirms the boot screen shows `Native C++: OK · 20 + 22 = 42`.

## M3 — External GDScript runtime loading
- Added `mods/mod_runtime.gd` as a small autoload-owned runtime loader.
- The M3 diagnostic writes a sample GDScript to `user://mods/_m3_external_probe.gd`, reads it back from app-private storage, compiles it with `GDScript.reload()`, instantiates it, and executes its entry method.
- The external script calls back into the host runtime; the UI displays success/failure and the loader logs the source path.
- Added a touch button and status label to run the proof manually.
- M3 Actions run #18 succeeded: https://github.com/DreamingbullyYT/my-engine-/actions/runs/46057843776; Android ARM64 APK artifact ID 15228256470 (29,639,009 bytes; expires 2026-12-27).
- **M3 status: IMPLEMENTED; CI COMPILE/EXPORT VERIFIED; physical-device execution PENDING.** This does not yet prove arbitrary third-party scripts or Android file-picker import.

## M4 — .dmod package manager (initial implementation)
- Added `mods/mod_package_manager.gd` and registered `ModPackageManager` autoload.
- `.dmod` is a ZIP archive with root `mod.json`, a GDScript entry path, API version 1, semantic numeric version, and exact-version dependency declarations.
- Implemented package size/entry-count limits, path traversal and unsafe-path rejection, duplicate-path rejection, manifest validation, staged extraction, and atomic staging-to-install directory rename.
- Implemented dependency loading in sorted order, exact version checks, dependency-cycle detection, script compilation, entry instantiation, enable/disable lifecycle hooks, and visible result reporting.
- Boot screen can generate an internal sample `.dmod`, install it, execute its entrypoint, and disable it. The controls are inside a scrollable mobile panel. This proves the package pipeline without needing a new APK for the mod itself once device-validated.
- Limitations: Android system file-picker import is not implemented yet; the current UI generates a sample archive internally. `ZIPReader.read_file()` decompresses an entire entry before GDScript can inspect its resulting size, so post-read size caps do not fully prevent a malicious ZIP decompression bomb. Do not describe this parser as hardened against hostile packages until pre-decompression size checks or a bounded native ZIP reader are added.
- M4 Android ARM64 build/export passed in M2 workflow run #46065263621 on source commit `0649b81c786945b064293adb1fef64a11aa4665e`: artifact ID `15230941586`, 29,650,499 bytes. The separate M1 workflow on later workflow-only commit `e0a1e6a` compiled both native targets successfully but its redundant `--headless --editor --import --quit` validation process aborted with exit 134 after project import/editor initialization; no GDScript or scene error was printed. The same source commit had already exported successfully in the parallel M2 run. The dedicated editor-import step was removed; Android export itself remains the authoritative project import/parse validation gate.
- **M4 status: INITIAL IMPLEMENTATION COMMITTED; ANDROID ARM64 APK EXPORT VERIFIED; physical-device execution PENDING.**
- M1 run #24 succeeded with the corrected build-only workflow; the earlier exit-134 editor-import issue did not recur after removing the standalone editor-import step.

## Current implementation matrix
| Area | Status | Evidence |
|---|---|---|
| Official Godot project and Android export | CI VERIFIED; DEVICE TEST PENDING | M1 run #5 |
| Dream Runtime C++ GDExtension | COMPILE + APK EXPORT VERIFIED; DEVICE LOAD PENDING | M2 run #12; `native/dream_runtime/` |
| External GDScript runtime loading | IMPLEMENTED; BUILD/DEVICE TEST PENDING | `mods/mod_runtime.gd`; boot-screen M3 control |
| .dmod package manager/runtime | INITIAL IMPLEMENTATION; CI APK EXPORT VERIFIED; DEVICE TEST PENDING | `mods/mod_package_manager.gd`; M4 boot-screen control |
| Stable public mod API, registries, events and hooks | NOT IMPLEMENTED | M5 |
| Colony domain foundation | INITIAL CITY PROTOTYPE; CITY-ONLY SMOKE/DEVICE REVALIDATION PENDING | colony/colony_simulation.gd; PMCS/modules/colony.md |
| City-first continuous world view (D-023/D-024) | SIDE-ON CITY VIEW (D-025) CI VERIFIED (SMOKE TESTS + APK EXPORT, run 46158593081); DEVICE TEST PENDING | rendering/world_view.gd; rendering/city/; ui/screens/game_screen.gd; tests/gameplay_smoke.gd; tests/city_view_smoke.gd |
| Building footprints and tap-to-place construction | SOURCE IMPLEMENTED; CI VERIFIED (run 46158593081); DEVICE TEST PENDING | colony/placement.gd; colony/colony_simulation.gd (`can_place`, `build_at`); tests/city_view_smoke.gd |
| Shared starting-body definition | SOURCE IMPLEMENTED; CI PENDING | world/home_world_definition.gd; consumed by renderer and rocket physics |
| Nearest additional celestial target and exploration return rewards | NOT IMPLEMENTED | No authored celestial-body catalogue or exploration service exists yet; do not invent decorative target bodies or free rewards |

## City presentation slice — 2026-11-28 (D-025)
- Replaced the curved-ground placeholder view with a side-on pixel city: sky with day/night, hills, clouds, ground strata, code-drawn buildings, walking citizens, and a rebuilt HUD (resource bar, build cards, tap-to-place, info panel, menu).
- New modules: `colony/placement.gd`, `rendering/city/` (pixel painter, building art, scenery, citizen walkers), `ui/game_theme.gd`, `ui/widgets/`.
- Fixed a GDScript parse error in `ui/screens/boot_screen.gd` (tab/space mix in `_on_close_pressed`).
- Mouse events that Android emulates from touch are now ignored by the world view to avoid double panning.
- Evidence (local, Godot 4.7.2-stable headless on Linux, not CI): `tests/gameplay_smoke.gd` passes; `tests/city_view_smoke.gd` passes 49 checks, including placement overlap rules, tap-to-build through the real main scene, citizen day/night behavior and draw passes. `tests/native_extension_smoke.gd` was not meaningful locally because the native library is only built in CI.
- CI evidence: M1 run 46158593081 (commit 61d7b897c1d4b11c0e2e421592ef6bf16554d727) succeeded, including both smoke tests, native library build and Android debug APK export. Artifact `dream-engine-playable-slice-61d7b897c1d4b11c0e2e421592ef6bf16554d727-android-arm64`, ID 15269078077, 29,765,167 bytes, expires 2026-12-28. Physical-device launch of this APK is still unconfirmed.
- Screenshots were rendered with Godot on a software OpenGL driver in a virtual display. This is NOT a phone: performance, touch feel and notch/safe-area behavior are unverified.
- Not done: demolition, construction time, a tutorial, real art, sound, and any space content.

## Latest CI failure — 2026-11-28
- M1 run 46139676246 on source commit d1b710ac67edb9df6102167ca533dd190e425786 failed before native compilation/APK export.
- Godot 4.7.2 reported GDScript parse/type-inference errors in rendering/world_view.gd at lines 203 (new_distance) and 360 (window_center). The smoke script then could not load its dependent world-view script and timed out; no APK artifact was uploaded.
- M2 run 46139676241 on the same source commit completed successfully. This confirms the native-extension workflow only; it does not produce the M1 APK.

## Next milestones after D-026 reset
1. Recreate a minimal official, unmodified Godot 4.7.x project and reproducible Android ARM64 build workflow from PMCS; verify the exact toolchain before claiming a build.
2. Rebuild the original city presentation and its independent contextual UI under D-025/D-027. Do not add playable space controls during D-024.
3. Implement city feature vertical slices in the dependency order in PMCS/CITY_PHASE.md, with focused tests and PMCS updates after each slice.
4. Pass the City Completion Gate with robust save/migration, performance, CI, and user-confirmed physical-device validation.
5. Only after user acceptance of the city phase, implement playable space systems and activate D-023 camera scale reveal and D-027 UI handoff.
6. Reassess retained historic M2/M3/M4 notes only when rebuilding makes them relevant; prior device checks are not current-tree evidence.

## Main-only development policy
The user requires all future implementation, fixes, documentation, tests, and workflow changes to be committed directly to `main`; no feature branches or routine PRs. PR #1 was the one-time M2 transition exception and is now merged. Never bypass protections. Continue with small, focused commits and inspect latest `main` before each change.

## Historical/design authority
Earlier source branches were intentionally emptied on 2026-11-27. Historical C++/Lua experiments, packers, and previous engine code are not current implementation and must not be restored without reviewing exact commits, licenses, dependencies, and tests. Accepted decisions D-001 through D-023 and detailed game requirements remain in PMCS. These are design contracts, not claims that gameplay systems already exist.


## D-023 presentation correction — 2026-11-28
- User rejected the first planet-first circular view. It must not be treated as the approved main game presentation.
- Accepted direction: one persistent world session and one continuous city-first camera. Opening view is close to the city; the full planet stays hidden until the actual rocket-launch capability unlock, which triggers a smooth camera reveal to the home planet and the nearest real catalogue target.
- This is not a request for a monolithic script. Internal module ownership remains as D-022.
- Current colony/production/rocket domain smoke test remains valid evidence for those domain rules only. It does not validate the rejected screen or the new camera progression.


## D-023 implementation notes — source status pending CI, 2026-11-28
- `app/main.tscn` still instantiates one `GameScreen`. Its `WorldView` is a full-screen presentation control; UI panels and M1–M4 diagnostics are overlays in the same scene.
- `rendering/world_view.gd` starts on the city's local radial surface. The full planet is hidden at start; building the launch pad sets the prototype's real rocket-capability flag and starts the camera reveal. Planet overview zoom is scaled to fit the viewport, rather than clipping the globe.
- During rocket ascent/orbit/return, the view follows the same rocket position. A user camera gesture cancels automatic following; landing recentres the view on the same city. A City button provides manual recentering.
- `world/home_world_definition.gd` is the single source for the prototype's normalized home-world radius and gravitational parameter; the values are simulation units, not real-world measurements. Rendering and rocket physics consume this definition instead of duplicating constants.
- The current world data contains only the starting body definition. There is no additional authored planet/Moon/asteroid catalogue or exploration/reward service yet. The camera therefore reveals the home planet only. The next local-system target must come from real catalogue data; no decorative planet or unearned resource reward is to be fabricated.
- All visuals in this source slice are code-drawn primitive placeholders; no large texture/image assets are introduced. User art remains capped at 32×32 px per image file.


## D-024 city-only alignment — source patch pending CI
- The playable city screen no longer exposes the launch pad, rocket construction, launch, or return controls. Space/vehicle source is retained but dormant.
- Colony build definitions are limited to city buildings (habitat, solar, farm, mine); fuel and rocket capability are removed from the active colony simulation.
- The city camera remains locked to its close local view; no gameplay action in the city screen triggers the D-023 planet reveal during this phase.
- The M1 smoke test is focused on city-only start, housing, staffing, construction, production, no active launchpad, city camera lock, and colony snapshot restoration.
- Fixed the two confirmed GDScript type-inference errors in rendering/world_view.gd by explicitly typing new_distance as float and window_center as Vector2.
- Save schema 2 now stores colony state only; schema 1 saves remain readable while legacy dormant rocket payload is ignored.
- This change does not implement the full City Completion Gate. Citizen needs/routines, services, advanced buildings, logistics, research, policies/events, mayor, underground construction, analytics, tutorial, and robust saves remain future city-phase work.


## City phase C2 — citizen profiles and essential needs (source commit pending CI)
- Added a dedicated `CitizenModel` domain helper under `colony/citizens/citizen_model.gd`; balance values live in `colony/data/citizen_balance.json`.
- Citizens now have persistent age, home, job/workplace, skill levels, work history, trait list, food/water/rest/housing/social/recreation/safety needs, health, happiness, status, and activity fields.
- Happiness is computed from weighted citizen needs and health, with an inspectable factor/contribution breakdown. The weights and daily need rates are data-driven JSON, not renderer/UI assumptions.
- Added a water pump as a staffed, power-limited producer and a water stock/consumption path. Food/water shortages now reduce individual satisfaction; prolonged critical shortages damage health.
- Added citizen home allocation across habitat capacity, job-to-building links, small skill progress per worked day, and schema-1 citizen normalization.
- Colony snapshot schema is now 2. Schema-1 colony snapshots remain migratable; old launch-pad entities and fuel are discarded, and a starter water reserve is created when missing.
- City smoke coverage now includes citizens, essential needs, water production/shortages, skills/workplace links, happiness breakdown, citizen inspection, snapshot restore, legacy migration, and city camera lock.
- This remains an early city slice. Social/recreation services, complete routines/movement, medical/sanitation/education/safety buildings, population growth, advanced production/logistics, research, policies/events, mayor, underground construction, and complete city UX remain incomplete.

- Static scope audit after the C2 source commit identified repeated local names in the second home-allocation loop; the names were made unique before accepting the city build. CI validation remains pending.

- The first C2 smoke run passed all citizen/needs/migration assertions, then failed only during cleanup because the test called `free()` on a `RefCounted` citizen model. RefCounted lifetime is automatic; the explicit free call was removed. Corrected CI is pending.


## Reference audit and contextual UI
- The detailed The Final Earth 2 system audit is in PMCS/REFERENCE_AUDIT_THE_FINAL_EARTH_2.md. It distinguishes official developer/store/update evidence from lower-confidence community wiki material and design deductions.
- D-027 is accepted: city-specific UI hides automatically when the future persistent world enters a real playable space context. Space UI is deferred until after the City Completion Gate; no space controls are to be shown during the city phase.


## Initial city-phase source rebuild — 2026-11-28 (CURRENT CHECKPOINT; CI PENDING)

D-026 reset was followed by the first source reconstruction commit. This checkpoint supersedes the earlier statement that the current tree contains PMCS only; that statement describes the reset commit before this rebuild.

### Current source layout created
- Official Godot project foundation: `project.godot`, `app/main.tscn`, Android ARM64 export preset, Android workflow. Godot itself remains unmodified; no custom C++ extension is required for this slice.
- Radial body geometry: `world/home_world_definition.gd`; radius 50,000 simulation units, 12-unit local arc tiles and 0.00024 rad/tile. Rendering, placement and geometry tests consume this shared definition.
- City presentation: `rendering/world_view.gd` and `ui/screens/game_screen.gd`; side-on city, day/night sky, distant hills, local ground strata, primitive buildings and residents, touch pan/pinch/tap selection, construction preview, original HUD, inspectors, category filtering and contextual panels.
- D-027 boundary: explicit `CITY_LOCAL` and future `SPACE_CONTEXT` presentation states. Only the city context is activated by gameplay; there are no playable space controls or space simulation in this rebuild.
- Colony domain: data-driven JSON definitions for resources, buildings, recipes and research; citizen model; placement; district/routing; workforce; services; resource ledger; production; research; population; governance; analytics; tutorial; and one colony simulation composition service.
- Persistence/platform: versioned colony snapshot and JSON save envelope with SHA-256 integrity check, backup, load and automatic save; Android lifecycle pause/resume integration.
- Mod extension seam: data registration for mod-provided building/resource/technology definitions. This is not yet a complete .dmod lifecycle/API integration.
- Tests: city integration smoke tests and presentation-context smoke test.
- CI: official Godot 4.7.2-stable download/checksum, Android export templates, smoke tests and Android ARM64 APK export.

### What this checkpoint does NOT prove
- No Godot executable was available in the authoring environment. No local Godot parse, headless run, APK build, Actions result, artifact or physical-device behavior is claimed here.
- The initial rebuild is a broad playable foundation, not City Completion Gate completion. Underground excavation/topology, robust route capacity and time-based cargo, advanced service consumption, hazards, complete migration/lifecycle, broad scenario content, mayor decision autonomy, accessibility/reduced motion, analytics depth, performance profiling and mod API lifecycle remain incomplete.
- CI must parse and execute the project before any source feature is marked verified. The user's Android device test remains a separate required gate.

### First verification sequence
1. Inspect the first `android-city.yml` workflow run. Fix parse/test/build errors on `main` in small commits.
2. Only after both city and presentation smoke tests pass and Android ARM64 export succeeds, provide the APK artifact.
3. User validates installation, city visibility, touch/pinch, safe areas, pause/resume, autosave/load and sustained performance on device.
4. Continue implementing remaining City Completion Gate items; do not activate any space gameplay until explicit acceptance of city completion.



## First Actions run after initial rebuild — 2026-11-28

- Workflow run **46187100594** failed during GitHub Actions job setup, before checkout, Godot download, project parsing, tests or APK export.
- Exact cause in the runner log: GitHub could not resolve the pinned `actions/setup-java` commit `b6effb05e454b25005698d916619bdc6ffcbf961`.
- Replaced the invalid reference with the immutable v4 commit `cf277c60eb25467037889841efdb72551f06f6c3`, resolved from the official `actions/setup-java` repository tag.
- No game-code test has run yet. The next workflow run remains the first actual Godot validation.


## Test-harness determinism adjustment — 2026-11-28

- The first corrected workflow run `46187150057` reached the Godot smoke-test step but remained there without completing the step. The runner had passed toolchain checks; no Godot test result or APK result is available yet.
- Removed unnecessary `await process_frame` waits from the two standalone `SceneTree` test harnesses and run the test bodies synchronously from `_initialize`. Domain nodes call `_ready` synchronously when added to the tree, so these checks do not require a separate frame wait.
- Reduced per-test watchdogs to 90 seconds and 60 seconds respectively so a stalled test fails with a bounded, diagnosable result rather than occupying the job for several minutes.


## Godot 4.7.2 parse findings — 2026-11-28

- Workflow run `46187150057` reached the first headless project test and successfully installed/verified the official Godot 4.7.2 editor, Android SDK and export templates.
- The city script did not parse because Godot 4.7 treats Variant-based `:=` inference as an error. Explicit result types were added for district IDs, ledger deposits, research/governance results, production/service/population dictionaries and booleans.
- `route_system.gd` also inferred the queued BFS node ID from `Array.pop_front()` as Variant; it is now explicitly typed as String.
- No city smoke test or presentation smoke test passed on that run; Android APK export was skipped. The new commit is another parse-fix attempt and must be validated by the next Actions run.


## Geometry assertion correction — 2026-11-28

- Static review found the smoke test placed the 4-tile sawmill at -17.5 tiles next to a 4-tile research institute centred at -13 tiles; their footprints overlap by 0.5 tiles.
- Moved the test sawmill centre to -18 tiles. Its footprint now clears the research building by 1 tile, remains within the route system's 1.05-tile connection threshold, and still exercises a connected industrial extension.
- This is a test-fixture correction, not a change to game placement rules. CI validation remains pending.


## Follow-up Godot 4.7.2 parse pass — 2026-11-28

- CI run `46187554282` reached the city smoke script and found further Variant inference warnings in `service_system.gd` (food/water withdrawals) and `production_system.gd` (stock query, input withdrawal, output deposit).
- Added explicit `float` declarations for these ledger boundary results. The preceding colony simulation and route graph type-inference errors were corrected in commit `9960cad`.
- The many later test assertion errors in run `46187554282` were cascades from these failed dependent scripts and an unconstructed production service, not independent evidence that the housing/path/research rules all failed.
- CI run `46187633225` also used the source before this follow-up and before the sawmill test geometry correction. The next run from the latest main commit is the relevant validation.


## SceneTree test lifecycle correction — 2026-11-28

- CI run `46187684018` parsed the gameplay scripts without GDScript errors but the city smoke assertions failed because the test constructed a Node and called its APIs before the first SceneTree frame, so the node's `_ready()` had not loaded the JSON catalogs or created the starting colony.
- Restored deferred test startup and explicit frame waits before testing newly added nodes. The presentation smoke test also now waits for `WorldView._ready()` and one draw frame before asserting the UI/context lifecycle.
- This replaces the earlier over-aggressive synchronous-harness adjustment. Watchdog durations remain bounded.
- The previous CI assertion failures were lifecycle-order artifacts; the feature rules remain unverified until the new run passes.


## District attachment uses building footprints — 2026-11-28

- Static/runtime review found `district_at` compared a proposed building's centre point to existing district footprints. This differed from placement/access validation, which compares full footprints.
- A wide building could validly touch a connected district but be assigned no district because its centre lay farther than the link-gap threshold. The empty ID then prevented withdrawals, creating free construction and breaking later systems.
- `district_at(angle, buildings, width_tiles)` now computes the gap between the candidate footprint and each existing building footprint. Construction passes the actual definition width.
- Added temporary research-state printouts to the smoke test so the next CI run shows lab staff, district, stock, and summary state if that chain still fails. Remove these diagnostics after the research slice is stable.


## Research production timing fixture — 2026-11-28

- CI run `46187944573` confirmed the simulation and lab staff assignment work: the research institute was operational, held three workers and was connected to district-1.
- The lab takes four in-game days to construct. The test originally advanced only five days, leaving only two productive days and approximately 4.1 knowledge, below the eight-knowledge research cost.
- The smoke test now advances eight days before checking the knowledge stock and starting research. This preserves construction-time gameplay rather than weakening the cost or making the lab instant.
- Temporary research diagnostics have been removed from the test fixture.


## WorldView parser diagnostic isolation — 2026-11-28

- City gate smoke test passed 35/35 assertions on run `46188023974`.
- Presentation smoke then failed at the static preload of `rendering/world_view.gd`; the log only showed the generic "Could not preload resource script" diagnostic.
- Presentation test now uses a dynamic `load()` before instantiation so Godot's resource loader can emit the underlying script parse detail. This is diagnostic plumbing; it does not change rendering or gameplay.
- Android export remains blocked until this presentation test passes.


## Presentation test script reference correction — 2026-11-28

- Dynamic loading was introduced to expose the underlying WorldView parser error. The test still contained two stale references to the removed preload constant `WorldView`; these are now read from the dynamically loaded `view_script` resource.
- The next run will distinguish an actual WorldView parser failure from a test-script reference error.


## Presentation context test IDs — 2026-11-28

- The previous diagnostic run correctly exposed two remaining references to the deleted `WorldView` preload symbol. The test now compares against the explicit stable context IDs (`0 = CITY_LOCAL`, `1 = SPACE_CONTEXT`) so it can instantiate a dynamically loaded script without referring to a preload constant.
- The next run will provide the actual dynamic-load parser diagnostic if WorldView itself still has an issue.


## WorldView duplicate helper fix — 2026-11-28

- CI run `46188238658` passed the 35-assertion city domain test.
- Dynamic loading exposed the actual presentation parser error: `rendering/world_view.gd` declared `_citizen_world_x` twice. Removed the duplicate trailing definition; the earlier helper remains the single implementation used by hit-testing and citizen drawing.
- Presentation smoke now checks `Script.can_instantiate()` before calling `new()`, so a future parser failure exits with a clear test result rather than cascading into a non-existent `new()` call.
- The next workflow run is the first one expected to validate both the city domain and WorldView parser/interaction path; Android export remains pending.


## Current post-reset implementation status — updated 2026-11-28

### Initial city foundation — CI VERIFIED
- Source checkpoint: `7b71e35557b0fb329f91d8bf1ae6d3ea9d4173b1`.
- GitHub Actions run **46188415591**: https://github.com/DreamingbullyYT/my-engine-/actions/runs/46188415591 — SUCCESS.
- Official Godot 4.7.2-stable; Android ARM64 export.
- `tests/city_gate_smoke.gd`: 35 assertions passed.
- `tests/presentation_smoke.gd`: 6 assertions passed, including explicit CITY_LOCAL ↔ reserved SPACE_CONTEXT changes.
- APK: 28,369,448 bytes, package `com.dreamingbully.dreamengine`, version 0.2.0. Artifact ID `15280416880`.
- This verifies the initial source baseline only. It is not the full city feature set and does not complete the City Completion Gate.

### Finite surface deposits — CI VERIFIED
- Source implementation commit: `165fa72dd0281f30862ba6dca57926ffd8de2b05`; CI type correction: `03dc296ab660407923aeb8a4e3eb7433aae0fe5c`.
- GitHub Actions run **46189214609**: https://github.com/DreamingbullyYT/my-engine-/actions/runs/46189214609 — SUCCESS.
- `tests/city_gate_smoke.gd`: 46 assertions passed; `tests/presentation_smoke.gd`: 6 assertions passed.
- Android ARM64 APK export passed; APK size **28,377,817 bytes**. Artifact ID `15281176747`, archive size 28,152,636 bytes.
- Mining owns deterministic, finite timber/stone/ore deposits keyed by radial surface sector. Extraction is constrained by actual local quantities; storage overflow returns un-stored output to the source deposit.
- Save schema 4 stores discovered sector quantities. Schemas 1–3 migrate using the saved world seed.
- This is surface extraction only; prospecting overlays, depletion ecology and production balancing remain incomplete.

### Underground terrain — source implementation assembled; CI PENDING
- The current source change adds `terrain/underground_grid.gd` and `terrain/data/terrain_config.json`. It reuses the same home-world radius and radial surface sector model.
- A completed `access_shaft` building creates an entrance bound to its stable building ID and sector. Construction-in-progress shafts do not open the underground.
- Cells use integer `(sector, depth)` identities. New excavation is accepted only from a live access shaft or a cell reachable through an already excavated neighbour. The UI shows the valid frontier rather than allowing disconnected tunnel creation.
- Excavated cells persist even if their surface shaft is demolished. Removing the shaft closes that access point; future digging stops until a shaft reconnects to the network.
- Underground deposits are finite and deterministic from world seed, sector, depth and resource channel. The current slice exposes inspection and extraction at the domain boundary; it does not yet convert cell deposits into colony stock through a staffed underground mine/logistics facility.
- Excavation is deliberately uniform and simple: there are no cave-ins, support beams or collapse mechanics. The configured depth bound is a safety/configuration limit, not a twelve-layer gameplay cap.
- Colony save schema 5 includes underground topology and terrain configuration. Schemas 1–4 migrate with their saved world seed and reconstruct entrances from completed access-shaft buildings, without inventing historical tunnel cells.
- City UI lists connected shafts/cells/frontier. WorldView draws an underground read-model in the same scene; it is presentation-only.
- Next CI run must verify GDScript parsing, underground connectivity, deposit depletion, schema roundtrip/legacy migration, presentation and Android ARM64 export before this slice is marked verified.

### Still incomplete — City Completion Gate remains OPEN
- Full transport capacity, travel time, cargo/route simulation and non-teleporting logistics beyond the current district abstraction.
- Complete services with real medical/sanitation inputs, hazards and service queues.
- Demographic lifecycle, sustainable immigration/birth/aging/illness/death and richer citizen routines/pathfinding.
- Deeper building roster/upgrades/modifiers, scenarios, events/factions, mayor autonomy and long-term progression.
- Surface expansion and underground facilities/services/industry; underground mining is not yet a staffed production chain.
- Tutorial integration, complete analytics/bottleneck reports, accessibility/reduced motion/safe-area handling, localization coverage, robust interrupted-save recovery, profiling and measured Android budgets.
- Complete .dmod lifecycle/API integration and mod compatibility tests.
- User-confirmed Android device validation is still required. CI success is not phone validation.
- Playable space remains deliberately absent until the user accepts the complete City Completion Gate under D-024. The reserved UI handoff and persistent-world seam remain in place under D-023/D-027.


## Underground shaft demolition CI regression — 2026-11-28

- Actions run 46190745062 on source commit e8ddb81e976366eb2e1b1477343278634af2392a failed 3 of 68 city assertions.
- All failures followed the shaft-demolition assertion: demolition returned false, entrance remained, and the next-excavation test then correctly remained possible. Other underground topology, connectivity and save tests had no failures.
- Initial code review shows demolition intentionally refuses to destroy a building if its local inventory cannot be transferred into remaining district capacity. The shaft may have accumulated production stock because the current storage ledger allows output in any building's local inventory after dedicated warehouses fill.
- Added a test diagnostic showing the shaft's report (including local inventory), demolition result and reason. Next run will identify whether the failure is the expected capacity guard or another condition; do not weaken the no-resource-loss rule.


## Inventory eligibility and shaft-demolition correction — 2026-11-28

- Actions run 46191127207 confirmed the three underground-shaft demolition assertions failed because the access shaft had accumulated unrelated district inventory: 2.178 energy, 12.763 timber and 20.059 water.
- The underlying issue was in \`ResourceLedger.deposit\`: after warehouses filled, it stored general resources inside any building with nominal capacity, even infrastructure/path/housing structures. Demolition correctly refused to destroy that inventory when district storage could not accept it.
- Added an explicit \`accepts_inventory\` flag to building definitions. Only buildings designed to hold production inputs/outputs or dedicated storage accept deposits. The ledger continues to withdraw legacy local inventories during migration, so old saves do not lose their stock.
- Restore derives this flag from the current building definition for older snapshots. Access shafts and paths no longer become accidental warehouses; real production buildings and warehouses remain valid inventory holders.
- Removed the temporary shaft diagnostic and added a regression assertion that non-storage infrastructure remains inventory-empty, then verifies completed-shaft demolition closes that entrance while retaining underground cells.
- This is a storage-routing correction, not a bypass of the inventory-preservation guard. CI validation pending.


## WorldView headless presentation correction — 2026-11-28

- Underground CI run \`46191267319\` passed the 69-assertion city domain suite, including storage-preserving shaft demolition.
- Presentation failed because dynamic untyped Array arguments were directly assigned into typed WorldView arrays. The read-model copy now clears and appends validated Dictionary entries for buildings/citizens, matching the underground-cell copy contract.
- The smoke test now sets the Control size before entering the SceneTree, avoiding an initial zero-size draw. WorldView also guards \`_draw()\` against a zero-sized viewport to prevent invalid degenerate polygons during startup/layout transitions.
- No Android APK export occurred on the failed run. The next Actions run validates these presentation-only fixes.


## Presentation, mobile UI and stacking checkpoint — 2026-11-29 (CI VERIFIED; NOT PHONE VALIDATED)

- D-028 accepted: tile-grid buildings with square hit boxes and square block textures, and stacking on flat roofs.
- Camera now pivots around the world core (`world_view.gd`); the horizon stays level wherever the player pans. Ground is concentric strata about the core; it is intentionally smooth (the block-overlay ground was rejected by the user and removed).
- New presentation modules: `rendering/city/pixel_painter.gd`, `building_art.gd` (23 code-drawn building types on exact tile heights with a faint 12×12 tile grid), `city_scenery.gd` (sky, sun/moon, hills, clouds, strata), `citizen_walkers.gd` (reads citizen `activity`/`activity_target_id` when the colony publishes them, otherwise a day/night fallback; presentation only).
- Mobile UI rebuilt: top status bar, bottom build-card bar with live art, placement flow (card → ghost → tap to move/stack → Build here), side panel, menu sheet, 56 px minimum touch targets, safe-area insets, UI scale, reduced motion, perf overlay. Settings persist in `user://settings.cfg`.
- Colony: `colony/placement.gd` gained the 2D rectangle/stacking API; `ColonySimulation.can_place_at/build_at/relocate_building` take an elevation; demolish/cancel/relocate refuse when other buildings rest on top; save schema 6.
- Tests run locally with Godot 4.7.2 headless: `city_gate_smoke` (69), `presentation_smoke` (7), `stacking_smoke` (57), `city_view_smoke` (16). All four are in `android-city.yml`. Actions run 46264880594 on commit b37ccf503096c734b2dc1a989d0b4dca06d15606 passed all four (69 / 7 / 57 / 16 assertions) and exported the Android ARM64 debug APK (artifact `dream-engine-city-b37ccf503096c734b2dc1a989d0b4dca06d15606-android-arm64`, id 15311642089, 28,264,775 bytes, expires 2026-12-29). The APK has not been installed or run on a phone by anyone. Screenshots were taken under xvfb/llvmpipe, not on a phone.
- Not done and still open for the City Completion Gate: logistics with capacity and transport time, underground buildings and services, simulation-side complete citizen routines, economic progression and scenarios, optimization/measurement, and physical-phone validation. The city is NOT complete; space stays postponed (D-024).


## Uniform 4×4 building blocks — 2026-11-29 (CI VERIFIED; NOT PHONE VALIDATED)

- Every catalogue building is now 4×4 tiles with a flat roof (D-028 update); all are stackable except park and access shaft. `building_art.gd` was rewritten as one consistent cutaway-block grammar (cobble base, material walls, flat roof trim, per-type scene).
- The starting colony is five contiguous blocks (tiles -8…8). `city_gate_smoke` positions were moved to fit the 4-wide blocks; `stacking_smoke` and `city_view_smoke` were updated. Local: 69 / 7 / 59 / 16 assertions pass. Actions run 46298996693 on commit 15d6281d05e5e4c2d4cb7e7d24d0c1c162985b10 succeeded (tests + Android ARM64 debug APK export; artifact `dream-engine-city-15d6281d05e5e4c2d4cb7e7d24d0c1c162985b10-android-arm64`, id 15325415850, 28,266,940 bytes, expires 2026-12-29). Not installed or run on a phone.


## Routines and logistics slice — 2026-11-30 (CI VERIFIED; NOT PHONE VALIDATED)

- `colony/routine_system.gd`: sim-side citizen routines (activity + target building per day phase), published through `ColonySimulation.refresh_routines()` / `routines_updated`; the Residents tab shows what everyone is doing. Test: `tests/routine_smoke.gd` (14).
- `colony/logistics_system.gd` + `colony/data/logistics.json`: outboxes, daily haul capacity, whole-day transport time, path speed bonus, scarce-first dispatch, conservation, save schema 7. Reports tab shows haul capacity, speed, goods waiting and in transit. Test: `tests/logistics_smoke.gd` (28).
- Local totals: 69 / 7 / 59 / 16 / 14 / 28 assertions pass. Actions run 46352220885 on commit 1ba7bd9901412ce98bd51380db9748b920504399 succeeded: the log shows CITY_GATE 69, PRESENTATION 7, STACKING 59, CITY_VIEW 16, ROUTINE 14, LOGISTICS 28, then the APK export (artifact `dream-engine-city-1ba7bd9901412ce98bd51380db9748b920504399-android-arm64`, id 15346482636, 28,299,545 bytes, expires 2026-12-30). Not installed or run on a phone. See D-029 for the remaining logistics gap (consumer-side transport).


## Progression, events and underground facilities — 2026-11-30 (CI VERIFIED; NOT PHONE VALIDATED)

- D-030. `colony/progression_system.gd` + `colony/data/progression.json`: four eras (Landing Camp → Settlement → Town → City) each with population, building and happiness requirements and a one-time reward; ten data-driven goals (building counts, population, stock, lifetime production, stacking, techs, excavated cells, happiness); three scenarios (Peaceful Settlement, Hard Frontier with a day-60 deadline, Boom Town with a day-80 deadline) that scale the starting supplies and the event rate and end as active / won / lost (play continues after either result).
- `colony/event_system.gd` + `colony/data/events.json`: deterministic daily event roll from world seed + day (solar storm, drought, bumper harvest, fire, meteor shower, trader visit, street festival). Lasting events change real production through `output_modifiers`; fire is stopped by a staffed fire station within 20 tiles, meteors/fires are softened by underground shelters; the trader buys surplus at listed prices and is limited by the room left in the credit vault (nothing is lost; see D-033).
- New buildings (original art, original names): Wind Turbine (tech Renewable Engineering, energy 14/day) and Fire Station (tech Emergency Services, 2 workers). Both are 4×4 stackable blocks.
- `colony/data/underground_facilities.json`: Storm Shelter (−30% event damage each, capped at −60%), Cold Vault (+60 storage on the main warehouse), Geothermal Tap (+12 energy/day, depth ≥ 3). Built in excavated cells, paid from the district, one per cell, removal returns 35%. Icons are drawn inside the cells.
- UI: new Goals tab (era, next-era requirements, scenario status and deadline, goals with progress and reward, active events and recent log), facility controls in the Underground tab, and a two-step New game scenario picker in Settings. A UI bug was found and fixed while testing it: tab rebuilds freed the button that was still emitting `pressed`, leaving it in the list.
- Save: still schema 7. Optional sections `progression`, `events`, `underground_facilities`; older saves load, count what they already achieved without paying rewards again, and start with no events/facilities; a facility in an unexcavated cell, two in one cell, or one above its minimum depth is refused.
- Tests (local, Godot 4.7.2 headless): `progression_smoke` (40), `events_smoke` (153), `underground_facilities_smoke` (36), `goals_ui_smoke` (20); the existing six still pass (69 / 7 / 61 / 16 / 14 / 28). All four new tests are in `android-city.yml`. Actions run 46394345485 on commit 7a699a2953d8cf34db4098e1464e4a2d6bf0bd4f succeeded: the log shows CITY_GATE 69, PRESENTATION 7, STACKING 61, CITY_VIEW 16, ROUTINE 14, LOGISTICS 28, PROGRESSION 40, EVENTS 153, UNDERGROUND_FACILITIES 36, GOALS_UI 20, then the APK export (artifact `dream-engine-city-7a699a2953d8cf34db4098e1464e4a2d6bf0bd4f-android-arm64`, id 15364438251, 28,349,331 bytes, expires 2026-12-30). Not installed or run on a phone.
- Known limits: goal and era rewards are paid into storage and are partly lost if every building in the district is full; salvage from removed facilities is lost the same way; consumer-side transport is still missing; economic balance of costs, rewards, event frequency and scenario goals is untuned and has had no playtest; no performance measurement was done on a phone.
- City Completion Gate stays OPEN. Still open: consumer-side logistics, balance/playtest, optimization and measurement, and physical-phone validation. Space stays postponed (D-024).


## Daily budget and phone-reported bug fixes — 2026-11-30 (CI VERIFIED; PHONE FIX NOT YET CONFIRMED)

- Phone report (user, 2026-11-30): pressing "Assign a job" crashed the game, and the build bar could not be swiped. Both reproduced headless and fixed:
  - Crash: the job drop-down opened a popup window that took focus from the game; the app lifecycle paused the colony, the pause refreshed the UI and deleted the drop-down while its popup was still opening (segfault, signal 11, reproduced in Godot 4.7.2 headless). The drop-down is replaced by a plain button list (`workplace n/slots`), so no popup windows remain in the game UI.
  - Swipe: a new `ui/widgets/swipe_scroll.gd` follows a finger or mouse drag even when it starts on a card or button (buttons use MOUSE_FILTER_PASS), and a swipe no longer counts as a tap on the card/button it ends on. The build bar keeps its scroll position when cards are rebuilt (it used to snap back to the start on every refresh).
  - Evidence is synthetic touch events in headless Godot (`touch_ui_smoke`, 19 assertions). Headless Godot reports no touchscreen, so this proves our own swipe code, not the phone's native touch stack; the fix still needs the user to confirm on the phone.
- D-031 budget: `colony/budget_system.gd` + `colony/data/budget.json`. Healthy employed residents pay tax per day by tax level (Low 0.45 / Normal 0.9 / High 1.6 credits, with happiness +0.03 / 0 / −0.06); finished working buildings cost upkeep by category (housing 0.2, paths 0.08, services/research/governance 0.6, other 0.3); unpaid upkeep wears buildings out faster (+0.02 condition per day at most) and raises a warning. The Policies tab sets the tax level; the Reports tab shows income, upkeep and net. Taxes that do not fit into full storage are lost and the player is warned. Save: optional `budget` section in schema 7 (old saves start at Normal taxes).
- Tests (local): `budget_smoke` (29), `touch_ui_smoke` (19), `goals_ui_smoke` (24); the other nine still pass. Both new tests are in `android-city.yml`. Actions run 46500863753 on commit 541781c3209fc8711917023a272f9998869f7b47 succeeded: the log shows CITY_GATE 69, PRESENTATION 7, STACKING 61, CITY_VIEW 16, ROUTINE 14, LOGISTICS 28, PROGRESSION 40, EVENTS 153, UNDERGROUND_FACILITIES 36, GOALS_UI 24, BUDGET 29, TOUCH_UI 19, then the APK export (artifact `dream-engine-city-541781c3209fc8711917023a272f9998869f7b47-android-arm64`, id 15419955457, 28,372,054 bytes, expires 2026-12-30). Not yet installed on a phone by the user; the crash and swipe fixes await the user's confirmation.
- Found while measuring a 60-day run with no player action (storage part fixed on 2026-12-02, see D-033): the starting warehouse is almost full (648 of 650 units), so surplus energy fills all storage, producers become blocked and happiness falls from 0.65 to 0.23. Needs balance work (storage sizing, curtailment of surplus) — this is a real economic-balance gap for the gate.
- City Completion Gate stays OPEN; space stays postponed (D-024).



## Sci-fi services: shields, observatory, teleporter, shuttle bay — 2026-12-01 (CI VERIFIED; NOT TRIED ON A PHONE)

- Request (user, 2026-11-30): add teleporters, observatories (maybe spotting enemies later — "leave the gate"), shuttles and city-wide shields, because a new planet may have no breathable air. The user also said they dislike the underground digging system (buggy and complicated) and plan to try fixing it with another assistant; nothing in the underground code was touched.
- D-032. Four new 4×4 stackable buildings with original names and pixel art (checked on screenshots, powered and unpowered): Shield Generator (energy 8/day, radius 24 tiles, −80% meteor damage, no staff), Observatory (2 staff, 4-day event forecast, −40% meteor damage by early warning, detection range 60 tiles, small knowledge output), Teleporter Pad (energy 6/day, radius 10, same-day freight between two powered pads), Shuttle Bay (2 staff, energy 4/day, +90 haul capacity and +50% speed, at most 2 count). Four new technologies: Field Projection, Sky Survey, Shuttle Craft, Matter Relay (needs the first and third). New "Defense" build category; budget upkeep 0.6 for it.
- Shared power rule in `colony_simulation.gd` (`_run_power_day`, before production): a building with `energy_upkeep` draws its whole upkeep from its district or goes offline (warning, "No power" status, unpowered art). `powered` is saved in the building; schema stays 7.
- Atmosphere: scenarios carry `atmosphere` (`breathable` default, `thin` ×0.5, `none` ×1.0). Residents whose home is outside every powered dome lose 0.12 happiness and 0.015 health per day × exposure and are listed in a warning. New scenario "Airless Frontier" (no atmosphere, starts with one working shield, goal 24 residents at 55% happiness by day 70). A 60-day unattended run in both scenarios gives identical happiness (0.61 → 0.23), i.e. the working shield fully protects residents.
- Observatory forecast reuses the deterministic event roll, so it is exact: the test checks that tomorrow's forecast event is the one that happens. `get_detection_coverage()` / `get_detected_threats()` are the hook for later enemies; the threat list is empty because no enemies exist.
- Logistics: `service_active()`, shuttle capacity/speed bonus, teleporter pads (`teleporter_pads`, `is_teleported`), `teleported` in the daily report (shown in Reports).
- UI: Goals tab shows atmosphere (exposed residents, active shields) and the event forecast (or how to get one); building inspector shows power use/state, shield and teleport radius, forecast days and haul bonus; four new goals (sky watch, dome up, shuttle service, linked city). Shield domes are drawn over the city as a translucent arc.
- Tests (local, Godot 4.7.2 headless): new `scifi_smoke` (80 assertions); `goals_ui_smoke` 31; `stacking_smoke` 65 (it now covers the four new types); the other ten unchanged (69 / 7 / 16 / 14 / 28 / 40 / 153 / 36 / 29 / 19). `scifi_smoke` is in `android-city.yml`. Actions run 46716703354 on commit b7edcff7b00368525f2d8f8f45bea34939608153 succeeded: the log shows CITY_GATE 69, PRESENTATION 7, STACKING 65, CITY_VIEW 16, ROUTINE 14, LOGISTICS 28, PROGRESSION 40, EVENTS 153, UNDERGROUND_FACILITIES 36, GOALS_UI 31, BUDGET 29, TOUCH_UI 19, SCIFI 80, then the APK export (artifact `dream-engine-city-b7edcff7b00368525f2d8f8f45bea34939608153-android-arm64`, id 15525925504, 28,396,796 bytes, expires 2026-12-31). Not yet installed on a phone by the user.
- Known limits: costs, upkeep, radii and exposure penalties are untuned and unplayed; shields do not stop fires; teleporters move goods only, not citizens; shuttles are surface freight (orbital flight stays postponed, D-024); no phone validation. The storage problem noted here is fixed in the next section (D-033); the unattended happiness fall to 0.23 is the missing clinic and services (all residents turn sick), by design.
- City Completion Gate stays OPEN; space stays postponed (D-024).

## Network resources and the idle-city balance fix — 2026-12-02 (CI VERIFIED; NOT TRIED ON A PHONE)

- Request (user, 2026-12-01): "Repară" the unattended-city collapse, then say whether the project is ready for space.
- Measured before the fix (60 idle days, seed 40721, events off): the warehouse was full by day 3, food production fell to 0 from about day 10, food ended at 48.
- Cause: `ResourceLedger.deposit` counted every inventory value (credits, energy, knowledge included) against `storage_capacity`, so network resources crowded out crates and blocked producers and taxes.
- D-033. `resources.json` gives credits/energy/knowledge a `stock_cap` and `stock_cap_per_storage`; `ResourceLedger.configure/is_network/physical_used/network_cap/network_room` implement the rule; `logistics_system.gd` `_room` counts crates only; `colony_simulation.gd` configures the ledger, `_apply_trade` uses the credit vault, `_storage_used` counts crates only, the tax warning reads "Credit vault is full"; `production_system.gd` wastes network overflow silently instead of reporting a block.
- Measured after the fix (same run): food 110 → 342, water 100 → 335, energy 40 → 295 (limit 300), credits 260 → 524, nobody starves, no tax lost; producers are blocked only on days when the crates really are full (warehouse 650/650 with food and water). Happiness still ends at 0.23 because the starting city has no clinic or other service and all 12 residents turn sick; that is the existing service design, not a storage fault.
- Tests (local, Godot 4.7.2 headless): new `balance_smoke` (41 assertions: ledger rules, the data/logistics group match, caps and warehouse bonus, a 60-idle-day run, save/load including an over-limit legacy save); `budget_smoke` 32 (credit-vault wording, full crates no longer block taxes); `underground_facilities_smoke` 36 (vault removal counts crates only); the other eleven unchanged (69 / 7 / 65 / 16 / 14 / 28 / 40 / 153 / 31 / 19 / 80). `balance_smoke` is in `android-city.yml`. Actions run 46821426329 on commit 200529724d8a12993e96098cf348983648193502 succeeded: the log shows CITY_GATE 69, PRESENTATION 7, STACKING 65, CITY_VIEW 16, ROUTINE 14, LOGISTICS 28, PROGRESSION 40, EVENTS 153, UNDERGROUND_FACILITIES 36, GOALS_UI 31, BUDGET 32, TOUCH_UI 19, SCIFI 80, BALANCE 41, then the APK export (artifact `dream-engine-city-200529724d8a12993e96098cf348983648193502-android-arm64`, id 15575983342, 28,405,146 bytes, expires 2027-01-01). Not installed on a phone by the user.
- Known limits: food and water can fill the warehouse and block building materials until the player builds more warehouses (no per-resource cap yet); limits (1500/200/200 plus per warehouse) are unplayed; nothing was run on a phone.
- City Completion Gate stays OPEN; space stays postponed (D-024).

## Space readiness review — 2026-12-02 (verdict: NOT READY; City Completion Gate stays OPEN)

- Asked by the user ("crezi că suntem gata de spațiu?"). Read: CITY_PHASE.md (gate), SPACE_EXPANSION.md, SPACE_INFRASTRUCTURE.md, ROCKETS_AND_PHYSICS.md, UNIVERSE.md, ROADMAP.md, VISION.md, modules/mining.md, D-020/D-023/D-024, and the current code tree.
- Space code today: none that works. `vehicles/` holds only a `.uid` stub; `world/` has the single home-world definition; nothing models other bodies, orbits, rockets, parts, staging, stations, probes or habitability. The sci-fi buildings of D-032 (shield, observatory, teleporter pad, shuttle bay) are surface services; the shuttle bay is surface freight, not a spacecraft.
- Seams that already help: world coordinates owned by `world/`; research can later unlock capability ids; scenario `atmosphere` and shield cover are the first environment-constraint code a habitability check can reuse; `get_detection_coverage()` / `get_detected_threats()` are the observatory hook; D-033 network resources fit orbital power/credit networks.
- Gate items still open (CITY_PHASE.md numbering): 10 — the user has not yet confirmed any of the last builds on a phone (crash fix, swipe fix, stacking, sci-fi, this fix); 4 — the underground system is being replaced by the user and was not touched; 3/5 — consumer-side logistics is missing (inputs are not hauled to consumers) and nothing has been playtested for balance (the idle-city storage choke only surfaced from a probe); 9 — no measured profile on the phone; 8 — interrupted-save recovery review. Gate item 6 (mayor delegation under D-011) and a full mod API lifecycle (M5) also still need a review before closing.
- The D-020 v1 space scope is a large separate body of work (Moon, asteroids, a basic station, a first spacecraft, orbital flight); a sensible first slice later is a small vacuum-flight vertical slice (launch pad, a few parts, thrust and fuel, one body with gravity), not the whole physics document.
- Space stays postponed (D-024). This review records an assessment, not a change of scope.

## Dig tool — 2026-12-04 (LOCAL TESTS ONLY; CI PENDING; NOT TRIED ON A PHONE)

- Request (user, 2026-12-02, after playing): digging should be a button/tool like building placement instead of the old panel. This reverses the earlier "do not touch the underground code" note: the user asked for it. `terrain/underground_grid.gd` and the colony underground rules were NOT changed.
- D-034. `rendering/world_view.gd`: dig mode (`begin_dig/end_dig`, `set_dig_frontier`, `set_dig_cursor`, `dig_cell_tapped`, vertical drag scroll, more ground opened below the surface, frontier outlines and cursor). `ui/screens/game_screen.gd`: "Dig" button in the bottom bar (new pickaxe icon), dig bar reusing the placement bar, cell options in the side panel, simplified Underground tab. Locale keys added (RO/EN).
- Screenshots on the headless renderer (1170×540) show the bar, the lit cells, a 9-deep shaft with the cursor below it and the cell panel; they do not prove touch behaviour on a phone.
- Tests (local, Godot 4.7.2 headless): `goals_ui_smoke` 48 assertions (was 31): no-shaft prompt, tool opens, big button digs, cursor jumps below, tap moves/digs, dug-cell options, facility build/remove, deep dig scrolls, unreachable rock digs nothing, Done restores the build bar. The other thirteen tests are unchanged and pass.
- Known limits: digging is still free and instant; no drag-select of several cells; no phone validation. City Completion Gate stays OPEN; space stays postponed (D-024).

## Consumer-side logistics — 2026-12-04 (LOCAL TESTS ONLY; CI PENDING; NOT TRIED ON A PHONE)

- Request (user, 2026-12-02): raw materials must reach the buildings that need them. Gate item 3/5 ("consumer-side logistics is missing") is the same gap.
- D-035. `colony/logistics_system.gd`: `run_day(buildings, ledger, day, recipes)`, `_dispatch_supply`, `supply_targets`, `inbound_total`, `prime_supplies`, `_pick_source`, `_take`; `_pick_destination` now returns only warehouses (`is_storage`); report fields `supplied` and `supply_short`; restored shipments keep `kind`. `colony/production_system.gd`: hauled recipe inputs are read and consumed from the consumer's own `inventory` when a logistics object is passed (the legacy path is kept for network inputs and for callers without logistics). `colony/colony_simulation.gd`: passes the recipe catalog, primes buffers at new game, building reports show "Waiting for delivery of X" / "No X in storage". `colony/data/logistics.json`: `supply_buffer_days` 4. `ui/screens/game_screen.gd`: Reports line "Supplied".
- Found while testing: producers' output used to land in any building that accepts inventory (not just warehouses), so a far workshop could end up holding stone nobody asked for; fixed by the warehouse-only destination.
- Idle check on the real new game (60 idle days, seed 40721, events off, measured after this change): food 110 → 262 (day 11) → 256 (day 61), water 100 → 259, energy 40 → 295 (limit 300), credits 260 → 524, nobody starves, no "waiting for" warnings. Food and water hold at about 256 because the warehouse crates are full (about 650 of 650); the earlier 342 figure had part of the goods sitting in non-warehouse buildings. Happiness still falls to 0.23 (no clinic, same as before).
- Tests (local, Godot 4.7.2 headless): new `supply_smoke` (42 assertions: buffers primed, shipping from warehouse, waiting vs missing status, shared haul capacity and travel time, far consumer, empty-first order, warehouse-only destinations, save/load of supply shipments, a sawmill → workshop chain); `city_gate_smoke` 70 (timber → planks now asserts the delivery delay); all fifteen scripts pass: 70 / 7 / 65 / 16 / 14 / 28 / 40 / 153 / 36 / 48 / 32 / 19 / 80 / 41 / 42. `supply_smoke` is in `android-city.yml`.
- Known limits: no player-defined routes or priorities; source is always the nearest stocked warehouse; unplayed on a phone. City Completion Gate stays OPEN; space stays postponed (D-024).

