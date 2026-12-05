# Local combat diagnostics

The bounded logger records errors/stacks, unfinished and completed preparation/movement/pathfinding/Quick-target/arrow operations, render calls over 250 ms, delayed event-loop heartbeats, WebGL context events, and preparation progress. Context includes build, browser, round, active actor, view, snow and worker state. It does not change game clocks, animation or rendering quality.

The bottom-right Export diagnostic log button downloads current and previous browser sessions. A localStorage recovery snapshot is saved every five seconds and on errors/page exit. Storage failure never blocks play. A fully blocked or terminated browser cannot guarantee its last buffered entries are saved; elapsed delays can also include OS suspension.

For direct assistant access, run:

    python scripts/diagnostic-receiver.py --directory <absolute-log-directory>

The receiver listens only on 127.0.0.1:8277. Localhost game pages POST bounded snapshots, including operation-start entries (at most twice per second, one request in flight). Remote hosted games never POST. The receiver checks localhost origins, limits requests to 512 KiB and retains eight session JSON files. It serves no project files and never executes log contents. This is local developer diagnostics, not a production/network service.

This workspace uses C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure Party Development_/diagnostics. The assistant reads these files directly. Receiver status is displayed in the game. After a computer restart the receiver must be restarted; browser recovery/export still work when it is unavailable.

Verification: bounded core unit test, full combat regression suite, and browser preparation/error/delivery/reload recovery check. Synthetic QA errors are labelled DIAGNOSTIC_TEST_ONLY.

Process: before each user-visible delivery, update local build metadata and its timestamp, verify the served build, and checkpoint accepted changes before the next optimization. Do not claim a publication or alter publishedRelease for local work.

Verified R238C462: 260/260 combat regressions; real combat-start span and direct receiver file verified; previous-session reload recovery; synthetic uncaught/rejected errors; download export with receiver offline. Browser checks: scripts/check-combat-diagnostics.cjs and scripts/check-combat-diagnostics-fallback.cjs (PLAYWRIGHT_MODULE/BROWSER_EXECUTABLE environment overrides).

## R238C471: water-crossing freeze investigation (2026-11-29)

Preserved Firefox session `1795951595786-mv6fik.json` reports build R238C469. Last delivered movement (2,0) to (3,0) completed in 637 ms; Quick target selection began at 642476 ms with no subsequent delivered completion. Earlier searches took 4–30 ms. The throttled transport can omit nested starts, so this does not isolate visibility versus pathfinding or establish the exact stuck stack.

In a separate production Chrome session, ordinary Quick target selection at x=0..11,y=0 took 0–32 ms. A diagnostic override making every melee reach goal false reproduced a 4449 ms synchronous Quick selection and 219012 water-cost calls. This is an unreachable-goal stress reproduction, NOT proof the user's targets were unreachable. No gameplay search behavior was changed. The renderer and event loop cannot advance during this synchronous work.

Fixed a confirmed diagnostic defect: worker registry is a Set, but context attempted `.map` directly. The snapshot fallback silently discarded the whole context. Context now spreads the iterable and includes bounded (128) actor positions and Quick Command state. Regression: scripts/test-combat-diagnostic-context.mjs. Existing Quick movement and AI water-path tests pass. Preserve original receiver files before opening test sessions; receiver retains only eight sessions.

## R238C472: repeated Quick Command water queries (2026-11-29)

Quick target selection now shares at most 32768 exact directed-edge water costs, keyed by unit identity and resolved facing, for the duration of its single synchronous call. The cache is released in finally, including exceptions; nothing persists across movement, event-loop yields, or later terrain changes. Target ordering, search traversal, water thresholds and impassable-water behavior are unchanged. This addresses the reproduced stall mechanism, not a proven explanation of the original indefinite Firefox freeze.

Paired production Chrome stress probe, same scene and exact choice/path comparison: unreachable melee goals took 3980/3985 ms uncached versus 452/511 ms cached. Actual water-cost computations fell from 219144 to 14976. Ordinary warmed reachable selection remained about 2 ms. These are diagnostic stress measurements, not FPS claims or a reproduction of the user's exact encounter. Script: scripts/profile-combat-quick-water.cjs (PLAYWRIGHT_MODULE/BROWSER_EXECUTABLE overrides). The probe forces unreachable goals only inside its isolated test browser.

Regression scripts/test-combat-water-query-cache.mjs checks exact target/path equivalence, new depth visibility on the next selection, exception cleanup and impassable-water retention.
