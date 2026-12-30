# Engineer's Build Bar – Concept

A DSP-style build menu for Factorio.

**Status:** v0.4 (implemented in mod version 0.2.0); section 17 is an open proposal
**Target:** Factorio 2.1, optional Space Age support

> **Changes in v0.4:** the bar sits directly above the vanilla quickbar and has exactly its width; the item row is on top, the category row below; favorites and the info line are removed; key hints use a larger outlined font. Details: [Changelog](#16-changelog).
>
> **Open:** keyboard navigation and tier switching are being redesigned, see [section 17](#17-proposal-keyboard-navigation-and-tier-switching).

---

## 1. Goal

A build menu inspired by *Dyson Sphere Program* that lets the player reach **any building with two key presses** (category → item), without opening the inventory.

### Design principles

- **Two keystrokes to any building:** first the category, then the item. This holds in every menu state.
- **No hidden modes:** a key always does the same thing, whatever the menu state.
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
| D5 | Key groups | `Alt+1–0` **always** selects a category, `Alt+Shift+1–0` **always** selects an item |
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

**Rationale for D5:** With one key group for both levels, the meaning of `Alt+n` would depend on the menu state. Either changing the category needs an extra "back" key press, or tier cycling ("same key again") becomes ambiguous. Two fixed key groups make every building reachable with exactly two key presses and avoid that ambiguity.

**Rationale for D6:** A second page has no keyboard path. Space Age buildings would need a mouse click or a third key press.

**Rationale for D7:** The API has no mouse-wheel event for GUI elements. A wheel `custom-input` cannot be consumed only while hovering the menu, so the map would zoom at the same time.

**Rationale for D8:** Esc can only be caught by setting `player.opened` to the menu. That conflicts with the "always visible" mode and can interfere with building. A dedicated key has no side effects.

**Rationale for D11:** Muscle memory: `Alt+Shift+3` must not change its meaning because a technology was researched.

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
| B | Item row (top) | Select a building in the active category (`Alt+Shift+1–0`) |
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

| Input | Action |
|---|---|
| Toggle key (`Alt+N` by default) | Open / close the menu |
| `Alt+1–0` | Select category (opens the menu if it is closed) |
| `Alt+Shift+1–0` | Select item in the active category → into cursor |
| `Alt+Shift+<n>` again, member of the tier group in cursor | Next tier |
| Back key (configurable, default `Alt+Backspace`) | Deselect category; if none is selected, close the menu |
| Left click on category | Select category |
| Left click on item | Item or ghost into cursor (see section 8) |
| `Shift+Click` on item | Queue crafting |
| `Shift+Right-click` on item | Queue crafting of 5 |

- `Alt+Shift+n` with no active category uses the **last active category** (initially category 1). Two key presses are therefore never required to be in a particular order after the first use.
- All keys are `custom-input` prototypes and can be rebound in the vanilla controls menu.
- The mouse wheel is not used (D7).
- Section 17 proposes a different scheme.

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
| **Compact** | Only the category bar is visible; the item bar unfolds after choosing a category. The position is recalculated on every unfold and fold, so the bottom edge stays in place. |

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
  unfolded       = false,                 -- compact mode: item row visible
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

All keys (toggle, back, categories, items) are rebound in the vanilla controls menu.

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

1. Are `Alt+<n>` and `Shift+Alt+<n>` free of engine-level bindings and not grabbed by common desktop environments (some Linux window managers use `Alt+<n>`)? Needs an in-game check.
2. Is the vanilla quickbar exactly centered at every resolution and UI scale, so the bar lines up with it?

**Resolved:**

- Key labels render inside `sprite-button`s (confirmed in game, v0.1.0).
- Placement and default offset: measured in game, see D14.

- `cargo-landing-pad` is a base-game item, not Space Age only.
- `LuaPlayer::pipette(id, quality?, allow_ghost?)` exists in 2.1 and takes a **prototype object** (`prototypes.item[name]`), not a name. `pipette_entity` was removed in 2.1.
- Root frame style: vanilla `slot_window_frame`.

## 16. Changelog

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

## 17. Proposal: keyboard navigation and tier switching

*Not decided yet. Nothing in this section is implemented.*

### 17.1 Problem

`Alt+n` for categories and `Shift+Alt+n` for buildings is unambiguous, but two different modifier combinations for two rows are hard to remember. Bare number keys (as in DSP) are not an option: a mod cannot consume a key only while the bar is open (D2), so `1–0` would stop working for the vanilla quickbar.

### 17.2 Keyboard navigation: one key group, the focus moves (recommended)

Only `Alt+1–0` is used. One row has the **focus**; `Alt+n` acts on that row. The focused row shows its key hints in bright yellow, the other row in grey, so it is always visible where the next number goes.

```
Alt+1 ─────────────▶ Alt+3 ─────────────▶ Alt+3 ──────────▶ (pause) ──▶ Alt+5 …
category "Transport"  "Splitter" in cursor  next splitter tier    focus back on categories
focus → item row      focus stays on items  focus stays on items
```

| Situation | `Alt+n` does |
|---|---|
| Focus on categories (bar closed or after a pause) | Select category n, open the bar, focus → item row |
| Focus on items | Put building n into the cursor; focus stays on the item row |
| Focus on items, same key as the building in the cursor | Next tier (tier groups) or empty the cursor (single buildings) |

The focus goes back to the category row:

- **automatically after a pause**: 2 s without bar input after a building was picked (setting, 0 = never). It never times out between category and building, so there is no hurry while searching;
- immediately with **`Alt+Backspace`**;
- immediately when the bar is closed (`Alt+N`).

That keeps the rhythm "Alt held down, tap category, tap building" and still allows tier cycling and picking a second building from the same category without re-selecting it.

`Shift+Alt+1–0` stays available as a direct building key for the active category (unbound by default, for players who prefer it).

Implementation notes: the timeout is checked with `game.tick` at the next key press; to recolor the hints when it expires, `script.on_nth_tick(30)` is registered only while a timeout is pending (re-registered in `on_load` from `storage`, so it is multiplayer-safe).

**Alternative B (no timer):** after a building is picked, the focus always returns to the categories. Every building costs exactly two presses, but cycling tiers needs another key (see 17.3).

### 17.3 Tier switching

| Input | Action | Status |
|---|---|---|
| Same `Alt+n` again (focus on items) | Next tier | Works with 17.2 |
| Click on the tier slot again | Next tier | Already implemented |
| **Right-click** on a tier slot | Previous tier | New; right-click is free since favorites were removed |
| **Mouse wheel** over a tier slot | Next / previous tier | Needs a test build, see below |

**Mouse wheel:** possible, but only as an experiment. GUI elements have no wheel event. The workaround is a `custom-input` on `mouse-wheel-up` / `mouse-wheel-down` that only acts while the mouse is over a tier slot (tracked with `on_gui_hover` / `on_gui_leave`). Two things can only be checked in the game:

1. whether the custom input fires at all while the mouse is over a mod GUI, and
2. whether the map zooms at the same time (the input cannot be consumed only over the bar).

`Alt+wheel` is not an option: Space Age uses it for quality cycling.

**Tier indicator:** a small label in the bottom-left corner of tier slots, e.g. `2/4`, shows which tier is selected and how many are researched.
