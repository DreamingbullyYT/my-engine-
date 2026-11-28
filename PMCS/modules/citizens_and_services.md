# Citizens and services modules — initial rebuild

Status: initial source checkpoint; CI validation pending. Design authority: PMCS/CITY_PHASE.md and PMCS/MODULES.md.

## Ownership
- \`colony/citizens/citizen_model.gd\`: persistent citizen record creation, needs, health/happiness calculation and factor breakdown.
- \`colony/service_system.gd\`: service-radius/quality/staff/condition coverage and daily food/water resource withdrawal.
- \`colony/population_system.gd\`: early housing/citizen growth rule.
- \`rendering/world_view.gd\`: presentation-only resident walking interpolation between home and workplace.
- \`ui/screens/game_screen.gd\`: resident search and inspector; job assignment actions call the colony simulation.

## Current model
Citizens have stable IDs, age, home/job references, district, skills, traits, needs, health, happiness, activity, status, manual job flag, work priority and short history. Needs are inspectable. Happiness breakdown contains living, safety, health, learning, social and purpose factors.

Services are computed for safety, healthcare, sanitation, education, recreation and social needs using district, radius, staff, operational state, condition and service quality. Housing is assigned against real habitat capacity. Food and water are withdrawn daily from connected district stock, then needs/health/happiness are updated.

## Limitations
- Routine animation is currently a presentation interpolator, not a full deterministic schedule/agent pathfinding system.
- No birth/death, comprehensive migration, aging events, disease/epidemics, injuries, hazard models, or long-term education/skill simulation.
- Health/recreation services are early need-coverage abstractions; medical supply, treatment queue and diagnosis are not fully implemented.
- Current population growth is a small rule, not a full demographic model.
- Need rates/weights are placeholder balance values and require simulation balancing.

## Tests
- \`tests/city_gate_smoke.gd\`: citizen persistence, happiness factors, wellbeing under shortages, staffing and inspection. Expand with service radius, staff-capacity, migration threshold, housing overflow and long-run deterministic simulation.

Last source checkpoint: initial rebuild; CI pending.
