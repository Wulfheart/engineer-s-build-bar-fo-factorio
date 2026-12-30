-- Key bindings ---------------------------------------------------------------
-- All keys can be rebound in the controls menu.

local inputs = {}

-- 1..0 select a category and replace the vanilla quickbar keys: "game-only" blocks the vanilla
-- control on the same key. Consumption follows the binding, so rebinding these inputs (e.g. to
-- ALT + 1..0) gives the plain digits back to the quickbar.
local digit_keys = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" }
for i, key in ipairs(digit_keys) do
  inputs[#inputs + 1] = {
    name = "ebb-category-" .. i,
    key_sequence = key,
    order = string.format("d-%02d", i),
    consuming = "game-only",
  }
end

-- F1..F10 pick a building of the active category. Vanilla binds some F keys to debug functions (e.g. F4, F5),
-- so these inputs consume the key for the game; the debug functions can be rebound if needed.
for i = 1, 10 do
  inputs[#inputs + 1] = {
    name = "ebb-item-" .. i,
    key_sequence = "F" .. i,
    order = string.format("e-%02d", i),
    consuming = "game-only",
  }
end

for _, input in pairs(inputs) do
  input.type = "custom-input"
  input.consuming = input.consuming or "none"
  data:extend({ input })
end

-- Styles ---------------------------------------------------------------------

local styles = data.raw["gui-style"].default

styles.ebb_root_frame = {
  type = "frame_style",
  parent = "slot_window_frame",
  vertical_flow_style = { type = "vertical_flow_style", vertical_spacing = 4 },
}

-- Key hints in the slots: bold, white, with a dark outline so they stay readable on any icon.
data:extend({
  {
    type = "font",
    name = "ebb-key-font",
    from = "default-bold",
    size = 14,
    border = true,
    border_color = { 0, 0, 0 },
  },
})

styles.ebb_key_label = {
  type = "label_style",
  parent = "label",
  font = "ebb-key-font",
  -- White in every state: the vanilla label turns black while its slot is hovered
  -- (parent_hovered_font_color) and half transparent in disabled slots.
  font_color = { 1, 1, 1 },
  hovered_font_color = { 1, 1, 1 },
  parent_hovered_font_color = { 1, 1, 1 },
  clicked_font_color = { 1, 1, 1 },
  disabled_font_color = { 1, 1, 1 },
  game_controller_hovered_font_color = { 1, 1, 1 },
  left_padding = 3,
  top_padding = -1,
}

styles.ebb_drag_handle = {
  type = "empty_widget_style",
  parent = "draggable_space",
  height = 40,
  minimal_width = 24,
  horizontally_stretchable = "on",
}
