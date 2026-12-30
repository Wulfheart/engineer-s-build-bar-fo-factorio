data:extend({
  {
    type = "bool-setting",
    name = "ebb-ghosts",
    setting_type = "runtime-per-user",
    default_value = true,
    order = "b",
  },
  {
    type = "int-setting",
    name = "ebb-bottom-offset",
    setting_type = "runtime-per-user",
    default_value = 96,
    minimum_value = 0,
    maximum_value = 2000,
    order = "e",
  },
})
