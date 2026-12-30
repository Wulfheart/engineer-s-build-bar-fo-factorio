-- Per-player state and everything the player can do with the bar.

local catalog = require("scripts.catalog")
local availability = require("scripts.availability")
local gui = require("scripts.gui")

local bar = {}

local function defaults()
  return {
    open = false,
    category = 1, -- 1..10; the item row always shows a category
    focus = "categories", -- row that Alt+1..0 acts on: "categories" or "items"
    location = nil, -- dragged position; nil = auto-placed
    height = nil, -- last applied root height, used to keep the bottom edge in place
    tier_choice = {}, -- group key -> item name
    last_used = nil,
    close_on_build = false,
  }
end

local function setting(player, name)
  return player.mod_settings[name].value
end

-- State -------------------------------------------------------------------------------------------

-- Bump when the default layout changes, so dragged positions from an older layout are reset.
local LAYOUT_VERSION = 2

function bar.init_storage()
  storage.players = storage.players or {}
end

function bar.migrate_layout()
  if storage.layout_version == LAYOUT_VERSION then return end
  for _, pdata in pairs(storage.players) do pdata.location = nil end
  storage.layout_version = LAYOUT_VERSION
end

--- Fills in fields added in later versions and drops items that no longer exist.
local function sanitize(pdata)
  for key, value in pairs(defaults()) do
    if pdata[key] == nil then pdata[key] = value end
  end
  pdata.favorites = nil
  pdata.hovered = nil
  pdata.unfolded = nil
  if pdata.focus ~= "items" then pdata.focus = "categories" end
  for group, item in pairs(pdata.tier_choice) do
    if not prototypes.item[item] or catalog.group_of[item] ~= group then pdata.tier_choice[group] = nil end
  end
  if not catalog.categories[pdata.category] then pdata.category = 1 end
end

--- Returns the player's data, creating it and (re)building the GUI when needed.
function bar.get(player)
  local pdata = storage.players[player.index]
  if not pdata then
    pdata = defaults()
    storage.players[player.index] = pdata
  end
  if not gui.is_valid(pdata.gui) then
    pdata.gui = gui.build(player)
    pdata.height = nil
    bar.refresh(player, true)
  end
  return pdata
end

function bar.rebuild(player)
  local pdata = storage.players[player.index]
  if pdata then
    sanitize(pdata)
    pdata.gui = nil
  end
  bar.get(player)
end

function bar.remove(player_index)
  storage.players[player_index] = nil
end

-- Slots -------------------------------------------------------------------------------------------

--- Chosen tier of a group: the remembered one if still unlocked, else the highest unlocked member.
local function group_slot(player, pdata, key)
  local members = catalog.get().groups[key]
  local unlocked = {}
  for _, item in ipairs(members) do
    if availability.is_unlocked(player, item) then unlocked[#unlocked + 1] = item end
  end
  if #unlocked == 0 then
    return { group = key, item = members[1], unlocked = false, members = unlocked }
  end
  local chosen = unlocked[#unlocked]
  for _, item in ipairs(unlocked) do
    if item == pdata.tier_choice[key] then chosen = item end
  end
  return { group = key, item = chosen, unlocked = true, members = unlocked }
end

--- The up to 10 slots of the active category. Slot positions are fixed per game, so a key always
--- maps to the same building; locked buildings leave an empty slot instead of shifting the rest.
function bar.slots(player, pdata)
  local slots = {}
  local category = catalog.get().categories[pdata.category]
  for i, entry in ipairs(category.entries) do
    if entry.group then
      slots[i] = group_slot(player, pdata, entry.group)
    else
      slots[i] = { item = entry.item, unlocked = availability.is_unlocked(player, entry.item) }
    end
  end
  return slots
end

local function category_states(player)
  local states = {}
  local groups = catalog.get().groups
  for i, category in ipairs(catalog.get().categories) do
    states[i] = false
    for _, entry in ipairs(category.entries) do
      local items = entry.group and groups[entry.group] or { entry.item }
      for _, item in ipairs(items) do
        if availability.is_unlocked(player, item) then
          states[i] = true
          break
        end
      end
      if states[i] then break end
    end
  end
  return states
end

local function slot_view(player, slot, cursor_item)
  if not slot then return nil end
  local view = { item = slot.item, unlocked = slot.unlocked }
  if not slot.unlocked then return view end
  view.count = availability.count(player, slot.item)
  view.in_cursor = cursor_item == slot.item
  view.buildable = availability.buildable_here(player, slot.item)
  view.craftable = view.count == 0 and availability.craft_recipe(player, slot.item) ~= nil
  return view
end

-- Rendering ---------------------------------------------------------------------------------------

function bar.view(player, pdata)
  local mode = setting(player, "ebb-mode")
  return {
    visible = mode == "always" or pdata.open,
    show_items = mode ~= "compact" or pdata.focus == "items",
    focus = pdata.focus,
    bottom_offset = setting(player, "ebb-bottom-offset"),
  }
end

--- Updates layout and, when visible, the content. Category states are only recomputed on request
--- (research, opening, category switch), item slots on every call.
function bar.refresh(player, with_categories)
  local pdata = storage.players[player.index]
  if not pdata or not gui.is_valid(pdata.gui) then return end
  local view = bar.view(player, pdata)
  gui.layout(player, pdata, view)
  if not view.visible then return end

  gui.render_focus(pdata, view.focus)
  if with_categories then gui.render_categories(pdata, category_states(player)) end
  if not view.show_items then return end

  local cursor_item = availability.cursor_item(player)
  local slots = bar.slots(player, pdata)
  local views = {}
  for i = 1, catalog.SLOTS do
    views[i] = slot_view(player, slots[i], cursor_item)
  end
  gui.render_items(pdata, views)
end

function bar.refresh_force(force)
  for _, player in pairs(force.players) do
    if storage.players[player.index] then bar.refresh(player, true) end
  end
end

-- Actions -----------------------------------------------------------------------------------------

local function flying_text(player, text)
  player.create_local_flying_text({ text = text, create_at_cursor = true })
end

function bar.toggle(player)
  local pdata = bar.get(player)
  if setting(player, "ebb-mode") == "always" then return end
  pdata.open = not pdata.open
  pdata.focus = "categories"
  bar.refresh(player, true)
end

--- Back: focus from the item row to the category row; from there, close the bar.
function bar.back(player)
  local pdata = bar.get(player)
  if pdata.focus == "items" then
    pdata.focus = "categories"
  elseif setting(player, "ebb-mode") ~= "always" then
    pdata.open = false
  end
  bar.refresh(player, false)
end

function bar.select_category(player, index)
  local pdata = bar.get(player)
  pdata.category = index
  pdata.open = true
  pdata.focus = "items"
  bar.refresh(player, true)
end

local function is_visible(player, pdata)
  return pdata.open or setting(player, "ebb-mode") == "always"
end

--- Alt+1..0: acts on the focused row. With the bar closed it always starts with the category.
--- After a building was picked the focus stays on the item row, so the same key again cycles the tier.
function bar.press_number(player, index)
  local pdata = bar.get(player)
  if pdata.focus == "items" and is_visible(player, pdata) then
    bar.select_item(player, index)
  else
    bar.select_category(player, index)
  end
end

--- F1..F10: always a building of the active category. Hands the focus back to the category row,
--- so Alt+1..0 selects categories when buildings are picked with the F keys.
function bar.press_function_key(player, index)
  local pdata = bar.get(player)
  pdata.focus = "categories"
  bar.select_item(player, index)
end

--- Next unlocked tier after the one in the cursor. Without ghosts, tiers not in the inventory are skipped.
local function next_tier(player, slot, current)
  local members = slot.members
  local start = 1
  for i, item in ipairs(members) do
    if item == current then start = i end
  end
  local ghosts = setting(player, "ebb-ghosts")
  for step = 1, #members do
    local candidate = members[(start + step - 1) % #members + 1]
    if ghosts or availability.count(player, candidate) > 0 then return candidate end
  end
  return current
end

local function pick(player, pdata, slot)
  local current = availability.cursor_item(player)
  local item = slot.item

  if slot.group and current and catalog.group_of[current] == slot.group and #slot.members > 1 then
    item = next_tier(player, slot, current)
    pdata.tier_choice[slot.group] = item
  elseif current == item then
    player.clear_cursor()
    return
  end

  local prototype = prototypes.item[item]
  if not availability.buildable_here(player, item) then
    flying_text(player, { "ebb.not-buildable-here", prototype.localised_name })
    return
  end

  if slot.group then pdata.tier_choice[slot.group] = item end
  if player.pipette(prototype, nil, setting(player, "ebb-ghosts")) then
    pdata.last_used = item
    pdata.close_on_build = setting(player, "ebb-close-after-placing")
  else
    flying_text(player, { "ebb.not-in-inventory", prototype.localised_name })
  end
end

local function craft(player, item, count)
  local recipe = availability.craft_recipe(player, item)
  if not recipe then
    flying_text(player, { "ebb.cannot-craft", prototypes.item[item].localised_name })
    return
  end
  player.begin_crafting({ recipe = recipe, count = count })
end

--- options: { craft = count? }
function bar.select_item(player, index, options)
  local pdata = bar.get(player)
  options = options or {}
  local slot = bar.slots(player, pdata)[index]
  if not slot then
    bar.refresh(player, false)
    return
  end
  if not slot.unlocked then
    flying_text(player, { "ebb.locked", prototypes.item[slot.item].localised_name })
    bar.refresh(player, false)
    return
  end

  if options.craft then
    craft(player, slot.item, options.craft)
  else
    pick(player, pdata, slot)
  end
  bar.refresh(player, false)
end

function bar.reset_position(player)
  local pdata = bar.get(player)
  pdata.location = nil
  bar.refresh(player, false)
end

function bar.on_dragged(player, element)
  local pdata = storage.players[player.index]
  if not pdata or not gui.is_valid(pdata.gui) or element ~= pdata.gui.root then return end
  pdata.location = element.location
end

function bar.on_built(player)
  local pdata = storage.players[player.index]
  if not pdata or not pdata.close_on_build then return end
  pdata.close_on_build = false
  if setting(player, "ebb-mode") == "always" then return end
  pdata.open = false
  pdata.focus = "categories"
  bar.refresh(player, false)
end

return bar
