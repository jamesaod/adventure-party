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
