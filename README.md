# Engineer's Build Bar

A build menu for Factorio inspired by *Dyson Sphere Program*: every building is two key presses away – first the category, then the building – without opening the inventory. The bar sits above the vanilla quickbar and leaves the vanilla quickbar keys untouched.

Requires Factorio **2.1**. Space Age is optional.

## Controls

| Key | Action |
|---|---|
| `Alt+N` | Open / close the bar |
| `Alt+1` … `Alt+0` | Select a category |
| `Alt+V` | Select favorites |
| `Shift+Alt+1` … `Shift+Alt+0` | Put the building of that slot into the cursor (works with the bar closed, too) |
| Same item key again | Next tier (belts, furnaces, …) or, for single buildings, empty the cursor |
| `Alt+Backspace` | Back: fold the item bar (compact mode) or close the bar |
| Click / Shift+click / Shift+right-click | Pick / craft 1 / craft 5 |
| Ctrl+click | Add to / remove from favorites |
| Right-click (in favorites) | Remove from favorites |

All keys can be rebound under *Settings → Controls → Mods*.

## Categories

| Key | Category |
|---|---|
| 1 | Transport |
| 2 | Storage & Robots |
| 3 | Fluids & Chemistry |
| 4 | Trains |
| 5 | Production |
| 6 | Power |
| 7 | Nuclear & Heat |
| 8 | Defense |
| 9 | Circuits |
| 0 | Space & Planets |

Each building keeps a fixed slot, so a key always means the same building. Buildings that are not researched yet leave an empty slot.

## Settings

Per player, under *Settings → Mod settings → Per player*: visibility mode (toggle / always visible / compact), ghost when not in inventory, close after placing, info line, distance from the bottom of the screen. The ↺ button on the bar resets a dragged position.

## Installation from source

The mod folder must be named `engineers-build-bar` (the name in `info.json`), so clone or link this repository into the mods folder under that name:

```bash
git clone https://github.com/Wulfheart/engineer-s-build-bar-fo-factorio.git ~/.factorio/mods/engineers-build-bar
```

## Concept

The design document is in [docs/concept.md](docs/concept.md).
