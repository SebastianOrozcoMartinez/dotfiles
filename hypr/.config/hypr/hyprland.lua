--  _   _                  _                 _
-- | | | |_   _ _ __  _ __| | __ _ _ __   __| |
-- | |_| | | | | '_ \| '__| |/ _` | '_ \ / _` |
-- |  _  | |_| | |_) | |  | | (_| | | | | (_| |
-- |_| |_|\__, | .__/|_|  |_|\__,_|_| |_|\__,_|
--        |___/|_|
-- .lua

require("modules.monitors")
require("modules.binds")
require("modules.rules")
require("modules.autostart")
require("modules.animations")
require("modules.gestures")

hl.config(require("modules.appearance"))
hl.config(require("modules.input"))

-- Cursor env vars
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_SIZE", "24")

-- GTK 4.24 binds ext-background-effect for every surface and sends an empty
-- blur region, which tells Hyprland not to blur those windows. Hide the
-- protocol from GTK so the compositor's blur (and the glass rules) applies.
hl.env("GDK_WAYLAND_DISABLE", "ext_background_effect_manager_v1", true)
