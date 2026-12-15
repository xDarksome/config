local wezterm = require 'wezterm'

local config = {}
if wezterm.config_builder then
  config = wezterm.config_builder()
end

config.window_close_confirmation = 'NeverPrompt'

-- Look matched to cosmic-term's settings
-- (nixos/cosmic/config/com.system76.CosmicTerm/v1).

-- cosmic-term's own "Github Dark" (color_schemes_dark), not WezTerm's built-in
-- scheme of the same name, which differs.
config.color_schemes = {
  ['Github Dark (cosmic-term)'] = {
    foreground = '#8b949e',
    background = '#101216',
    cursor_bg = '#c9d1d9',
    cursor_border = '#c9d1d9',
    cursor_fg = '#101216',
    selection_bg = '#c9d1d9',
    selection_fg = '#101216',
    ansi = { '#000000', '#f78166', '#56d364', '#e3b341', '#6ca4f8', '#db61a2', '#2b7489', '#ffffff' },
    brights = { '#4d4d4d', '#f78166', '#56d364', '#e3b341', '#6ca4f8', '#db61a2', '#2b7489', '#ffffff' },
  },
}
config.color_scheme = 'Github Dark (cosmic-term)'
-- use_bright_bold = false: bold text keeps its color.
config.bold_brightens_ansi_colors = false

-- Fira Mono 17, regular weight (400), bold at 700.
config.font = wezterm.font('Fira Mono', { weight = 'Regular' })
config.font_rules = {
  {
    intensity = 'Bold',
    font = wezterm.font('Fira Mono', { weight = 'Bold' }),
  },
}
config.font_size = 17.0

-- 80% opacity, no header bar.
config.window_background_opacity = 0.8
config.window_decorations = 'NONE'
config.window_padding = { left = 0, right = 0, top = 0, bottom = 0 }

config.use_fancy_tab_bar = false
config.enable_tab_bar = false

config.default_prog = { 'nu' }

config.enable_csi_u_key_encoding = true;

config.enable_wayland = true;

config.front_end="WebGpu"

config.check_for_updates = false

if wezterm.target_triple:find('darwin') then
  -- Started from AeroSpace, WezTerm doesn't have Nix on PATH; a login zsh
  -- (set up by nix-darwin) puts it there before starting Nushell.
  config.default_prog = { '/bin/zsh', '-l', '-c', 'exec nu' }
  -- Alt is Meta for the shell and Helix, as on Linux, not a key for
  -- typing accented characters.
  config.send_composed_key_when_left_alt_is_pressed = false
  config.send_composed_key_when_right_alt_is_pressed = false
  -- Still no title bar, but a frameless window ('NONE') counts as a dialog
  -- for AeroSpace, which then leaves it floating. Square corners, as on niri
  -- and to fit JankyBorders' square border. No shadow: macOS draws it, with
  -- a thin outline, in its rounded window shape, inside the square border of
  -- the focused window.
  config.window_decorations = 'RESIZE|MACOS_FORCE_SQUARE_CORNERS|MACOS_FORCE_DISABLE_SHADOW'
  -- Experiment: with WebGpu, square corners rendered zoomed in and blurry.
  config.front_end = 'OpenGL'
  -- Without a title bar the window has no close button, which is what
  -- AeroSpace's close presses, so on Win+B Karabiner sends Cmd+Shift+W to
  -- WezTerm instead (pro14.nix). One tab per window: this closes the window.
  config.keys = {
    { key = 'w', mods = 'SUPER|SHIFT', action = wezterm.action.CloseCurrentTab { confirm = false } },
  }
  -- Keep running after the last window closes. If WezTerm quits, macOS
  -- activates another app and AeroSpace follows it to its workspace,
  -- instead of staying on the now empty one.
  config.quit_when_all_windows_are_closed = false
end

return config
