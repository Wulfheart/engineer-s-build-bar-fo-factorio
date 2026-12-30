data:extend({
  {
    type = "string-setting",
    name = "ebb-mode",
    setting_type = "runtime-per-user",
    default_value = "toggle",
    allowed_values = { "toggle", "always", "compact" },
    order = "a",
  },
  {
    type = "bool-setting",
    name = "ebb-ghosts",
    setting_type = "runtime-per-user",
    default_value = true,
    order = "b",
  },
  {
    type = "bool-setting",
    name = "ebb-close-after-placing",
    setting_type = "runtime-per-user",
    default_value = false,
    order = "c",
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
