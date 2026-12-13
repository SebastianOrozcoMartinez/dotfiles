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
-- require("modules.dynamic_cursors")

hl.config(require("modules.appearance"))
hl.config(require("modules.input"))

-- Cursor env vars
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("HYPRCURSOR_SIZE", "32")
hl.env("XCURSOR_SIZE", "32")

-- GTK 4.24 binds ext-background-effect for every surface and sends an empty
-- blur region, which tells Hyprland not to blur those windows. Hide the
-- protocol from GTK so the compositor's blur (and the glass rules) applies.
hl.env("GDK_WAYLAND_DISABLE", "ext_background_effect_manager_v1", true)

do
	local path = os.getenv("HOME") .. "/.config/hypr/modules/hyprmoncfg-monitors.lua"
	local file = io.open(path, "r")
	if file then
		file:close()
		dofile(path)
	end
end

require("hyprcaffeine-keybinds")

-- Added by hyprmoncfg: its generated monitor rules load last, so nothing before this can override the applied layout.
do
	local path = os.getenv("HOME") .. "/.config/hypr/hyprmoncfg-monitors.lua"
	local file = io.open(path, "r")
	if file then
		file:close()
		dofile(path)
	end
end
