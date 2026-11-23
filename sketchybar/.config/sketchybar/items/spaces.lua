local constants = require("constants")
local settings = require("config.settings")
local hover = require("util.hover")

local spaces = {}

local spaceHover = hover.group(
  { background = { height = settings.dimens.graphics.bar.height } },
  { background = { height = settings.dimens.graphics.background.height } }
)

local swapWatcher = sbar.add("item", {
  drawing = false,
  updates = true,
})

local currentWorkspaceWatcher = sbar.add("item", {
  drawing = false,
  updates = true,
})

-- Modify this file with Visual Studio Code - at least vim does have problems with the icons
-- copy "Icons" from the nerd fonts cheat sheet and replace icon and name accordingly below
-- https://www.nerdfonts.com/cheat-sheet
local spaceConfigs <const> = {
  ["1"] = { icon = "󱞁", name = "Notes" },
  ["2"] = { icon = "", name = "Terminal" },
  ["3"] = { icon = "󰖟", name = "Browser" },
  ["4"] = { icon = "4", name = "" },
  -- ["4"] = { icon = "󰖟", name = "Browser" },
  -- ["4"] = { icon = "", name = "AltBrowser" },
  -- ["5"] = { icon = "", name = "Remote" },
  -- ["6"] = { icon = "", name = "Database" },
  ["5"] = { icon = "5", name = "" },
  ["6"] = { icon = "6", name = "" },
  -- ["6"] = { icon = "󰊻", name = "Chat" },
  ["7"] = { icon = "", name = "Music" },
  ["8"] = { icon = "", name = "Chat" },
  ["9"] = { icon = "", name = "Mail" },
  -- ["8"] = { icon = "", name = "Music" },
  -- ["9"] = { icon = "󰌾", name = "Secrets" },
  -- ["10"] = { icon = "", name = "Meeting" },
  ["10"] = { icon = "󰊻", name = "Meeting" },
}

local extraItemName <const> = constants.items.SPACES .. ".ipad"
local extraItem = nil

-- Highlight states: focused workspace is filled white; the workspace showing on the
-- *other* monitor (built-in vs. any extra display) is filled purple; everything else is plain.
local function styleItem(item, state)
  local bg, fg = settings.colors.bg1, settings.colors.white
  if state == "focused" then
    bg, fg = settings.colors.white, settings.colors.bg1
  elseif state == "visible" then
    bg = settings.colors.bg2
  end
  item:set({
    icon = { color = fg },
    label = { color = fg },
    background = { color = bg },
  })
end

local function isBuiltIn(monitorName)
  return monitorName:lower():find("built%-in", 1, false) ~= nil
end

local function refreshWorkspaces()
  sbar.exec(constants.aerospace.GET_CURRENT_WORKSPACE, function(focusedOutput)
    local focused = focusedOutput:match("[^\r\n]+")
    sbar.exec(constants.aerospace.LIST_VISIBLE_WORKSPACES, function(visibleOutput)
      local visible = {}
      local extraWorkspace = nil
      for line in visibleOutput:gmatch("[^\r\n]+") do
        local workspace, monitor = line:match("^(.-)|(.*)$")
        if workspace then
          visible[workspace] = true
          if not isBuiltIn(monitor) then
            extraWorkspace = extraWorkspace or workspace
          end
        end
      end

      for sid, item in pairs(spaces) do
        local workspace = sid:sub(#constants.items.SPACES + 2)
        local state = (workspace == focused and "focused") or (visible[workspace] and "visible") or "idle"
        styleItem(item, state)
      end

      if extraItem ~= nil then
        if extraWorkspace then
          extraItem:set({
            drawing = true,
            label = { string = extraWorkspace },
            click_script = "aerospace workspace " .. extraWorkspace,
          })
          styleItem(extraItem, extraWorkspace == focused and "focused" or "visible")
        else
          extraItem:set({ drawing = false })
        end
      end
    end)
  end)
end

local function addWorkspaceItem(workspaceName)
  local spaceName = constants.items.SPACES .. "." .. workspaceName
  local spaceConfig = spaceConfigs[workspaceName] or { icon = workspaceName, name = "" }

  spaces[spaceName] = sbar.add("item", spaceName, {
    label = {
      width = 0,
      padding_left = 0,
      string = spaceConfig.name,
    },
    icon = {
      string = spaceConfig.icon or settings.icons.apps["default"], color = settings.colors.white,
    },
    background = {
      color = settings.colors.bg1,
    },
    click_script = "aerospace workspace " .. workspaceName,
  })

  spaceHover.add(spaces[spaceName])

  sbar.add("item", spaceName .. ".padding", {
    width = settings.dimens.padding.label
  })
end

local function createWorkspaces()
  sbar.exec(constants.aerospace.LIST_ALL_WORKSPACES, function(workspacesOutput)
    for workspaceName in workspacesOutput:gmatch("[^\r\n]+") do
      -- skip the throwaway workspaces aerospace creates on extra monitors (e.g. "11")
      if spaceConfigs[workspaceName] then
        addWorkspaceItem(workspaceName)
      end
    end

    -- One item for whatever workspace is showing on an extra display (iPad, monitor, TV),
    -- hidden when only the built-in display is connected. Deliberately generic: a monitor icon.
    extraItem = sbar.add("item", extraItemName, {
      drawing = false,
      icon = { string = "󰍹", color = settings.colors.white },
      label = { string = "", color = settings.colors.white, padding_left = 4 },
      background = { color = settings.colors.bg2 },
    })

    refreshWorkspaces()
  end)
end

swapWatcher:subscribe(constants.events.SWAP_MENU_AND_SPACES, function(env)
  local isShowingSpaces = env.isShowingMenu == "off" and true or false
  sbar.set("/" .. constants.items.SPACES .. "\\..*/", { drawing = isShowingSpaces })
end)

-- display_change covers the iPad connecting/disconnecting
currentWorkspaceWatcher:subscribe({ constants.events.AEROSPACE_WORKSPACE_CHANGED, "display_change" }, function()
  refreshWorkspaces()
end)

createWorkspaces()
