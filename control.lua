local catalog = require("scripts.catalog")
local bar = require("scripts.bar")

-- Lifecycle ---------------------------------------------------------------------------------------

script.on_init(function()
  bar.init_storage()
  for _, player in pairs(game.players) do bar.get(player) end
end)

script.on_configuration_changed(function()
  bar.init_storage()
  for _, player in pairs(game.players) do bar.rebuild(player) end
end)

script.on_event(defines.events.on_player_created, function(event)
  bar.get(game.get_player(event.player_index))
end)

script.on_event(defines.events.on_player_removed, function(event)
  bar.remove(event.player_index)
end)

-- Game state --------------------------------------------------------------------------------------

local function refresh_items(event)
  bar.refresh(game.get_player(event.player_index), false)
end

script.on_event(defines.events.on_player_main_inventory_changed, refresh_items)
script.on_event(defines.events.on_player_cursor_stack_changed, refresh_items)
script.on_event(defines.events.on_player_changed_surface, refresh_items)
script.on_event(defines.events.on_player_display_resolution_changed, refresh_items)
script.on_event(defines.events.on_player_display_scale_changed, refresh_items)

local function refresh_research(event)
  bar.refresh_force(event.research.force)
end

script.on_event(defines.events.on_research_finished, refresh_research)
script.on_event(defines.events.on_research_reversed, refresh_research)
script.on_event(defines.events.on_technology_effects_reset, function(event)
  bar.refresh_force(event.force)
end)

script.on_event(defines.events.on_runtime_mod_setting_changed, function(event)
  if not event.player_index or not event.setting:find("^ebb%-") then return end
  bar.refresh(game.get_player(event.player_index), true)
end)

script.on_event(defines.events.on_built_entity, function(event)
  bar.on_built(game.get_player(event.player_index))
end)

-- GUI ---------------------------------------------------------------------------------------------

script.on_event(defines.events.on_gui_click, function(event)
  local tags = event.element.tags
  if not tags or not tags.ebb then return end
  local player = game.get_player(event.player_index)
  local right = event.button == defines.mouse_button_type.right

  if tags.ebb == "category" then
    bar.select_category(player, tags.index)
  elseif tags.ebb == "item" then
    if event.shift then
      bar.select_item(player, tags.index, { craft = right and 5 or 1 })
    elseif event.control then
      bar.select_item(player, tags.index, { favorite = true })
    elseif right then
      bar.select_item(player, tags.index, { remove_favorite = true })
    else
      bar.select_item(player, tags.index)
    end
  elseif tags.ebb == "reset" then
    bar.reset_position(player)
  end
end)

script.on_event(defines.events.on_gui_hover, function(event)
  local tags = event.element.tags
  if tags and tags.ebb == "item" then bar.set_hovered(game.get_player(event.player_index), tags.index) end
end)

script.on_event(defines.events.on_gui_leave, function(event)
  local tags = event.element.tags
  if tags and tags.ebb == "item" then bar.set_hovered(game.get_player(event.player_index), nil) end
end)

script.on_event(defines.events.on_gui_location_changed, function(event)
  bar.on_dragged(game.get_player(event.player_index), event.element)
end)

-- Hotkeys -----------------------------------------------------------------------------------------

script.on_event("ebb-toggle", function(event)
  bar.toggle(game.get_player(event.player_index))
end)

script.on_event("ebb-back", function(event)
  bar.back(game.get_player(event.player_index))
end)

script.on_event("ebb-favorites", function(event)
  bar.select_category(game.get_player(event.player_index), catalog.FAVORITES)
end)

for i = 1, catalog.SLOTS do
  script.on_event("ebb-category-" .. i, function(event)
    bar.select_category(game.get_player(event.player_index), i)
  end)
  script.on_event("ebb-item-" .. i, function(event)
    bar.select_item(game.get_player(event.player_index), i)
  end)
end
