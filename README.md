# Map Progress

A small, native-style progress bar for **Ballest of Them All**. It sits below the race timer, using the game's own font and lime accent.

![Map Progress during a race](screenshot.png)

## What it does

- Estimates course progress from the distance along an available leaderboard replay, preferring your own replay when possible.
- Displays checkpoint markers along the reference route and returns to the last checkpoint's position after a fall or checkpoint respawn.
- Holds progress when the route is unclear and can rejoin an unambiguous reference after a shortcut.
- On a map without a usable replay, shows checkpoints collected out of the checkpoints plus finish. On a checkpointless map, the bar stays hidden until a reference is available.
- A clean complete run can provide a reference for the most recently cached map, including unpublished maps. A failed or partial attempt is not saved as a complete route.
- Displays 100% on a confirmed native finish and resets when a genuinely new attempt starts.

**Progress is an estimate of the reference route, not an official game completion statistic.** Alternate routes, looping tracks, teleporters or maps edited after recording a reference can make the estimate less accurate. It does not change ball movement, race time, checkpoints, medals or leaderboard eligibility.

## Installation

Requires [Ballest Plugin Manager](https://github.com/AnythingGoes-ballest/ballest-plugin-manager) version **0.40.2 or later**.

Once accepted into the Plugin Manager registry, search for **Map Progress** under Plugins → Browse. Until then, for local testing only, extract the source folder to the game's `Ballest/Binaries/Win64/plugins/map-progress` directory and restart the game.

The public listing is not yet live.

## Settings

Open Plugins → Settings → Map Progress.

| Setting | Default |
| --- | --- |
| Show progress bar | On |
| Bar width | 300 |
| Vertical offset | 76 |
| Show checkpoint marks | On |
| Debug logging | Off |

The bar is automatically hidden outside a race, while paused, in the editor, and while viewing a replay. Move it lower with Vertical offset if you use other HUD overlays.

## Compatibility and data

Uses only the public Plugin Manager scripting API. No separate executable, DLL, custom server, external network permissions, or dependency plugins. Reuses the manager's Steam replay data when available; it avoids replacing an unrelated or in-flight ghost selection. At most one clean locally recorded route is cached in the plugin's own storage. Disable the plugin whenever you want.

## Feedback

When reporting a problem, include the map name or Workshop link, the plugin and Plugin Manager versions, and whether it happened during a restart, fall, checkpoint respawn, alternate route, or finish. If useful, turn on Debug logging and include relevant Map Progress lines from the Plugin Manager console. Do not send private logs or Steam credentials.

Independent community plugin by YT-skyfall. Not an official game feature.
