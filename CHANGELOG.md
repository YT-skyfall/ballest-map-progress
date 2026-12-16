# Changelog

## 0.1.3

- Do not interrupt another plugin's active ghost download or replace unrelated loaded replay data.
- Hold the last credible route estimate off-route; recover after a sustained, unambiguous re-entry.
- Index route segments to bound ordinary matching work; build checkpoint markers incrementally.
- Anchor a reference that arrives after a checkpoint has already been reached.
- Preserve the end of long locally recorded routes via progressive sample decimation.
- Avoid caching runs when enabled partway through; stop tracking when disabled; debug logging is opt-in.
- Add public-facing metadata, README, original icon and screenshot.

## 0.1.2

- Fix checkpoint respawns incorrectly resetting to zero while Ballest temporarily removes the ball.

## 0.1.1

- Round the fill and background using the game's native widgets.

## 0.1.0

- Initial route-matched HUD and checkpoint fallback.
