-- The macOS menu bar auto-hides and, since macOS 26, has no background: when it
-- slides down over the bar the two rows of text are drawn on top of each other.
-- menubar/menubar-watch reports the menu bar coming and going; the bar slides
-- up off the screen while the menu bar is down and comes back after it leaves.
-- Without the helper (scripts/build-swift-tools.sh) the bar simply stays put.
local constants = require("constants")
local settings = require("config.settings")

local WATCH <const> = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config"))
  .. "/sketchybar/menubar/menubar-watch"
local bar <const> = settings.dimens.graphics.bar

sbar.add("event", constants.events.MENUBAR_VISIBILITY)

local watcher = sbar.add("item", constants.items.MENUBAR .. ".watcher", {
  drawing = false,
  updates = true,
})

watcher:subscribe(constants.events.MENUBAR_VISIBILITY, function(env)
  local shown = env.VISIBLE == "on"
  -- Out fast (the menu bar is already on its way down), back at leisure.
  sbar.animate("tanh", shown and 6 or 15, function()
    sbar.bar({ y_offset = shown and -(bar.height + bar.offset) or bar.offset })
  end)
end)

-- One watcher per bar: a config reload replaces the old one. Detached, with its
-- output closed, so sbar.exec does not wait on a process that never exits.
sbar.exec("pkill -x menubar-watch; [ -x '" .. WATCH .. "' ] && '" .. WATCH .. "' >/dev/null 2>&1 &")
