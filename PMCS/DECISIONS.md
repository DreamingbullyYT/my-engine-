# Accepted Decisions

Change a decision only through a new entry explaining the reason, migration impact, and compatibility consequences.

## D-001 — Official unmodified Godot
Status: ACCEPTED. Use official Godot 4.7.x; do not maintain a custom source fork by default. Keep Dream code in a separate GDExtension. Reconsider source patches only if a required capability cannot be achieved through public extension points and alternatives are documented.

## D-002 — Separate Dream Runtime
Status: ACCEPTED. Dream runtime/API code lives outside Godot's source tree to keep upstream clean and upgrades manageable.

## D-003 — Android ARM64 first
Status: ACCEPTED. Primary ABI is arm64-v8a. CI must produce Android ARM64 artifacts before Android support is claimed.

## D-004 — GitHub Actions as primary build environment
Status: ACCEPTED. The user has no PC development environment. CI must be reproducible, produce useful logs/artifacts, and fail loudly. Physical-device validation is performed by the user.

## D-005 — Script-first .dmod (SUPERSEDED by D-010)
Historical decision: ordinary mods were planned to use Lua, JSON, scenes, and assets. Superseded by D-010 before runtime implementation. No Lua runtime is required by the accepted design.

## D-006 — NeoForge-like extensibility, not compatibility
Status: ACCEPTED. Aim for registries, events, hooks, lifecycle, dependencies, networking, and data-driven content. Do not claim compatibility with NeoForge/Minecraft Java mods.

## D-007 — Native mods are trusted code
Status: ACCEPTED. Native code can crash, corrupt memory, access files, or compromise the process. Do not promise safety or sandboxing without a tested threat model.

## D-008 — Small modular changes
Status: ACCEPTED. Prefer separate modules and focused patches. Avoid invasive upstream changes.

## D-009 — PMCS is mandatory
Status: ACCEPTED. Update project memory in the same change as meaningful architecture, API, status, or workflow changes.

## D-010 — GDScript is the primary .dmod language
Status: ACCEPTED — 2026-11-27. Ordinary .dmod mods use Godot GDScript as their primary language, alongside JSON, scenes, and assets. This resolves the conflict with the earlier Lua-first PMCS proposal and aligns PMCS with the game's MOD_API.md and PLAN.md.

Rationale:
- GDScript is native to Godot and integrates with its objects, scenes, signals, resources, and APIs.
- It avoids maintaining and binding a second scripting runtime for ordinary mods.
- It supports deep game-specific integration while retaining a documented stable Mod API.
- C++ remains available through Dream Runtime/GDExtension for native integration and performance-critical code.

Consequences:
- Remove Lua as a planned runtime dependency; do not build a Lua VM for standard mods.
- Use .dmod packages containing mod.json, GDScript, JSON, scenes, and assets.
- Mods are trusted code, not sandboxed. The manager warns and requires explicit activation.
- Direct access to game internals is permitted by design but is not a stable compatibility guarantee.
- Historical Lua experiments and CodeGraphContext Lua smoke fixtures remain historical only.
- Runtime script loading/execution must be verified on exported Android ARM64 before claiming support.


## D-011 — Gradual mayor autonomy based on player oversight
Status: ACCEPTED — 2026-11-27.
The mayor begins mainly as an adviser, recommending improvements and warning about problems. As the player spends more in-game time away from a colony or gives it less direct attention, the mayor progressively assumes more routine management. This is a gradual response to reduced oversight, not a mandatory mayor appointment or a simple permanent autonomy toggle.

The mayor must obey actual resource, workforce, infrastructure, production, and logistics constraints. The player can return and intervene. Reports should explain what the mayor recommended, what they did, and why. A colony can still fail or be destroyed; future enemies and other severe threats must remain capable of causing loss. The mayor is not an invulnerability system.

## D-012 — Modular orbital settlements and mobile colony ships
Status: ACCEPTED — 2026-11-27.
The space-settlement design includes small functional satellites/probes, large modular orbital stations, and very large mobile colony ships/megaships. Stations support docking and player-installed modules. A mobile colony ship can function as a planetless settlement if equipped with sufficient life support, power, food production, storage, population facilities, and other required modules. Asteroid bases, orbital habitats, industrial platforms, and shipyards may extend this family.

Rationale: space infrastructure should support more than observation satellites and should allow civilization to exist and expand without requiring every settlement to be founded on a planet.

Consequences:
- Keep satellites, stations, and mobile colony ships as distinct entity classes or capability profiles, not one decorative satellite type.
- Make stations and colony ships modular and extensible through the game host and mod API.
- Their survival and operation depend on real installed systems, resources, and logistics; no free power, supplies, or guaranteed safety.
- These are design requirements only; no implementation is implied.


## D-013 — Autonomous mobile-colony fleets and permission-gated planetary expansion
Status: ACCEPTED — 2026-11-27.

A mobile colony ship/megaship has its own mayor and can develop as a mobile settlement. Its administration may design, select, and construct any ship types for which it has the required designs, technology, shipyard capability, workforce, materials, components, energy, fuel, and time. Its fleet choices are driven by its needs and plans; this is not free or instantaneous ship creation.

After the civilization has explored roughly 5–6 star systems, a mobile-colony mayor may ask the player for permission to begin autonomous expansion to additional planets. The threshold is a progression/balance target, not a reason to bypass discovery, travel, or logistics. The player must explicitly approve this expansion policy; the mayor does not silently colonize new worlds before permission.

Automatic planetary colonization is restricted to worlds assessed as genuinely habitable for the colony's current biology/technology and available infrastructure. The assessment must account for surface or atmospheric conditions, temperature, pressure, atmosphere, gravity, radiation, water, resources, and other relevant hazards. The Sun is never a colonization target; Mercury is not an ordinary habitable colony target; Venus's surface and gas-giant interiors are not ordinary habitable targets. Specialized floating habitats in suitable atmospheric layers (for example, Venus's upper clouds), orbital habitats, and settlements on suitable moons are separate engineered settlement cases, not proof that the planet itself is ordinarily habitable.

The mayor must verify that an expedition can be supplied and sustained: population, transport capacity, ships, life support, food, water, power, construction materials, communications/logistics, and a viable landing or habitat plan. Colonies founded this way receive their own local governance and remain subject to the same economic, physical, and survival constraints as player-founded colonies. The player can inspect reports and history, change or revoke permissions, and intervene.

This decision extends D-011 and D-012. It is a design requirement only; no implementation is implied.


## D-014 — Reference-guided gameplay and flight design
Status: ACCEPTED — 2026-11-27.

Use The Final Earth 2 as a design reference for colony simulation (individual citizens, worker assignment, production/consumption, housing and services, happiness, research, upgrades, policies, and open-ended settlement growth) and Spaceflight Simulator as a design reference for part-based spacecraft construction and readable orbital flight (part properties, mass, propulsion/fuel accounting, staging, map/orbit planning, atmospheric flight, docking, landing, and payload operations). Adapt the underlying gameplay principles to Dream Engine's spherical worlds, multi-colony economy, modular space settlements, NPC automation, and deep modding API. Do not copy source code, assets, names, distinctive UI, or exact balance values. The detailed project contracts live in GAMEPLAY.md and ROCKETS_AND_PHYSICS.md, with supporting systems in UNIVERSE.md, AUTOMATION.md, SPACE_INFRASTRUCTURE.md, and PERFORMANCE_AND_SIMULATION.md.

The game clock pauses when the app is closed by default; time warp is player-controlled while the game is running. This avoids punitive offline progression and follows the active-play focus of the reference games. This is a project design baseline, not a claim about identical implementation in either reference title.

## D-015 — Guided first-launch tutorial followed by free sandbox
Status: ACCEPTED — 2026-11-27.

The default first-launch experience begins with a guided tutorial and then transitions into an open, unrestricted sandbox. The tutorial introduces essential systems progressively through practical objectives; it is not a mandatory campaign and does not impose a permanent sequence of objectives after completion.

The tutorial must be skippable and replayable later. Skipping it must not remove access to content or advanced mechanics. Advanced controls and systems remain available when the player chooses to explore them; onboarding may explain them progressively but must not lock them behind arbitrary player levels.

Rationale: provide a welcoming learning path for mobile players without compromising the game's open-ended sandbox identity.

Consequences:
- The new-game/first-launch flow should make the guided tutorial the default path.
- After the tutorial, the player enters the same free sandbox experience available to players who skip it.
- Tutorial progress and completion should be saved per game/profile as appropriate, without making tutorial completion a prerequisite for sandbox access.
- This is a design decision only; no tutorial implementation is implied.


## D-016 — Adaptive hybrid rendering and visual LOD for colonies
Status: ACCEPTED — 2026-11-27.

Buildings use a hybrid, distance-aware rendering system. The world keeps stable logical sectors and coordinates; rendering cache regions may change size dynamically according to zoom, visible density, and measured device constraints. At close range, buildings are rendered individually. At medium and far range, static building visuals may be baked into sector caches, with multiple sectors combined into larger caches where useful. Dynamic components (for example lights, doors, machinery, smoke, particles, damage indicators, and other animated effects) remain separate where needed. Selection and interaction always use authoritative building data/geometry, never pixels from a baked texture.

Cache updates are localized: changes mark affected regions dirty, rapid edits are batched, and only affected cache regions are rebuilt. A previous valid cache remains visible until its replacement is ready. Cache generation and GPU resource upload must respect Godot's thread-safety requirements; background work may prepare data, while GPU operations occur on the appropriate rendering thread. Cache memory is budgeted and evictable; multiple visual LODs and smooth transitions avoid popping/flicker. Exact sector sizes, zoom thresholds, cache dimensions, and numeric budgets remain profiling-driven, not fixed by this decision.

Building animation and visual detail adapt gradually with distance and performance. Close buildings can show full animation and effects; medium-distance buildings use reduced animation/effects; distant buildings use minimal or no animation; off-screen buildings do not spend resources on visual animation. Animation state/time must remain coherent when detail is reduced and later restored. The player can choose an automatic mode or manually select quality/performance preferences. Automatic adaptation may use zoom, visible workload, frame-time/performance signals, and reliable device thermal/resource signals when available. Selection temporarily promotes the selected distant building's visual detail without promoting the whole planet. These visual settings must never change building functionality, production, economy, physics, or simulation time.

Citizens remain persistent logical individuals in the simulation. Their visual representation is pixel-scale and uses distance-aware visual LOD: near the camera they may be drawn as individual moving/animated pixels; with increasing distance, movement/animation update cadence and visual detail are reduced; once individuals are too small to be meaningfully distinguished, their sprites are no longer drawn. This is a rendering decision only: citizens are not deleted, merged destructively, or removed from population, jobs, needs, health, skills, identity, or save data merely because they are not visible. Their simulation continues at the appropriate active/nearby/distant simulation tier defined by the performance specification.

Rationale: preserve a lively, inspectable colony while reducing draw calls, animation work, texture rebuild cost, GPU memory pressure, and battery use on Android. Keep rendering caches strictly separate from authoritative gameplay state.

Consequences and validation:
- Keep source building assets/resources, logical building records, and baked visual caches separate.
- Keep dynamic overlays and interaction/selection data independent of baked static textures.
- Prevent cache thrashing with batching, stable logical partitioning, cache reuse, eviction, and hysteresis around LOD transitions.
- Provide safe fallback to individual/simple rendering if cache generation fails or a modded asset cannot be baked.
- Modded buildings must be able to declare static and dynamic visual components or opt out of baking when required; their gameplay behavior remains independent of rendering LOD.
- Profile CPU, GPU, draw calls, frame time, memory/VRAM, rebuild latency, battery, and thermal behavior on target Android ARM64 devices before setting numeric thresholds or claiming performance targets.
- This is a design decision only; no rendering, citizen simulation, or gameplay implementation is implied.


## D-017 — Hybrid excavatable terrain and underground colonies
Status: ACCEPTED — 2026-11-27.

Planetary terrain uses a simple, readable side-view visual style guided by the design principles of Spaceflight Simulator; do not copy its assets, code, names, or distinctive presentation. Planet surfaces retain their spherical/radial world geometry. Vegetation is intentionally minimal, guided by the restrained colony-world presentation of The Final Earth 2. Vegetation is primarily a visual accent; any plant that affects gameplay must exist as authoritative simulation data rather than only as decoration.

Terrain supports a hybrid approach to mining and underground settlement. Excavated tunnels and chambers are real, traversable gameplay spaces in areas where the player digs and builds. The implementation may use simplified or abstracted representations for distant, hidden, or otherwise irrelevant underground details instead of simulating every rock fragment or voxel at full fidelity. The player can establish underground colonies and place appropriate facilities in excavated spaces, subject to terrain, structural, environmental, access, resource, power, and life-support constraints defined by later gameplay specifications.

Terrain modification is local, not a requirement to deform or rebuild an entire planet. Excavation, mining, and other terrain edits invalidate only affected regions and their dependent visual/physical data. The authoritative terrain, excavation topology, resources, building placement, and collision/gameplay state must remain separate from visual caches. Surface mining may expose or consume deposits; asteroid mining remains a distinct space-mining activity and does not imply that all asteroid surfaces use the planetary underground-colony system.

Rationale:
- Preserve the readable, low-detail planetary presentation and mobile performance.
- Enable meaningful underground colonies and physical passageways without requiring globally deformable high-resolution terrain.
- Keep the system extensible for future mining tools, underground structures, and modded terrain interactions.

Consequences and validation:
- Represent excavated passages/chambers as persistent logical world data with stable coordinates and connectivity; do not treat a baked texture as the authoritative tunnel.
- Update terrain visuals and collision locally after excavation, while retaining unaffected valid caches.
- Use distance/visibility-aware simplification for underground rendering and simulation, without losing persistent colony, resource, or structural state.
- D-018 resolves the initial gameplay rules for tunnel stability, structural supports, and excavation/material differences; see D-018.
- Profile local excavation updates, collision changes, underground rendering, memory, and save/load on Android ARM64 before choosing numeric limits.
- This is a design decision only; no terrain engine, mining, or underground-colony implementation is implied.


## D-018 — Simplified underground stability, no support structures, and uniform excavation
Status: ACCEPTED — 2026-11-27.

The initial game does not simulate structural stability or cave-ins for ordinary excavated tunnels and chambers. Tunnels remain stable by default; there is no per-segment rock-pressure, structural-strength, or collapse-risk simulation.

Underground tunnels and chambers do not require structural supports. The initial design includes no support beams, pillars, reinforcement structures, or automatically generated support decorations. This deliberately avoids an additional construction, rendering, resource, and simulation system.

All terrain uses the same basic excavation rule in the initial game. Do not implement a complex per-material hardness or digging-resistance simulation. Different terrain/material types may still contain different resource deposits and therefore produce different mining yields or discoveries; material identity and resource content remain meaningful without changing the basic excavation mechanic.

Rationale:
- Keep CPU cost and implementation complexity under control as the game already has many planned simulation systems.
- Preserve underground construction and mining gameplay without introducing a detailed geology/structural-engineering simulation.
- Leave room for future expansion through mods or a separately accepted design change, without making it part of the initial baseline.

Consequences:
- No routine cave-in simulation, structural support placement, automatic support decoration, or material-specific digging physics in the initial implementation.
- Excavation still updates authoritative terrain geometry/topology, collision/navigation, deposits, and affected local visual data as specified by D-017.
- This decision does not remove resource differences between materials or deposits.
- This is a design decision only; no excavation or terrain implementation is implied.


## D-019 — Polar cell terrain with persistent underground topology
Status: ACCEPTED — 2026-11-27.

The planet surface keeps its polar/circumferential coordinate model for radial building placement. Underground terrain uses a local cell grid addressed by angular sector and radial depth relative to the planet surface. Excavated cells form persistent connected passages and chambers; topology and stable cell coordinates, not rendered pixels, are authoritative.

The underground grid is not limited to the old proposal of exactly 12 depth layers. Depth is data-driven and bounded only by explicit world-generation/gameplay limits established later. The grid is chunked/sectorized so excavation updates only affected cells, collision/navigation, deposits, and visual caches. Surface building slots and underground excavation cells are related by coordinates but remain distinct data layers.

Rationale:
- Resolve the conflict between fixed-depth surface slots and free traversable tunnels.
- Keep terrain deterministic, saveable, and straightforward to test.
- Avoid full-resolution voxel simulation and global planet rebuilds.

Consequences:
- Remove the fixed 12-layer excavation assumption from PLAN.md.
- Use integer cell/sector coordinates for authoritative excavation and connectivity.
- Cell size, angular resolution, chunk dimensions, and maximum depth remain profiling/configuration values, not fixed here.
- This is a design decision only; no terrain implementation is implied.

## D-020 — First playable release scope
Status: ACCEPTED — 2026-11-27.

The first playable release (v1) is deliberately limited to one starting planet, its Moon, nearby asteroids, and a basic functional orbital station. It must include the core colony loop, construction/economy/research, a first spacecraft, basic orbital flight, exploration of the Moon/nearby asteroids, and the minimum station functions needed to make the first orbital infrastructure useful.

Interstellar travel, multiple star systems, autonomous interstellar fleets, permission-gated multi-system colonization, and full-scale mobile-colony megaships are later-release (v2+) features. They remain part of the long-term game vision and accepted decisions D-011–D-014; this scope decision postpones them rather than deleting or redesigning them. Advanced station modules may also arrive incrementally after the basic station.

Rationale:
- Deliver a coherent, testable game before attempting the entire intended universe.
- Reduce early CPU, memory, content, and balancing risks on Android.
- Preserve the complete long-term vision while making v1 achievable.

Consequences:
- Roadmap milestones must distinguish the first playable v1 from later expansion.
- Do not implement interstellar simulation or megaship-scale colony simulation as a v1 prerequisite.
- The exact v1 content list can be refined, but it may not silently expand to include the postponed systems.
- This is a scope decision only; no gameplay implementation is implied.

## D-021 — Default flight assistance and first-launch language
Status: ACCEPTED — 2026-11-27.

Rocket flight assistance is enabled by default for new players. It provides optional guidance/stabilization and suggested maneuvers while preserving the same physics, fuel costs, and mission constraints. Manual control is available immediately and is never level-gated. Players can change assistance at any time.

The game automatically selects Romanian or English from the device language when a supported locale is detected. If the device language is unsupported, English is used. Do not force a language-selection dialog on first launch; language can be changed at any time in Settings. Romanian and English are the minimum supported languages for the initial release.

Rationale:
- Give mobile newcomers a usable default without taking away direct control.
- Avoid an unnecessary first-launch interruption.
- Support the user's two primary target languages while retaining an explicit override.

Consequences:
- Assistance changes control guidance only; it must not alter physics or silently automate consequential actions.
- Manual controls remain immediately accessible.
- Localization fallback and override behavior must be covered by tests.
- This is a UX decision only; no UI implementation is implied.


## D-022 — Modular-by-default game architecture
Status: ACCEPTED — 2026-11-27.

The game must be implemented as cohesive, independently understandable modules with clear ownership, contracts, and focused tests. The goal is to make features easy to add, replace, test, and debug without repeatedly patching giant central files. The module catalog and dependency rules are defined in PMCS/MODULES.md and PMCS/ARCHITECTURE.md.

The game is divided by domain boundaries such as world/terrain, colony simulation, vehicles, physics, exploration, infrastructure, automation, rendering, UI, save system, modding, Android platform integration, and the separate native Dream Runtime. The exact source tree may evolve as implementation reveals the right boundaries; the catalog is a guide, not an instruction to create unused or empty modules.

Each module owns its authoritative state and rules. UI is not a gameplay authority; rendering is presentation-only; simulation and physics are shared services; modules communicate through small explicit contracts, direct calls for request/response, and events/signals for notifications where appropriate. Circular dependencies, duplicated rules, catch-all scripts, and giant all-purpose managers are prohibited. The bootstrap/composition root may wire modules but must not absorb their domain logic.

Prefer GDScript for ordinary gameplay. Use C++ in Dream Runtime only for measured native/platform/performance needs. Extend the owning module or introduce a focused module rather than adding unrelated logic to a central file. Split files when responsibilities or independent change/test reasons diverge; do not fragment trivial functions into unnecessary files and do not impose an arbitrary line-count limit.

Every meaningful module has focused tests and, once substantial, a concise PMCS/modules/<module>.md memory note. Cross-module changes must update affected contracts, tests, PMCS, and the generated CodeGraphContext map for the same commit.

Rationale:
- Reduce regressions and merge/edit complexity as the game grows.
- Make it practical for coding agents to navigate, remember, and change one system at a time.
- Keep the base game extensible for the accepted modding design without coupling every feature to the mod loader.
- Make performance work and Android validation local to the responsible subsystem.

Consequences:
- M1 stays small and establishes the official Godot Android foundation; it does not create every future module in advance.
- Implementation proceeds as small vertical slices, with tests and module memory added as the real code appears.
- This is an accepted architecture decision only; no source modules are implemented by this documentation change.


## D-023 — One continuous city-to-space world loop and city-first camera
Status: ACCEPTED — 2026-11-28.

The player experiences one persistent game world and one continuous gameplay loop. The city, the planetary surface, the home planet, and the local planetary system are different camera scales/areas of the same world, not separate gameplay modes or separate scenes with duplicated state.

### Opening view
- A new game starts with the camera close to the colony/city. Individual buildings, citizens, streets/paths, and local surface details are the primary view.
- The full planetary disc/globe must not be visible on first launch or in the default city view.
- Before the first rocket-launch capability is genuinely unlocked, the camera is constrained to the city/local-region scale. It may pan and zoom locally, but it does not reveal the whole planet or system map.
- This is a presentation rule only. The planet, its coordinates, celestial data, and simulation state already exist in the authoritative world model; they are not created, reset, or loaded as a different game when revealed.

### Rocket unlock and automatic reveal
- When progression first grants the actual capability to build and launch a rocket (not merely when the player opens a menu), trigger one automatic, smooth camera transition.
- The transition reveals scale in order: detailed city → wider local surface/curvature → full home planet → local-system context.
- At system scale, focus/guide the camera toward the nearest real planet recorded by the current celestial-body catalogue. Resolve the target from world data and its actual position; never place a fake decorative planet to satisfy the camera animation. If the current v1 system has no additional planet entry, keep the home planet and the nearest real v1 destination/body visible instead.
- The transition changes camera position/zoom only. It must not teleport the rocket, change orbital state, advance extra simulation time, reset the city, or grant resources.
- After this first reveal, the player can freely navigate between city, planetary, and unlocked system scales in the same world view. The camera may follow a rocket during flight and return to the colony without replacing the game session.

### Continuous gameplay loop
The intended player-facing loop is: maintain and grow the city → build/research the capabilities needed for expansion → unlock and construct rockets → launch and explore the local system → return with useful resources/knowledge or establish supported infrastructure → feed those results back into the same colony. The city remains central; space is an extension of the city's economy and progression, not a detached minigame.

### Architecture and presentation constraints
- Use one persistent game-world scene/session and one authoritative world/simulation state. Camera zoom/pan reveals different scales; it does not change to separate City, Planet, and Space gameplay scenes.
- Context panels, build menus, rocket construction panels, map overlays, and diagnostics may appear as UI overlays, but they must not instantiate a second copy of the world or switch to a disconnected simulation.
- Keep internal code modular under D-022. "One loop" does **not** mean one giant script or a catch-all GameManager. World, colony, vehicles, physics, exploration, rendering, UI, and saving retain their module ownership and explicit contracts.
- Rendering LOD follows D-016. Near-city detail is drawn individually; more distant buildings/citizens are simplified gradually. Visual disappearance never deletes authoritative entities.
- Planetary/radial coordinates and underground topology follow D-017–D-019. Camera coordinates are presentation transforms and must not replace authoritative world coordinates.
- On Android, transitions must be touch-friendly, smooth, interruptible/reversible where safe, and compatible with the reduced-motion/accessibility preference. Numeric zoom thresholds and performance budgets are set by profiling, not guessed.

### Rationale
The colony is the player's home and the centre of progression. Showing the whole planet before the player has any reason to leave the city weakens the intended sense of scale and hides the detail of settlement life. A continuous camera reveal makes the first rocket milestone visibly meaningful while keeping all gameplay connected.

### Migration and compatibility
- The previous planet-first circular overview in `rendering/planet_view.gd` is a rejected opening presentation and must not be treated as the approved main game view.
- Replace that presentation with a city-first world view and a persistent camera controller; keep colony, citizen, building, rocket, and save data authoritative in their existing domains.
- Preserve the existing D-020 v1 content boundary. The camera may focus the nearest available catalogue target, but it does not by itself authorize a new star system, full interplanetary content, or any v2 feature.
- No save-data migration is required merely to change the opening camera. If persistent camera preferences are later saved, version them separately from authoritative simulation data.


## D-025 — Side-on 2D city presentation with tap-to-place building
Status: ACCEPTED — 2026-11-28 (user request: the city should look and play like the reference colony builder, space comes later).

- The city phase is shown side-on: flat ground, sky with a day/night cycle, distant hills, pixel buildings standing on the ground, and small pixel citizens who walk, go to work and go home. The radial world model (D-017–D-019) is unchanged; the flat ground is a presentation mapping of the same surface coordinates and bends back onto the globe during the later D-023 reveal.
- Layout follows the genre, not the reference title's assets: resource bar on top, build cards on the bottom, tap a card, tap the ground to position a ghost, tap again or press Build to construct. Tapping a building or a citizen opens a small info panel. D-014 still applies: all art, names and UI are original code-drawn placeholders; the user's own 32×32 textures replace them later.
- Buildings occupy a footprint measured in tiles (`width_tiles` in the colony building definitions; 1 tile = 12 world units; on the rebuilt home-world radius of 50,000 simulation units this equals 0.00024 rad). Placement is validated by the colony module (`can_place`, `build_at`); the renderer only previews. Saves keep the existing `angle` field, so older saves load unchanged.
- The day/night clock is presentation-only for now and does not affect simulation rules.
- Space controls stay hidden (D-024).



## D-026 — Checkpoint de resetare a sursei: PMCS-only
Status: ACCEPTED — 2026-11-28 (instrucțiune explicită a utilizatorului).
Arborele curent al sursei de pe main este redus intenționat la directorul PMCS/ complet. Toate fișierele și directoarele din afara PMCS/ sunt eliminate din snapshot-ul curent, astfel încât implementarea următoare să fie reconstruită din cerințele scrise și din audit, nu să moștenească prototipul existent ca bază implicită.

Aceasta este o decizie privind starea repository-ului, nu o schimbare a viziunii engine/joc. Istoricul Git nu este șters: codul anterior rămâne în commit-uri istorice pentru inspecție, dar nu este implementarea curentă și nu trebuie restaurat în bloc. Păstrăm toate documentele PMCS, inclusiv hărțile de cod și notele modulelor, marcând explicit descrierile/hărțile dependente de sursă ca istorice până la recrearea codului.

Consecințe:
- main rămâne singura ramură activă; schimbările normale se fac direct pe main conform AI_RULES.md.
- Codul viitor este nou și se implementează pe baza PMCS, cu teste focalizate și actualizări PMCS.
- Nu se poate declara build/APK curent din arborele PMCS-only. Proiectul Godot, extensia, codul de joc, testele și workflow-urile trebuie recreate înainte de noi dovezi CI.
- Commit-urile și CI istorice rămân etichetate ca istorice; niciun build vechi nu validează arborele resetat.
- Nu ștergem, nu aplatizăm și nu rescriem PMCS în cadrul acestui checkpoint.

## D-027 — UI contextual de oraș care cedează automat locul spațiului
Status: ACCEPTED — 2026-11-28 (instrucțiune explicită a utilizatorului).
Dream Engine are o interfață originală pentru oraș în faza de colonie. Când viitoarea vedere continuă a lumii intră într-un context spațial jucabil, comenzile și panourile exclusiv urbane se ascund automat/se estompează, iar interfața relevantă pentru spațiu poate apărea. Este o tranziție între contexte UI în aceeași lume/sesiune persistentă, nu o schimbare către o scenă spațială independentă sau o simulare duplicată.

Reguli:
- Păstrăm sesiunea persistentă unică D-023 și modularitatea D-022.
- UI-ul orașului consumă date de prezentare din colony/world și trimite comenzi prin contracte explicite; nu deține simularea, clădirile, camera sau identitatea entităților.
- Pe durata D-024, toate comenzile spațiale jucabile rămân absente. Handoff-ul contextual este cerință arhitecturală/UI pentru faza spațială ulterioară, nu permisiune de implementare anticipată.
- Controalele ascunse nu mai primesc input. La revenirea în oraș, interfața se restaurează previzibil, fără duplicarea sau resetarea coloniei.
- Indicatorii globali rămân numai dacă sunt utili în ambele contexte; bara de construcție, inspectoarele urbane și panourile specifice orașului nu trebuie să acopere controalele de zbor/orbită.
- Vizibilitatea este comandată de un contract explicit pentru contextul de prezentare, nu de verificări disparate ale zoomului. Numele stărilor/pragurile se definesc când se implementează integrarea spațială reală.
- Suportăm mișcare redusă, întrerupere/reversibilitate sigură, ținte tactile, safe areas și lifecycle Android.
- Layout-ul, culorile, fonturile, iconografia, animațiile și aranjarea exactă rămân originale și nu imită The Final Earth 2.

Rațiune: păstrăm o interfață potrivită managementului orașului fără să o forțăm peste cerințele foarte diferite ale controlului unei nave, menținând în același timp o singură experiență continuă.


## D-028 — Clădiri pe grilă pătrată, stivuibile, cu hitbox și texturi pătrate
Status: ACCEPTED — 2026-11-29 (instrucțiune explicită a utilizatorului).
Fiecare clădire este un dreptunghi aliniat la grila de tile-uri pătrate (width_tiles × height_tiles, 1 tile = 12 unități de arc), iar hitbox-ul de atingere este exact acel dreptunghi. Texturile clădirilor se desenează din blocuri/tile-uri pătrate (cel mult 32×32 px per fișier, dacă vor fi imagini). Clădirile pot fi stivuite una peste alta, ca mecanică de gen (nu se copiază active, nume sau UI din The Final Earth 2 — D-014).

Actualizare 2026-11-29 (instrucțiune explicită): TOATE clădirile au aceeași mărime și același hitbox, ca blocurile din Minecraft: 4×4 tile-uri (48×48 unități), acoperiș plat la înălțimea 48. Toate sunt stivuibile, cu excepția parcului și a puțului de acces. Salvările vechi se încarcă cu dimensiunile din catalog; un layout vechi care nu mai încape (suprapuneri) este refuzat.

Reguli:
- O clădire deasupra solului trebuie să stea integral pe acoperișuri plate ale unor clădiri cu `supports_stacking`, a căror față de sus este exact la baza ei (fără gol, fără sprijin parțial). Tipuri stivuibile acum: habitat, warehouse, clinic, medicine_lab.
- Dreptunghiurile nu se suprapun; înălțimea maximă a stivei este `MAX_TOP_TILES` (16 tile-uri).
- O clădire care susține altele nu poate fi demolată, mutată sau anulată până nu sunt eliminate cele de deasupra.
- Colonia deține elevația (`elevation_tiles`) și înălțimea (`height_tiles`, din catalog); renderul și UI doar le citesc. Salvările folosesc schema 6; salvările mai vechi se încarcă la elevația 0, cu înălțimea din catalog; un layout cu clădiri plutitoare este respins la încărcare.
- Solul rămâne stratificat neted (fără overlay de blocuri) — respins explicit de utilizator; doar clădirile folosesc textură pătrată.
- Camera se învârte în jurul nucleului lumii (rază HomeWorldDefinition.RADIUS): orizontul este drept sub cameră oriunde se derulează.
- Codul de prezentare (pixel painter, building_art, scenery, walkers) a fost reconstruit pe baza codului anterior la cererea explicită a utilizatorului; nu s-a restaurat în bloc, deci D-026 rămâne respectat.
- Nu declară finalizat City Completion Gate; spațiul rămâne amânat (D-024).


## D-029 — Rutine de cetățeni și logistică cu capacitate și timp de transport
Status: ACCEPTED — 2026-11-30 (cerință explicită din City Completion Gate).
- Colonia publică pentru fiecare cetățean `activity` și `activity_target_id`, în funcție de fracțiunea zilei (0 = zori): navetă la serviciu (0–0,04), muncă/școală/îngrijire medicală (0,04–0,46), timp liber la un parc/centru comunitar sau odihnă acasă (0,46–0,62), navetă acasă (0,62–0,66), somn (după 0,66). Boala mută planul la clinică sau la odihnă acasă; copiii (sub 16 ani) merg la școală când există. Randarea doar citește aceste câmpuri.
- Bunurile fizice (materiale, hrană, apă, componente, medicamente) nu mai intră instant în depozit: producătorul le pune într-un buffer de ieșire (outbox, 80 unități), iar logistica le transportă zilnic spre depozite. Fiecare district are o capacitate zilnică de transport (bază + warehouse + path) și un timp de drum în zile întregi care crește cu distanța și scade cu cărările. Bunurile rare pleacă primele; ce nu încape rămâne la producător. Utilitățile, creditele și cunoașterea circulă instant prin rețea. Nimic nu dispare (outbox + în drum + inventar se conservă); demolarea mută outbox-ul în depozit sau este refuzată.
- Salvările folosesc schema 7 (shipments + outbox); salvările mai vechi se încarcă fără transporturi.
- Încă neimplementat: buffer-e de intrare ale consumatorilor și timp de drum al bunurilor către consumatori (consumul rămâne instantaneu din stocul districtului). City Completion Gate rămâne DESCHIS.


## D-030 — Progresie, scenarii, evenimente și facilități subterane
Status: ACCEPTED — 2026-11-30 (instrucțiune explicită: „adaugă cât mai multe lucruri pe care le are The Final Earth 2", în limitele D-014).
- Mecanici de gen, cu nume, valori, texte și artă proprii; nimic nu se copiază din The Final Earth 2 (D-014).
- Epoci și obiective sunt date (`progression.json`); colonia furnizează un context read-only și plătește recompensele o singură dată. Scenariile schimbă resursele de start și rata evenimentelor și au scop/termen; jocul continuă după câștig sau pierdere.
- Evenimentele sunt deterministe (seed lumii + zi) și afectează simularea reală: modificatori de producție, daune de condiție, vânzare de surplus. Pompierii (stație dotată cu personal, rază 20 tile) opresc incendiile; adăposturile subterane reduc daunele.
- Facilitățile subterane trăiesc în celule excavate; starea lor aparține coloniei, se salvează opțional în schema 7 și se validează la încărcare. Rendarea doar le citește.
- Salvările rămân pe schema 7 (secțiuni opționale); salvările vechi se încarcă fără a plăti recompense din nou.
- Limite recunoscute: recompensele și recuperările depind de spațiul liber din depozite; echilibrul valorilor nu este testat în joc; nu există validare pe telefon. City Completion Gate rămâne DESCHIS; spațiul rămâne amânat (D-024).

## D-031 — Buget zilnic și interfață fără ferestre popup
Status: ACCEPTED — 2026-11-30.
- Taxe plătite de rezidenții angajați și sănătoși, întreținere pe clădiri finalizate; nivelul de taxe e o politică a orașului. Întreținerea neplătită accelerează uzura și produce avertisment.
- Interfața jocului nu folosește ferestre popup (drop-down, meniuri): pe telefon un popup ia focusul ferestrei, pauzează jocul și reconstruiește panoul în timp ce popup-ul se deschide, ceea ce a produs un crash. Listele de alegere sunt butoane în panou.
- Derularea cu degetul pornește de pe butoane/carduri (SwipeScroll); un gest de derulare nu mai e tratat ca apăsare.



## D-032 — Servicii SF: scut, observator, teleportor, navetă
Status: ACCEPTED — 2026-12-01 (cerere explicită: teleportoare, observatoare, navete, scuturi peste oraș pentru o planetă fără aer respirabil; „lasă portița" pentru inamici).
- Patru clădiri 4×4 stivuibile, cu nume și artă proprii (D-014): Shield Generator, Observatory, Teleporter Pad, Shuttle Bay. Fiecare cere o tehnologie nouă (Field Projection, Sky Survey, Matter Relay, Shuttle Craft).
- Consumul de energie e o regulă comună a coloniei: o clădire cu `energy_upkeep` ia energia zilnică din districtul ei ÎNAINTE de producție (suportul vital are prioritate) și e alimentată doar dacă primește tot necesarul. Starea `powered` se salvează în clădire (schema rămâne 7). Randarea doar o citește.
- Atmosfera e o proprietate a scenariului (`breathable` / `thin` / `none`, tabel în `progression.json`). Rezidenții a căror casă nu e acoperită de un scut alimentat suferă zilnic pierdere de fericire și sănătate, proporțional cu expunerea. Scenariul nou „Airless Frontier" pornește cu un scut deja construit.
- Scutul acoperă după distanță în plăci (rază 24), reduce cu 80% daunele meteoriților și nu are nevoie de personal. Scutul oprit (fără energie sau stricat) nu protejează.
- Observatorul cu personal arată evenimentele următoarelor 4 zile (aceeași formulă deterministă ca evenimentele reale), dă avertizare timpurie (−40% daune de meteoriți) și publică o rază de detecție. **Portița pentru inamici:** `get_detection_coverage()` și `get_detected_threats()` există, dar nu există inamici, deci lista e goală; nimic nu e simulat în plus.
- Teleportorul: cu cel puțin două plăci alimentate, marfa dintre două clădiri aflate fiecare în raza (10 plăci) a câte unei plăci diferite ajunge în aceeași zi. Nava (Shuttle Bay, cu personal și alimentată, maxim 2) adaugă +90 capacitate de transport și +50% viteză. Este transport de SUPRAFAȚĂ; zborul orbital rămâne amânat (D-024).
- Limite recunoscute: valorile (costuri, upkeep, raze, penalizări de expunere) nu au fost jucate; scutul nu apără de incendii; teleportul nu mută cetățeni; nu există validare pe telefon. City Completion Gate rămâne DESCHIS; spațiul rămâne amânat (D-024).

## D-033 — Resurse de rețea: credite, energie, cunoaștere nu ocupă loc în depozit
Status: ACCEPTED — 2026-12-02 (cerere explicită: „Repară" problema orașului lăsat singur).
- Problemă măsurată (60 de zile fără nicio acțiune, seed 40721): depozitul se umplea în ~3 zile, pentru că energia, creditele și cunoașterea se numărau în aceeași capacitate cu mâncarea și apa; producătorii se blocau, taxele nu mai încăpeau, excesul de energie lua locul eliberat de mâncare și apă, producția de mâncare ajungea la 0 de la ~ziua 10, iar mâncarea scădea la 48 în ziua 60.
- Regula nouă: resursele cu `stock_cap` în `resources.json` (credits, energy, knowledge — exact grupurile „instant" din `logistics.json`, verificat de test) sunt resurse de rețea. Ele NU consumă capacitatea fizică a depozitelor (`storage_capacity` numără doar marfa transportată) și au limită proprie pe district: `stock_cap + stock_cap_per_storage × depozitele terminate` (credite 1500 + 1000, energie 200 + 100, cunoaștere 200 + 100 pe depozit).
- Surplusul de energie al unui generator, când rețeaua e plină, se pierde fără avertisment și nu blochează producția. Taxele care nu mai încap în seiful de credite se pierd, cu avertisment „Credit vault is full". Comerciantul vinde doar cât încape în seiful de credite.
- Cardul de capacitate al depozitului (vault subteran, demolare, evacuare) numără doar marfa fizică. Salvările vechi se încarcă neschimbat; un stoc peste limită nu se șterge, doar se consumă (testat).
- Limite recunoscute: mâncarea și apa pot umple depozitul și bloca materialele (jucătorul trebuie să construiască depozite; nu există încă plafon pe resursă); un oraș fără servicii nu are clinică, deci rezidenții se îmbolnăvesc în jur de ziua 40–60 (e proiectat așa, nu o defecțiune); limitele nu au fost jucate pe telefon. City Completion Gate rămâne DESCHIS; spațiul rămâne amânat (D-024).

## D-034 — Săpatul devine o unealtă, ca plasarea clădirilor
Status: ACCEPTED — 2026-12-04 (cerere explicită a utilizatorului după ce a jucat: panoul de săpat e prea complicat).
- Regulile subterane NU se schimbă (D-017–D-019: intrare prin puț de acces, celule conectate, instant și gratuit, facilități D-0xx). Se schimbă doar interacțiunea.
- Butonul „Sapă" din bara de jos deschide unealta: celulele care se pot săpa sunt conturate, un cursor marchează celula aleasă, butonul mare „Sapă aici" sapă, iar cursorul sare automat la celula de dedesubt (apăsări repetate sapă un puț în jos). A atinge o celulă luminată mută cursorul; a o atinge din nou o sapă. Tragerea pe verticală derulează în jos; terenul se deschide mai mult sub suprafață cât timp unealta e activă.
- A atinge o celulă deja săpată deschide opțiunile ei în panoul lateral (zăcământ, construiește facilitate, elimină). Fila „Subteran" din meniu devine un rezumat cu butonul „Deschide unealta de săpat"; lista de 48 de butoane „Sapă #sector adâncime" și lista „Construiește aici" au dispărut.
- Fără puț de acces, unealta arată „Construiește un puț" și butonul mare pornește plasarea puțului.
- Limite recunoscute: săpatul rămâne gratuit și instant (nu a fost schimbat); nu există selecție pe zonă (tragere pentru mai multe celule); nu a fost încercat pe telefon. City Completion Gate rămâne DESCHIS; spațiul rămâne amânat (D-024).

## D-035 — Logistică pe partea consumatorului: materia primă ajunge la clădirea care o folosește
Status: ACCEPTED — 2026-12-04 (cerere explicită: „materiile prime să ajungă la clădirile care vor acele materiale”; deschide și itemul 3/5 din City Completion Gate).
- Problemă: un atelier sau o topitorie consuma direct din stocul districtului, deci distanța și transportul nu contau, iar producătorii puteau lăsa marfa în clădiri care nu sunt depozite.
- Regula nouă: intrările transportate ale unei rețete (hrană, apă, materiale, componente etc.; NU resursele de rețea D-033) se țin în `inventory` al clădirii consumatoare, ca rezervă de `supply_buffer_days` zile (4, în `logistics.json`). În fiecare zi, din depozitul operațional cel mai apropiat care are marfa, se expediază ce lipsește, începând cu rezerva cea mai goală. Transporturile de aprovizionare (`kind: "supply"`) împart capacitatea zilnică și timpul de drum (și plăcile de teleportare) cu marfa care pleacă de la producători.
- Producția citește și consumă din rezerva clădirii. Dacă lipsește, clădirea spune „Waiting for delivery of X” (marfa e în drum) sau „No X in storage” (nu există în niciun depozit). La joc nou rezervele sunt pline din prima zi; salvările vechi se încarcă (rezervele se completează prin transport).
- Marfa produsă merge doar în depozite (`is_storage`), nu în alte clădiri care „acceptă inventar”.
- Rămân instant din stocul districtului: hrana și apa cetățenilor, costurile de construcție, taxele și comerțul. Raportul zilei arată „supplied” și „supply_short”.
- Limite recunoscute: nu există rute definite de jucător; sursa e mereu depozitul cel mai apropiat cu stoc; nu a fost jucat pe telefon. City Completion Gate rămâne DESCHIS; spațiul rămâne amânat (D-024).
