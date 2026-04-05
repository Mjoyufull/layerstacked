#!/usr/bin/env lua
--[[
  Move focused window one layer: send_up_down.lua up | down
  Base-aware: on a normal (non-special) workspace, "up" sends to sp{base}_{stack[base] or 1}.
]]

local src = debug.getinfo(1, "S").source
local DIR = (src:sub(1, 1) == "@" and src:sub(2):match("(.+)/[^/]+$")) or "."
package.path = DIR .. "/?.lua;" .. package.path

local hypr = require("hypr")
local state = require("state")

local dir = arg[1]
if dir ~= "up" and dir ~= "down" then
  io.stderr:write("usage: send_up_down.lua up | down\n")
  os.exit(1)
end

local wsname = hypr.active_window_workspace_name()
local base, depth = hypr.parse_special_ws_name(wsname or "")

if not base then
  local b = hypr.resolve_base_workspace_id()
  if not b then
    os.exit(0)
  end
  if dir == "up" then
    local s = state.load()
    local d = s.stack[b]
    if not d or d < 1 then
      d = 1
    end
    hypr.dispatch("movetoworkspacesilent special:" .. hypr.special_short_name(b, d))
  end
  os.exit(0)
end

if dir == "up" then
  local short = hypr.special_short_name(base, depth + 1)
  hypr.dispatch("movetoworkspacesilent special:" .. short)
else
  if depth <= 1 then
    hypr.dispatch("movetoworkspace " .. tostring(base))
  else
    local short = hypr.special_short_name(base, depth - 1)
    hypr.dispatch("movetoworkspacesilent special:" .. short)
  end
end
