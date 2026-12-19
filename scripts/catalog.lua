-- Static definition of categories and tier groups.
-- Items unknown to the running game (e.g. Space Age items without the expansion) are dropped
-- when the catalog is resolved, so this list can safely name items from optional mods.

local catalog = {}

catalog.SLOTS = 10
catalog.FAVORITES = 11 -- category index used for the favorites slot

--- Tier groups: one slot that cycles through all researched members.
catalog.groups = {
  belt = { "transport-belt", "fast-transport-belt", "express-transport-belt", "turbo-transport-belt" },
  underground = { "underground-belt", "fast-underground-belt", "express-underground-belt", "turbo-underground-belt" },
  splitter = { "splitter", "fast-splitter", "express-splitter", "turbo-splitter" },
  chest = { "wooden-chest", "iron-chest", "steel-chest" },
  drill = { "burner-mining-drill", "electric-mining-drill", "big-mining-drill" },
  furnace = { "stone-furnace", "steel-furnace", "electric-furnace" },
  assembler = { "assembling-machine-1", "assembling-machine-2", "assembling-machine-3" },
  lab = { "lab", "biolab" },
  lightning = { "lightning-rod", "lightning-collector" },
}

local function g(name) return { group = name } end

--- Categories in key order (Alt+1 … Alt+0).
catalog.categories = {
  {
    name = "transport",
    icon = "transport-belt",
    entries = { g("belt"), g("underground"), g("splitter"), "burner-inserter", "inserter",
      "long-handed-inserter", "fast-inserter", "bulk-inserter", "stack-inserter" },
  },
  {
    name = "storage",
    icon = "steel-chest",
    entries = { g("chest"), "active-provider-chest", "passive-provider-chest", "storage-chest",
      "buffer-chest", "requester-chest", "roboport" },
  },
  {
    name = "fluids",
    icon = "pipe",
    entries = { "pipe", "pipe-to-ground", "pump", "storage-tank", "offshore-pump", "oil-refinery",
      "chemical-plant", "cryogenic-plant" },
  },
  {
    name = "trains",
    icon = "locomotive",
    entries = { "rail", "rail-ramp", "rail-support", "train-stop", "rail-signal", "rail-chain-signal",
      "locomotive", "cargo-wagon", "fluid-wagon", "artillery-wagon" },
  },
  {
    name = "production",
    icon = "assembling-machine-2",
    entries = { g("drill"), "pumpjack", g("furnace"), g("assembler"), g("lab"), "beacon", "foundry",
      "electromagnetic-plant", "recycler", "biochamber" },
  },
  {
    name = "power",
    icon = "small-electric-pole",
    entries = { "small-electric-pole", "medium-electric-pole", "big-electric-pole", "substation", "boiler",
      "steam-engine", "solar-panel", "accumulator", g("lightning") },
  },
  {
    name = "nuclear",
    icon = "nuclear-reactor",
    entries = { "centrifuge", "nuclear-reactor", "heat-exchanger", "steam-turbine", "heat-pipe",
      "heating-tower", "fusion-reactor", "fusion-generator" },
  },
  {
    name = "defense",
    icon = "gun-turret",
    entries = { "stone-wall", "gate", "gun-turret", "laser-turret", "flamethrower-turret",
      "artillery-turret", "land-mine", "rocket-turret", "tesla-turret", "railgun-turret" },
  },
  {
    name = "circuits",
    icon = "decider-combinator",
    entries = { "arithmetic-combinator", "decider-combinator", "selector-combinator", "constant-combinator",
      "power-switch", "programmable-speaker", "display-panel", "small-lamp", "radar" },
  },
  {
    name = "space",
    icon = "rocket-silo",
    entries = { "rocket-silo", "cargo-landing-pad", "cargo-bay", "asteroid-collector", "thruster", "crusher",
      "agricultural-tower", "captive-biter-spawner" },
  },
}

--- Reverse lookup: item name -> group key.
catalog.group_of = {}
for key, members in pairs(catalog.groups) do
  for _, item in pairs(members) do
    catalog.group_of[item] = key
  end
end

--- Resolved catalog for the running game: unknown items removed, slot positions fixed.
--- Not stored in `storage`; it is derived from prototypes and therefore deterministic.
local resolved

function catalog.get()
  if resolved then return resolved end
  resolved = { groups = {}, categories = {} }

  for key, members in pairs(catalog.groups) do
    local existing = {}
    for _, item in pairs(members) do
      if prototypes.item[item] then existing[#existing + 1] = item end
    end
    if #existing > 0 then resolved.groups[key] = existing end
  end

  for index, category in ipairs(catalog.categories) do
    local entries = {}
    for _, entry in ipairs(category.entries) do
      if type(entry) == "table" then
        if resolved.groups[entry.group] then
          entries[#entries + 1] = { group = entry.group }
        end
      elseif prototypes.item[entry] then
        entries[#entries + 1] = { item = entry }
      end
      if #entries == catalog.SLOTS then break end
    end
    local icon = category.icon
    if not prototypes.item[icon] then
      icon = entries[1] and (entries[1].item or resolved.groups[entries[1].group][1])
    end
    resolved.categories[index] = { name = category.name, icon = icon, entries = entries }
  end

  return resolved
end

return catalog
