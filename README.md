<div align="center">

<img src="icon.png" alt="Map Progress icon" width="96">

# Map Progress

**See how far you've made it through a map.**

A community-made plugin for **Ballest of Them All** that adds a rounded progress bar below the race timer.

**Plugin Manager 0.40.2+ · Version 0.1.3**

</div>

![Map Progress during a race](screenshot.png)

## Features

- Shows your estimated progress as a percentage of the map using an available replay route.
- Marks checkpoints and restores progress when you respawn at one.
- Resets to 0% on a new attempt and shows 100% when you finish.
- Matches Ballest's HUD, with adjustable width and position.
- Automatically hides outside races, when paused, and when watching replays.

## Installation

Requires [Ballest Plugin Manager](https://github.com/AnythingGoes-ballest/ballest-plugin-manager) **0.40.2 or newer**.

Once the plugin is approved, you can install it from **Plugins → Browse** in Ballest.

For manual installation, download the source from the [v0.1.3 tag](https://github.com/YT-skyfall/ballest-map-progress/tree/v0.1.3). Place `info.toml`, `main.as`, and `icon.png` in `Ballest/Binaries/Win64/plugins/map-progress`, then restart the game.

## Settings

Open **Plugins → Settings → Map Progress**.

| Setting | Default |
| --- | --- |
| Show progress bar | On |
| Bar width | 300 |
| Vertical offset | 76 |
| Show checkpoint marks | On |
| Debug logging | Off |

## How progress is calculated

The bar estimates distance along an available replay route, preferring your own replay when available. Without one, it falls back to checkpoints. On a map with no checkpoints or reference route, it stays hidden until a clean completed run can supply a route.

Results are estimates, so alternate routes, shortcuts, loops and teleporters can affect accuracy. The plugin remembers a single local reference route. It does not modify gameplay, medals, race times or leaderboards, and requires no separate DLL, server or additional plugins.

## Feedback

If you find a bug, open an issue with the map name or Workshop link, your Plugin Manager version and what happened.

Licensed under [MIT](LICENSE). Made by YT-skyfall.
