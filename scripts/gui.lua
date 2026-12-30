-- Building, layout and rendering of the bar. Holds no game logic; bar.lua decides what to show.
--
-- Layout (bottom of the screen, directly above the vanilla quickbar and exactly as wide):
--
--   ┌─────────────────────────────────────────────┐
--   │ [1][2][3][4][5][6][7][8][9][0]   ⠿ drag     │  item row (compact mode: only while it has the focus)
--   │ [1][2][3][4][5][6][7][8][9][0]   ↺ reset    │  category row
--   └─────────────────────────────────────────────┘
--   ┌─────────────────────────────────────────────┐
--   │              vanilla quickbar               │
--   └─────────────────────────────────────────────┘

local catalog = require("scripts.catalog")

local gui = {}

-- Unscaled sizes in pixels. The root frame gets an explicit size so its position can be computed.
local PAD = 4 -- slot_window_frame padding
local SPACING = 4 -- ebb_root_frame vertical spacing
local SLOT = 40
local GAP = 8
local SIDE = 52 -- column right of the slots: drag handle / reset button

-- Same width as the vanilla quickbar (quickbar_holder_flow.minimal_width in core/prototypes/style.lua).
gui.WIDTH = PAD * 2 + catalog.SLOTS * SLOT + GAP + SIDE

local KEY_LABELS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" }

-- Key hint colors: the focused row (where Alt+1..0 goes next) is bright, the other one dimmed.
local FOCUSED = { 1, 0.8, 0.35 }
local UNFOCUSED = { 0.6, 0.6, 0.6 }

--- Key hint in the top-left corner of a slot. Purely decorative, so a failure is ignored.
local function add_key_label(button, caption)
  local ok, label = pcall(button.add, { type = "label", style = "ebb_key_label", caption = caption, ignored_by_interaction = true })
  return ok and label or nil
end

local function add_slot_row(parent, kind)
  local row = parent.add({ type = "flow", direction = "horizontal" })
  row.style.horizontal_spacing = GAP
  row.style.vertical_align = "center"
  local frame = row.add({ type = "frame", direction = "horizontal", style = "slot_button_deep_frame" })
  local buttons, labels = {}, {}
  for i = 1, catalog.SLOTS do
    local button = frame.add({
      type = "sprite-button",
      style = "slot_button",
      mouse_button_filter = { "left", "right" },
      tags = { ebb = kind, index = i },
    })
    labels[i] = add_key_label(button, KEY_LABELS[i])
    buttons[i] = button
  end
  return row, buttons, labels
end

function gui.destroy(player)
  local existing = player.gui.screen.ebb_root
  if existing then existing.destroy() end
end

--- Builds the GUI once and returns the cached element references.
function gui.build(player)
  gui.destroy(player)
  local refs = {}

  local root = player.gui.screen.add({ type = "frame", name = "ebb_root", direction = "vertical", style = "ebb_root_frame" })
  refs.root = root

  refs.item_row, refs.items, refs.item_labels = add_slot_row(root, "item")
  local drag = refs.item_row.add({ type = "empty-widget", style = "ebb_drag_handle" })
  drag.drag_target = root
  drag.tooltip = { "ebb.drag-tooltip" }

  local category_row
  category_row, refs.categories, refs.category_labels = add_slot_row(root, "category")
  local side = category_row.add({ type = "flow", direction = "horizontal" })
  side.style.width = SIDE
  side.style.horizontal_align = "center"
  refs.reset = side.add({
    type = "sprite-button",
    style = "frame_action_button",
    sprite = "utility/reset_white",
    tooltip = { "ebb.reset-tooltip" },
    tags = { ebb = "reset" },
  })

  return refs
end

function gui.is_valid(refs)
  return refs and refs.root and refs.root.valid
end

function gui.height(show_items)
  local height = PAD * 2 + SLOT
  if show_items then height = height + SPACING + SLOT end
  return height
end

--- Applies visibility, size and position. `pdata.location` is the dragged position (top-left, pixels)
--- and is shifted so the bottom edge stays put when the height changes.
function gui.layout(player, pdata, view)
  local refs = pdata.gui
  local root = refs.root
  root.visible = view.visible
  refs.item_row.visible = view.show_items

  local height = gui.height(view.show_items)
  root.style.width = gui.WIDTH
  root.style.height = height

  local scale = player.display_scale
  if pdata.location then
    if pdata.height and pdata.height ~= height then
      pdata.location.y = pdata.location.y + math.floor((pdata.height - height) * scale)
    end
    root.location = pdata.location
  else
    local resolution = player.display_resolution
    root.location = {
      x = math.floor((resolution.width - gui.WIDTH * scale) / 2),
      y = math.floor(resolution.height - (height + view.bottom_offset) * scale),
    }
  end
  pdata.height = height
end

--- Colors the key hints so the player sees which row the next Alt+1..0 acts on.
function gui.render_focus(pdata, focus)
  local item_color = focus == "items" and FOCUSED or UNFOCUSED
  local category_color = focus == "items" and UNFOCUSED or FOCUSED
  for i = 1, catalog.SLOTS do
    local item_label, category_label = pdata.gui.item_labels[i], pdata.gui.category_labels[i]
    if item_label then item_label.style.font_color = item_color end
    if category_label then category_label.style.font_color = category_color end
  end
end

--- Category row: icons, active highlight, greyed-out categories.
function gui.render_categories(pdata, states)
  local resolved = catalog.get()
  for i = 1, catalog.SLOTS do
    local button = pdata.gui.categories[i]
    local category = resolved.categories[i]
    button.sprite = category.icon and ("item/" .. category.icon) or ""
    button.tooltip = { "ebb.category-tooltip", { "ebb-category." .. category.name }, { "ebb-key.category-" .. i } }
    button.enabled = states[i]
    button.toggled = pdata.category == i
  end
end

local function reset_slot(button)
  button.style = "slot_button"
  button.sprite = ""
  button.number = nil
  button.elem_tooltip = nil
  button.tooltip = nil
end

--- Item row. `views` comes from bar.lua: one table per slot, or nil for an empty slot.
function gui.render_items(pdata, views)
  for i = 1, catalog.SLOTS do
    local button = pdata.gui.items[i]
    local view = views[i]
    reset_slot(button)
    if not view then
      button.enabled = false
    elseif not view.unlocked then
      button.enabled = false
      button.tooltip = { "ebb.locked-tooltip", prototypes.item[view.item].localised_name }
    else
      button.enabled = true
      if view.in_cursor then
        button.style = "yellow_slot_button"
      elseif not view.buildable then
        button.style = "red_slot_button"
      end
      button.style.draw_grayscale_picture = view.count == 0
      button.sprite = "item/" .. view.item
      button.number = view.count > 0 and view.count or nil
      button.elem_tooltip = { type = "item", name = view.item }
    end
  end
end

return gui
