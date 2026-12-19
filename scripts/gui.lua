-- Building, layout and rendering of the bar. Holds no game logic; bar.lua decides what to show.

local catalog = require("scripts.catalog")

local gui = {}

-- Unscaled sizes in pixels. The root frame gets an explicit size so its position can be computed.
local PAD = 4 -- slot_window_frame padding
local SPACING = 4 -- ebb_root_frame vertical spacing
local SLOT = 40
local GAP = 8
local INFO_HEIGHT = 20
local RESET_SIZE = 24
local DRAG_WIDTH = 48

gui.WIDTH = PAD * 2 + catalog.SLOTS * SLOT + GAP + SLOT + GAP + DRAG_WIDTH + GAP + RESET_SIZE

local KEY_LABELS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" }

--- Small key hint in the top-left corner of a slot. Purely decorative, so a failure is ignored.
local function add_key_label(button, caption)
  pcall(button.add, { type = "label", style = "ebb_key_label", caption = caption, ignored_by_interaction = true })
end

function gui.destroy(player)
  local existing = player.gui.screen.ebb_root
  if existing then existing.destroy() end
end

--- Builds the GUI once and returns the cached element references.
function gui.build(player)
  gui.destroy(player)
  local refs = { categories = {}, items = {} }

  local root = player.gui.screen.add({ type = "frame", name = "ebb_root", direction = "vertical", style = "ebb_root_frame" })
  refs.root = root

  refs.info = root.add({ type = "label", style = "ebb_info_label" })

  local category_row = root.add({ type = "flow", direction = "horizontal" })
  category_row.style.horizontal_spacing = GAP
  category_row.style.vertical_align = "center"

  local category_frame = category_row.add({ type = "frame", direction = "horizontal", style = "slot_button_deep_frame" })
  for i = 1, catalog.SLOTS do
    local button = category_frame.add({
      type = "sprite-button",
      style = "slot_button",
      tags = { ebb = "category", index = i },
    })
    add_key_label(button, KEY_LABELS[i])
    refs.categories[i] = button
  end

  local favorites_frame = category_row.add({ type = "frame", direction = "horizontal", style = "slot_button_deep_frame" })
  refs.categories[catalog.FAVORITES] = favorites_frame.add({
    type = "sprite-button",
    style = "slot_button",
    sprite = "virtual-signal/signal-star",
    tooltip = { "ebb.favorites-tooltip" },
    tags = { ebb = "category", index = catalog.FAVORITES },
  })

  local drag = category_row.add({ type = "empty-widget", style = "ebb_drag_handle" })
  drag.drag_target = root
  drag.tooltip = { "ebb.drag-tooltip" }

  refs.reset = category_row.add({
    type = "sprite-button",
    style = "frame_action_button",
    sprite = "utility/reset_white",
    tooltip = { "ebb.reset-tooltip" },
    tags = { ebb = "reset" },
  })

  refs.item_frame = root.add({ type = "frame", direction = "horizontal", style = "slot_button_deep_frame" })
  for i = 1, catalog.SLOTS do
    local button = refs.item_frame.add({
      type = "sprite-button",
      style = "slot_button",
      raise_hover_events = true,
      mouse_button_filter = { "left", "right" },
      tags = { ebb = "item", index = i },
    })
    add_key_label(button, KEY_LABELS[i])
    refs.items[i] = button
  end

  return refs
end

function gui.is_valid(refs)
  return refs and refs.root and refs.root.valid
end

--- Height of the root frame for the given visibility of info line and item row.
function gui.height(show_info, show_items)
  local height = PAD * 2 + SLOT
  if show_info then height = height + INFO_HEIGHT + SPACING end
  if show_items then height = height + SPACING + SLOT end
  return height
end

--- Applies visibility, size and position. `pdata.location` is the dragged position (top-left, pixels)
--- and is shifted so the bottom edge stays put when the height changes.
function gui.layout(player, pdata, view)
  local refs = pdata.gui
  local root = refs.root
  root.visible = view.visible
  refs.info.visible = view.show_info
  refs.item_frame.visible = view.show_items

  local height = gui.height(view.show_info, view.show_items)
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

--- Category bar: icons, active highlight, greyed-out categories.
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
  pdata.gui.categories[catalog.FAVORITES].toggled = pdata.category == catalog.FAVORITES
end

local function reset_slot(button)
  button.style = "slot_button"
  button.sprite = ""
  button.number = nil
  button.elem_tooltip = nil
  button.tooltip = nil
end

--- Item bar. `views` comes from bar.lua: one table per slot, or nil for an empty slot.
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
      button.tooltip = view.hint
    end
  end
end

function gui.render_info(pdata, caption)
  pdata.gui.info.caption = caption or ""
end

return gui
