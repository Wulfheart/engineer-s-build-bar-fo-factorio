-- Questions about a single item for a single player:
-- is it researched, how many are there, can it be crafted, can it be built here, is it in the cursor.

local availability = {}

--- item name -> array of recipe names producing it (recycling, hidden and parameter recipes excluded).
--- Derived from prototypes only, so it is safe to keep outside `storage`.
local recipes_by_item = {}

local function is_relevant_recipe(recipe)
  if recipe.hidden or recipe.parameter then return false end
  for _, category in pairs(recipe.categories) do
    if category == "recycling" then return false end
  end
  return true
end

function availability.recipes_for(item)
  local cached = recipes_by_item[item]
  if cached then return cached end
  cached = {}
  local found = prototypes.get_recipe_filtered({
    { filter = "has-product-item", elem_filters = { { filter = "name", name = item } } },
  })
  for name, recipe in pairs(found) do
    if is_relevant_recipe(recipe) then cached[#cached + 1] = name end
  end
  table.sort(cached)
  recipes_by_item[item] = cached
  return cached
end

--- Number of the item the player holds: main inventory plus cursor stack.
function availability.count(player, item)
  local count = 0
  local inventory = player.get_main_inventory()
  if inventory then count = inventory.get_item_count(item) end
  local cursor = player.cursor_stack
  if cursor and cursor.valid_for_read and cursor.name == item then
    count = count + cursor.count
  end
  return count
end

--- Researched (a producing recipe is enabled) or simply present in the inventory.
function availability.is_unlocked(player, item)
  local recipes = player.force.recipes
  for _, name in pairs(availability.recipes_for(item)) do
    local recipe = recipes[name]
    if recipe and recipe.enabled then return true end
  end
  return availability.count(player, item) > 0
end

--- Name of an enabled recipe the player can hand-craft right now, or nil.
function availability.craft_recipe(player, item)
  if not player.character then return nil end
  local recipes = player.force.recipes
  for _, name in pairs(availability.recipes_for(item)) do
    local recipe = recipes[name]
    if recipe and recipe.enabled and player.get_craftable_count(name) > 0 then
      return name
    end
  end
  return nil
end

--- false if the item's entity has surface conditions the player's current surface does not meet.
function availability.buildable_here(player, item)
  local prototype = prototypes.item[item]
  local entity = prototype and prototype.place_result
  local conditions = entity and entity.surface_conditions
  if not conditions then return true end
  local surface = player.surface
  for _, condition in pairs(conditions) do
    local value = surface.get_property(condition.property)
    if (condition.min and value < condition.min) or (condition.max and value > condition.max) then
      return false
    end
  end
  return true
end

--- Name of the item currently held, either as a real stack or as a ghost.
function availability.cursor_item(player)
  local cursor = player.cursor_stack
  if cursor and cursor.valid_for_read then return cursor.name end
  local ghost = player.cursor_ghost
  if ghost then
    local name = ghost.name
    if type(name) ~= "string" then name = name.name end
    return name
  end
  return nil
end

return availability
