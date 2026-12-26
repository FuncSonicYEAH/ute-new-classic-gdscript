# UNDERTALE Engine: New Classic (GDScript)

A GDScript port of the Godot Engine 4.8 reconstruction of the GameMaker Studio 2
UNDERTALE Engine by TML233 ([TML233/UndertaleEngine](https://github.com/TML233/UndertaleEngine), MIT).
system, overworld, menus, saves, localisation, dialogue, audio and demo tooling.

## Requirements

- Godot Engine **4.8** (standard build, no .NET needed).
- Windows, Linux or macOS desktop environment capable of running Godot's Mobile renderer.

## Running the project

1. Open `project.godot` in Godot 4.8.
2. Wait for the first asset import to finish.
3. Press **F5** (or click **Play**).

From a terminal:

```sh
godot --path .
```

## Controls

| Input | Action |
|---|---|
| Arrow keys | Move / navigate menus |
| Z or Enter | Confirm / interact / advance text |
| X or Shift | Cancel / back |
| C or Ctrl | Overworld menu (items, stats, phone) |
| F2 | Restart the game |
| F4 | Toggle fullscreen |

## Project layout

| Path | Contents |
|---|---|
| `src/engine/core` | `GameBootstrap` autoload (registered as `GameBootstrapRoot`), service base, `MapRoom` room base, constants/enums, `World` (camera, fader, captions, clock) |
| `src/engine/services` | Animation, input, localisation, items, saves, encounters, audio, dialogue, demo recording and player services |
| `src/engine/text` | `TextTyper` `{command}` markup engine, `TextSingle`, `Face`, fonts |
| `src/engine/display` | Camera, fader, closed captions, demo recorder/player overlay |
| `src/engine/overworld` | Player character, signs, save points, boxes, blocks, hints and warp triggers (`*.gd`), `OverworldRoom`, object scenes in `scenes/`, TileSet in `tiles/` |
| `src/engine/battle` | Battle state machine, board, soul, bullets, menus, damage and results |
| `src/engine/ui` | Logo, main menu, naming/confirm screens, item/stat/phone menus, dialogue box, save UI and game over |
| `src/engine/rooms` | Manifest reader and `RoomHost`, which rebuilds the non-overworld rooms from `generated/manifest.json` |
| `src/game` | Boot scene (`scenes/boot.tscn`) and room scenes (`rooms/*.tscn`) |
| `assets` | Imported sprites, audio, fonts and localised resources; `assets/tiles/overworld_tiles.png` tile atlas |
| `generated/manifest.json` | Sprite metadata and manifest room/instance data used at runtime |

All project script, scene, resource and folder names are snake_case (`class_name` identifiers stay
PascalCase as required by GDScript conventions).

## Credits and license

This project is based on the design, behaviour and asset set of
[TML233/UndertaleEngine](https://github.com/TML233/UndertaleEngine) (MIT License,
Copyright (c) 2019 TML233), including its demo sprites, audio, fonts and localised text.
The GDScript port is released under the MIT License; see `LICENSE` for the full text
and both copyright notices.

UNDERTALE is a trademark of its respective owner. This is a fan-made engine reconstruction, not the
original game.
