# M4 implementation log — 2026-12-14

Status: **in progress; not a milestone handoff**. The user authorized continuation after M3. M2 timing and M3 hardware/graphics acceptance gaps remain open. M5 has not started.

## Verified domain increment

- Typed economy, upgrade effects/levels and 20 achievement definitions. Seventeen upgrade families contain 23 purchasable levels; authored JSON generates Resources and English/Russian catalog strings.
- Progression observes committed organizing transactions and keeps idempotent discovery, placement, section, shelf and room receipts. The 100-item trickle is global across registered rooms. Purchases validate tier, prerequisites, balance and expected current level before spending.
- Cart/chute storage belongs to the same ownership model as world, hands and sections. Failed placement or a full container does not discard items. Mixed carry enforces each type's stack limit separately from total capacity. Authored placeholder stack limits now permit the larger hand upgrades.
- The pacing simulator executes real organizing/reward/purchase transactions for an explicitly hypothetical eight-room, 8000-item layout: 80 sections, 40 shelves and ten categories. This is not the M5 bunker content or a physical playtest.
- 84 tests pass, including reward replay, exact tier boundaries, purchase replay, storage conservation, invalid catalogs, mixed limits and both pacing scenarios. Negative catalog fixtures use `duplicate_deep(DEEP_DUPLICATE_ALL)` so corrupting an external UpgradeDef cannot contaminate the next test.

## Initial pacing evidence

| Scenario | First purchase | Largest gap through 90% | Time to 90% |
| --- | ---: | ---: | ---: |
| Typical | 6.31 min | 11.41 min | 106.32 min |
| Conservative | 6.85 min | 12.28 min | 113.82 min |

Both finish all 23 purchases, earn 290 stars, spend 274 and retain 16. The simulator includes onboarding, amortized return trips, search, pickup/placement, terminal visits and room transitions. Sweep reduces per-item identification by the square root of carry capacity; magnet/scanner reduce declared search costs; speed/cart change amortized travel. Chute is not given a speculative throughput bonus. Purchase order is fixed in scenario Resources. These assumptions must be checked against real play; the conservative scenario is a modest slowdown, not a worst-case human estimate. Full raw records are in `verification/m4/domain/pacing.json`.

## Remaining M4 work

Playable terminal and clipboard; integration of all purchased movement/carry/search effects; timed scanner and matching shelf compass; physical chute/cart; radio, lamp, poster, cat and flashlight cosmetics; photo entitlement integration (full camera remains M7). Add interaction/graphics evidence, repeat the appropriate checks, update documentation and commit the completed increments before final M4 handoff.
