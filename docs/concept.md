# Engineer's Build Bar – Concept

A DSP-style build menu for Factorio.

**Status:** v0.5 (implemented in mod version 0.3.0)
**Target:** Factorio 2.1, optional Space Age support

> **Changes in v0.4:** the bar sits directly above the vanilla quickbar and has exactly its width; the item row is on top, the category row below; favorites and the info line are removed; key hints use a larger outlined font. Details: [Changelog](#16-changelog).
>
> **Changes in v0.5:** `Alt+1–0` act on the focused row (category, then building), `F1–F10` pick buildings directly, `Shift+Alt+1–0` is gone. See [section 7](#7-controls) and [section 17](#17-keyboard-navigation-and-tier-switching).

---

## 1. Goal

A build menu inspired by *Dyson Sphere Program* that lets the player reach **any building with two key presses** (category → item), without opening the inventory.

### Design principles

- **Two keystrokes to any building:** first the category, then the item. This holds in every menu state.
- **Visible state:** `Alt+1–0` act on the focused row, and the focused row is always highlighted (yellow key hints).
- **Buildable, not inventory:** the menu shows what can be built, not what happens to be in the inventory.
- **Stable layout:** nothing jumps or resizes when switching categories.
- **Vanilla look & feel:** same slot sizes and styles as the vanilla quickbar.

---

## 2. Decisions

| # | Topic | Decision |
|---|---|---|
| D1 | Categories | Fixed, curated categories (no auto-generation from subgroups in v1) |
| D2 | Hotkeys | Modifier keys only; vanilla quickbar keys stay untouched |
| D3 | Vanilla quickbar | Stays visible **below** the build menu |
| D4 | Item not in inventory | Put a **ghost** into the cursor by default (can be disabled in settings) |
| D5 | Key groups | `Alt+1–0` act on the focused row (category → building, focus moves); `F1–F10` always pick a building (v0.5, replaces `Alt+Shift+1–0`) |
| D6 | Pages | **One** category page; Space Age buildings are sorted into it |
| D7 | Mouse wheel | Not used in v1 |
| D8 | Closing / back | Own back key; the menu is **not** registered as `player.opened` |
| D9 | Favorites | Removed in v0.4 |
| D11 | Slot positions | Fixed per game: a locked building leaves an empty slot instead of shifting the others |
| D12 | Game version | Factorio 2.1 (current release since June 2026; its API differs from 2.0) |
| D13 | Default keys | Toggle `Alt+N`, back `Alt+Backspace`; vanilla already uses `Alt+B/D/U/F/L/E/C/R/G/A/Y/T` |
| D14 | Placement | Directly above the vanilla quickbar, same width (468 px), centered; item row on top, category row below |
| D15 | Info line | Removed; the vanilla item tooltip and the slot states carry the information |
| D10 | Cursor | `LuaPlayer::pipette()` instead of manual stack transfer |

**Rationale for D2:** Factorio's `custom-input` prototypes decide *statically* whether they consume a key (`consuming = "game-only"`). Keys cannot be consumed only while the menu is open, so taking over `1–0` would permanently break the vanilla quickbar keys.

**Rationale for D4:** Ghosts fit Factorio's construction-robot gameplay: the player can plan now and robots build later.

**Rationale for D5:** Two different modifier combinations for two rows were hard to remember. With a moving focus, "Alt held down, tap category, tap building" is the whole rule; the yellow key hints show where the next number goes. The focus does **not** return automatically after a timeout, because an unexpected jump would turn the next key press into a category change. The F keys give players who prefer fixed keys a direct path.

**Rationale for D6:** A second page has no keyboard path. Space Age buildings would need a mouse click or a third key press.

**Rationale for D7:** The API has no mouse-wheel event for GUI elements. A wheel `custom-input` cannot be consumed only while hovering the menu, so the map would zoom at the same time.

**Rationale for D8:** Esc can only be caught by setting `player.opened` to the menu. That conflicts with the "always visible" mode and can interfere with building. A dedicated key has no side effects.

**Rationale for D11:** Muscle memory: `F3` must not change its meaning because a technology was researched.

**Rationale for D14:** Mods cannot move the engine-drawn quickbar or shortcut bar, and there is no anchor between them, so the bar cannot sit *between* them. Directly above the quickbar is the closest stable place. The vanilla `quickbar_holder_flow` style is 468 × 96 px, which matches the measured quickbar; the bar uses that width and a default bottom offset of 96 px.

**Rationale for D10:** `pipette()` reproduces vanilla behavior (pick from inventory, ghost fallback, return the previous cursor content, hand location, quality). The manual `clear_cursor` + `transfer_stack` approach fails with a full inventory and moves only one stack.

---

## 3. Layout overview

```
                ┌──────────────────────────────────────────────┐
                │ [1]▣ [2]▣ [3]▣ [4]▣ [5]▣ [6]▣ [7]▣ [8]▣ [9]▣ [0]▣  ⠿ │  ← (B) Item row
                │ [1]▣ [2]▣ [3]▣ [4]▣ [5]▣ [6]▣ [7]▣ [8]▣ [9]▣ [0]▣  ↺ │  ← (A) Category row
                └──────────────────────────────────────────────┘
                ┌──────────────────────────────────────────────┐┌──────────────────────┐
                │               Vanilla quickbar               ││  Vanilla shortcut bar │
                └──────────────────────────────────────────────┘└──────────────────────┘
                                                                         ← bottom of screen
```

| ID | Component | Purpose |
|---|---|---|
| A | Category row (bottom) | Select a category (`Alt+1–0`) |
| B | Item row (top) | Select a building in the active category (`Alt+1–0` with focus, or `F1–F10`) |
| D | Root frame | Positioning, background, drag handle (⠿) |
| E | Reset button ↺ | Resets a dragged position; the tooltip points to the per-player mod settings (scripts cannot open the settings dialog) |

Reading order bottom-up follows the key order: first the category (close to the quickbar), then the building above it.

---

## 4. Components

### 4.1 Root frame (D)

| Property | Value |
|---|---|
| Parent | `player.gui.screen` |
| Type | `frame`, direction `vertical` |
| Style | `ebb_root_frame`, based on vanilla `slot_window_frame` (the quickbar frame); slot rows use `slot_button_deep_frame` |
| Size | 468 px wide (= vanilla quickbar), 92 px high with both rows, 48 px in compact mode with the item row folded |
| Position | centered, bottom edge directly on top of the vanilla quickbar (`bottom_offset` = 96) |
| Recalculated on | resolution change, UI scale change, **any height change** (compact mode) |
| Movable | drag handle (`empty-widget` with `drag_target`); position stored per player |

**Positioning strategy:**

1. If the player has dragged the menu, the stored `location` is used. The drag handle is the primary positioning tool.
2. Otherwise the menu is auto-placed with the formula below. `bottom_offset` is only the initial default.

```
x = (display_resolution.width  - frame_width  × display_scale) / 2
y =  display_resolution.height - (frame_height × display_scale) - bottom_offset × display_scale
```

- Width and height are calculated from the fixed slot count and style sizes, not read from the GUI (the API does not expose rendered sizes).
- `location` describes the **top-left** corner. Any height change must recalculate `y`, or the menu jumps.
- **Known limitation:** the API does not expose the vanilla quickbar position. The vanilla holder is at least 96 px high for one and two rows, so 96 px works for both.
- When the layout changes in a new mod version, dragged positions are reset once (`storage.layout_version`).

### 4.2 Category row (A)

**Structure (left to right):**

1. **10 category slots:** keys `Alt+1` … `Alt+0`
2. **↺ Reset position**

The item row has the **drag handle ⠿** in the same column.

**Category slot:**

```
┌──────┐
│1     │  ← key label: 14 px bold, white, black outline (font `ebb-key-font`)
│  ▣   │  ← icon (representative building of the category)
└──────┘     active category = toggled = true (vanilla highlight)
```

| Property | Value |
|---|---|
| Element | `sprite-button`, style `slot_button` |
| Size | 40×40 px (vanilla slot size) |
| Icon | configured representative building, e.g. transport belt for *Transport* |
| Tooltip | category name + key, e.g. "Transport [Alt+1]" |

| State | Implementation |
|---|---|
| Active | `toggled = true` |
| Inactive | `toggled = false` |
| Empty (nothing researched) | `enabled = false` (no click needed) |
| Hover | vanilla hover |

### 4.3 Item row (B)

Always **10 slots**. Unused slots are rendered as empty placeholders to keep the width stable.

**Item slot:**

```
┌──────┐
│1     │  ← key label (same font as the category row)
│  ▣   │  ← item icon
│   128│  ← count (number property)
└──────┘
```

| Property | Value |
|---|---|
| Element | `sprite-button`, `sprite = "item/<name>"` |
| Size | 40×40 px |
| Count | `number` = main inventory **plus cursor stack**, so the number does not drop to 0 when the item is picked up |
| Tooltip | `elem_tooltip = { type = "item", name = … }` (vanilla item tooltip) |

Item slots are **never** set to `enabled = false`, because disabled buttons raise no click events and the ghost click (D4) would not work. All states are styles:

| State | Style | Click behavior |
|---|---|---|
| Available (count > 0) | `slot_button` | Item into cursor |
| Not in inventory | custom style `ebb_slot_missing` (dimmed) | Ghost into cursor (D4) |
| Craftable | grey icon | `Shift+Click` queues crafting |
| Not buildable on current surface | `red_slot_button` | Blocked; tooltip explains why |
| In cursor | `yellow_slot_button` | See section 8 |
| Placeholder | custom style `ebb_slot_empty` | None |

Custom styles are defined in `data.lua` (`data.raw["gui-style"].default`) and inherit from `slot_button`.

---

## 5. Tier groups

Some building families have more tiers than fit into the 10-slot limit. These are combined into a **tier group** (marked ⟳):

- One slot represents the whole family, e.g. "Transport belt".
- Pressing the **same item key again** (or clicking the slot again) while a member is in the cursor switches to the next tier.
- The slot remembers the **last used tier** per player.
- Only researched tiers are part of the cycle.
- Tiers that are not in the inventory are **not** skipped while ghosts are enabled. With ghosts disabled, they are skipped.

| Tier group | Members |
|---|---|
| Transport belt ⟳ | `transport-belt`, `fast-transport-belt`, `express-transport-belt`, `turbo-transport-belt`* |
| Underground belt ⟳ | `underground-belt`, `fast-underground-belt`, `express-underground-belt`, `turbo-underground-belt`* |
| Splitter ⟳ | `splitter`, `fast-splitter`, `express-splitter`, `turbo-splitter`* |
| Chest ⟳ | `wooden-chest`, `iron-chest`, `steel-chest` |
| Mining drill ⟳ | `burner-mining-drill`, `electric-mining-drill`, `big-mining-drill`* |
| Furnace ⟳ | `stone-furnace`, `steel-furnace`, `electric-furnace` |
| Assembling machine ⟳ | `assembling-machine-1`, `assembling-machine-2`, `assembling-machine-3` |
| Lab ⟳ | `lab`, `biolab`* |
| Lightning ⟳ | `lightning-rod`*, `lightning-collector`* |

\* Space Age only

---

## 6. Categories

One page. Items marked * only appear with Space Age.

| Key | Category | Items | Slots |
|---|---|---|---|
| `Alt+1` | **Transport** | Transport belt ⟳, Underground belt ⟳, Splitter ⟳, `burner-inserter`, `inserter`, `long-handed-inserter`, `fast-inserter`, `bulk-inserter`, `stack-inserter`* | 9 |
| `Alt+2` | **Storage & Robots** | Chest ⟳, `active-provider-chest`, `passive-provider-chest`, `storage-chest`, `buffer-chest`, `requester-chest`, `roboport` | 7 |
| `Alt+3` | **Fluids & Chemistry** | `pipe`, `pipe-to-ground`, `pump`, `storage-tank`, `offshore-pump`, `oil-refinery`, `chemical-plant`, `cryogenic-plant`* | 8 |
| `Alt+4` | **Trains** | `rail`, `rail-ramp`*, `rail-support`*, `train-stop`, `rail-signal`, `rail-chain-signal`, `locomotive`, `cargo-wagon`, `fluid-wagon`, `artillery-wagon` | 10 |
| `Alt+5` | **Production** | Mining drill ⟳, `pumpjack`, Furnace ⟳, Assembling machine ⟳, Lab ⟳, `beacon`, `foundry`*, `electromagnetic-plant`*, `recycler`*, `biochamber`* | 10 |
| `Alt+6` | **Power** | `small-electric-pole`, `medium-electric-pole`, `big-electric-pole`, `substation`, `boiler`, `steam-engine`, `solar-panel`, `accumulator`, Lightning ⟳* | 9 |
| `Alt+7` | **Nuclear & Heat** | `centrifuge`, `nuclear-reactor`, `heat-exchanger`, `steam-turbine`, `heat-pipe`, `heating-tower`*, `fusion-reactor`*, `fusion-generator`* | 8 |
| `Alt+8` | **Defense** | `stone-wall`, `gate`, `gun-turret`, `laser-turret`, `flamethrower-turret`, `artillery-turret`, `land-mine`, `rocket-turret`*, `tesla-turret`*, `railgun-turret`* | 10 |
| `Alt+9` | **Circuits** | `arithmetic-combinator`, `decider-combinator`, `selector-combinator`, `constant-combinator`, `power-switch`, `programmable-speaker`, `display-panel`, `small-lamp`, `radar` | 9 |
| `Alt+0` | **Space & Planets** | `rocket-silo`, `cargo-landing-pad`*, `cargo-bay`*, `asteroid-collector`*, `thruster`*, `crusher`*, `agricultural-tower`*, `captive-biter-spawner`* | 8 |

**Moves compared to v0.1:**

- `radar` moved from Defense to Circuits (Defense would have 11 slots with Space Age; radar also carries circuit signals in 2.0).
- `rocket-silo` moved from Production to Space & Planets.
- `heating-tower` moved from Agriculture to Nuclear & Heat (it is a heat source).

### Category rules

- An item is shown only if **one of the recipes producing it** is enabled for the player's force (see section 8.2).
- A category with no researched items is greyed out.
- Items unknown to the current game (missing mods) are skipped silently. This also covers items whose availability without Space Age is uncertain.
- Each category has max. 10 slots; tier groups count as one slot.

---

## 7. Controls

`Alt+1–0` act on the row with the **focus**. Focused key hints are yellow, the others grey.

| Situation | `Alt+n` does |
|---|---|
| Bar closed, or focus on the categories | Select category n, open the bar, focus → buildings |
| Focus on the buildings | Building n into the cursor; focus stays on the buildings |
| Focus on the buildings, building n already in the cursor | Next tier (tier groups) or empty the cursor (single buildings) |

| Input | Action |
|---|---|
| Toggle key (`Alt+N` by default) | Open / close the bar; opening puts the focus on the categories |
| `F1–F10` | Building n of the active category, regardless of the focus; also with the bar closed. The focus goes back to the categories, so `Alt+n` selects categories in an "Alt for categories, F for buildings" workflow |
| Same `F<n>` again | Next tier / empty the cursor, as above |
| Back key (`Alt+Backspace` by default) | Focus on the buildings → focus to the categories; focus on the categories → close the bar (not in "always visible" mode) |
| Left click on category | Select category, focus → buildings |
| Left click on item | Item or ghost into cursor; again: next tier (see section 8) |
| `Shift+Click` on item | Queue crafting of 1 |
| `Shift+Right-click` on item | Queue crafting of 5 |

- There is **no timeout**: the focus only changes through the keys and clicks above.
- In compact mode the building row is shown while it has the focus.
- `F1–F10` use `consuming = "game-only"`, so vanilla debug functions on F keys (e.g. `F4`, `F5`) do not fire at the same time. `Alt+1–0` use `consuming = "none"`; vanilla has no `Alt+digit` bindings.
- `Alt+F1–F10` were considered and rejected: `Alt+F4` closes the game window on Windows and many Linux desktops.
- All keys are `custom-input` prototypes and can be rebound in the vanilla controls menu.
- The mouse wheel is not used (D7).

---

## 8. Cursor behavior

### 8.1 Selecting an item

When an item slot is triggered (key or click):

1. **Tier cycle:** if the slot is a tier group and a member of it is in the cursor (`cursor_stack` or `cursor_ghost`), switch to the next researched tier and store it in `tier_choice`.
2. **Toggle off:** if the slot is a single item that is already in the cursor, clear the cursor (`player.clear_cursor()`) and stop.
3. **Pick:** `player.pipette(item_name, quality, allow_ghost)` with `allow_ghost` = ghost setting (D4).
4. **Fallback:** if `pipette` returns `false` (not in inventory, ghosts disabled), show `player.create_local_flying_text{ text = …, create_at_cursor = true }` ("Not in inventory").
5. Store the item as `last_used`.
6. If "Close after placing" is enabled, close the menu on the next `on_built_entity` from this player.

> Verify the exact `pipette` signature (parameter names, accepted ID types, return value) against the current API docs before implementing.

### 8.2 Recipes and crafting

Recipe names do not have to match item names, and Space Age adds recycling recipes. The mod therefore builds a mapping once:

- `item → recipes` via `prototypes.get_recipe_filtered` with the filter `has-product-item`, excluding recycling recipes and recipes that are hidden.
- Cached per force in `storage.forces[force_index].available_items`, refreshed by the research events (section 12).
- "Craftable" = `player.get_craftable_count(recipe) > 0` for a recipe whose category the character can handcraft.
- `Shift+Click` → `player.begin_crafting{ recipe = …, count = 1 }` (`count = 5` with `Shift+Right-click`).

---

## 9. Visibility modes

| Mode | Behavior |
|---|---|
| **Toggle** (default) | Toggle key opens and closes the menu |
| **Always visible** | Menu stays open permanently |
| **Compact** | Only the category row is visible; the building row unfolds while it has the focus. The position is recalculated on every unfold and fold, so the bottom edge stays in place. |

**Setting "Close after placing":** off by default (useful for belts), can be enabled.

---

## 10. GUI element tree

```
screen
└─ frame  "ebb_root"                       (vertical, ebb_root_frame)
   ├─ flow  item row                       (horizontal)
   │  ├─ frame slot_button_deep_frame
   │  │  └─ sprite-button ×10              tags = { ebb = "item", index = n }
   │  │     └─ label (key)                 ignored_by_interaction
   │  └─ empty-widget                      drag handle, drag_target = root
   └─ flow  category row                   (horizontal)
      ├─ frame slot_button_deep_frame
      │  └─ sprite-button ×10              tags = { ebb = "category", index = n }
      │     └─ label (key)                 ignored_by_interaction
      └─ flow → sprite-button ↺            tags = { ebb = "reset" }
```

The GUI is built once per player. Switching categories only updates `sprite`, `number`, `tooltip`, `elem_tooltip`, `style` and `toggled`.

---

## 11. Player data

```lua
storage.layout_version = 2                -- bump to reset dragged positions after a layout change

storage.players[player_index] = {
  gui            = { root = …, item_row = …, items = { … }, categories = { … }, reset = … },
  open           = false,
  category       = 1,                     -- 1..10; the item row always shows a category
  focus          = "categories",          -- row Alt+1..0 acts on: "categories" | "items"
  location       = nil,                   -- nil = auto-placed; set by dragging
  height         = 92,                    -- last applied height, keeps the bottom edge in place
  tier_choice    = { belt = "fast-transport-belt", … },
  last_used      = "fast-inserter",
  close_on_build = false,                 -- armed after a pick when "Close after placing" is on
}
```

Availability is computed on demand for the 10 visible slots from `force.recipes`; there is no per-force cache.

Mode, ghost and offset are read from the per-player mod settings (`player.mod_settings`), not duplicated in `storage`.

---

## 12. Events and performance

| Event | Reaction |
|---|---|
| `on_init`, `on_player_created` | Init data, build GUI |
| `on_configuration_changed` | Rebuild GUI for all players, validate stored items, reset positions after a layout change |
| `on_runtime_mod_setting_changed` | Apply mode / offset; recalculate position |
| `on_research_finished`, `on_research_reversed`, `on_technology_effects_reset` | Update categories and visible slots of the force's players |
| `on_player_main_inventory_changed`, `on_player_cursor_stack_changed` | Update counts and "in cursor" highlight of the visible item bar |
| `on_player_changed_surface` | Refresh "not buildable on surface" states (`surface_conditions` of the entity vs. `surface.get_property`) |
| `on_player_display_resolution_changed`, `on_player_display_scale_changed` | Recalculate position (unless dragged) |
| `on_gui_location_changed` | Store dragged position |
| `on_gui_click` | Category / item / reset |
| `on_built_entity` | "Close after placing" |
| Custom input events | Hotkeys |

**Rules:**

- No work in `on_tick`.
- Cache GUI element references in `storage`; never rebuild the GUI just to switch categories.
- Only update the 10 visible slots.
- Check `element.valid` before using cached references.

---

## 13. Settings

| Setting | Type | Default |
|---|---|---|
| Visibility mode | per player | Toggle |
| Ghost when not in inventory | per player | On |
| Close after placing | per player | Off |
| Bottom offset (px) | per player | 96 = directly above the quickbar (initial placement only; dragging overrides it) |
| Reset position | ↺ button on the bar | – |

All keys (toggle, back, `Alt+1–0`, `F1–F10`) are rebound in the vanilla controls menu.

---

## 14. Out of scope for v1

- Vehicles (car, tank, spidertron)
- Tiles (concrete, landfill, space platform foundation) – they use `place_as_tile` and need separate handling
- Auto-generated categories from item subgroups
- Remote interface for other mods to register buildings
- Quality selection (prepared through `pipette`)
- Controller support
- Mouse wheel interaction

---

## 15. Open questions

1. Are `Alt+<n>` free of engine-level bindings and not grabbed by common desktop environments (some Linux window managers use `Alt+<n>`)? Needs an in-game check.
2. Is the vanilla quickbar exactly centered at every resolution and UI scale, so the bar lines up with it?

**Resolved:**

- Key labels render inside `sprite-button`s (confirmed in game, v0.1.0).
- Placement and default offset: measured in game, see D14.

- `cargo-landing-pad` is a base-game item, not Space Age only.
- `LuaPlayer::pipette(id, quality?, allow_ghost?)` exists in 2.1 and takes a **prototype object** (`prototypes.item[name]`), not a name. `pipette_entity` was removed in 2.1.
- Root frame style: vanilla `slot_window_frame`.

## 16. Changelog

### v0.4 → v0.5

| Topic | v0.4 | v0.5 |
|---|---|---|
| Building keys | `Shift+Alt+1–0` | `Alt+1–0` with focus on the buildings, or `F1–F10` |
| Focus | – | Moves category → buildings, back only with `Alt+Backspace` or closing; no timeout |
| Key hints | White | Yellow on the focused row, grey on the other |
| Back key | Folds (compact) or closes | Focus to the categories, then closes |

### v0.3 → v0.4

| Topic | v0.3 | v0.4 |
|---|---|---|
| Placement | Above the quickbar, 544 px wide, overlapping the shortcut bar | Directly above the quickbar, 468 px wide (D14) |
| Row order | Categories on top, items below | Items on top, categories below |
| Favorites | `Alt+V` and a ★ slot | Removed |
| Info line | Optional line above the bar | Removed (D15) |
| Key hints | 10 px | 14 px bold with outline |
| Default bottom offset | 104 px | 96 px |

### v0.1 → v0.2

| Topic | v0.1 | v0.2 |
|---|---|---|
| Hotkeys | `Alt+1–0` for both category and item, meaning depends on state | `Alt+1–0` categories, `Alt+Shift+1–0` items (D5) |
| Pages | Page 2 for Space Age, only reachable by mouse | One page, Space Age integrated (D6) |
| Favorites | Category key 0 | Own key `Alt+V` (D9) |
| Mouse wheel | Category switching, tier cycling | Removed (D7) |
| Back | `Esc` / right click | Own back key (D8) |
| Cursor | `clear_cursor` + `transfer_stack` | `player.pipette()` (D10) |
| Slot states | Tint, `enabled = false` | Styles; item slots always clickable |
| Active category | Custom accent bar | `toggled = true` |
| Recipes | Item name = recipe name assumed | Item → recipe mapping per force |
| Count | Main inventory | Main inventory + cursor stack |
| Info line | Appears on hover (frame height changes) | Fixed reserved height |
| Positioning | Offset formula | Drag handle first, offset as default; recalculated on height change |
| Tier groups | 5 | 9 (Chest, Mining drill, Lab, Lightning added) |
| Events | – | `on_technology_effects_reset`, `on_gui_hover/leave`, `on_gui_location_changed`, `on_runtime_mod_setting_changed`, `on_built_entity` added |
| Tier cycle skip | Open | Skip missing tiers only when ghosts are disabled |

---

## 17. Keyboard navigation and tier switching

Decided in v0.5:

- **Keyboard navigation:** moving focus as described in section 7, **without** an automatic return. Building keys additionally on `F1–F10`.
- **Tier switching:** same key again or click again (section 5). Not pursued for now: mouse wheel over a tier slot (needs an in-game test whether the custom input fires over a mod GUI and whether the map zooms at the same time), right-click for the previous tier, and a `2/4` tier indicator.
