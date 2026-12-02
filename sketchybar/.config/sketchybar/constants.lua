local events <const> = {
  AEROSPACE_WORKSPACE_CHANGED = "aerospace_workspace_changed",
  SWAP_MENU_AND_SPACES = "swap_menu_and_spaces",
  SEND_MESSAGE = "send_message",
  HIDE_MESSAGE = "hide_message",
  MENUBAR_VISIBILITY = "menubar_visibility",
}

local items <const> = {
  SPACES = "workspaces",
  MESSAGE = "message",
  VOLUME = "widgets.volume",
  WIFI = "widgets.wifi",
  BATTERY = "widgets.battery",
  CALENDAR = "widgets.calendar",
  MENUBAR = "menubar",
}

local aerospace <const> = {
  LIST_ALL_WORKSPACES = "aerospace list-workspaces --all",
  GET_CURRENT_WORKSPACE = "aerospace list-workspaces --focused",
  LIST_VISIBLE_WORKSPACES = "aerospace list-workspaces --monitor all --visible --format '%{workspace}|%{monitor-name}'",
}

return {
  items = items,
  events = events,
  aerospace = aerospace,
}
