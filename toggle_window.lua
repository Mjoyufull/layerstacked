#!/usr/bin/env lua
--[[
  Per-window stash / restore (remembers exact special short name: sp4_2 or legacy sp4).
]]

local src = debug.getinfo(1, "S").source
local DIR = (src:sub(1, 1) == "@" and src:sub(2):match("(.+)/[^/]+$")) or "."
package.path = DIR .. "/?.lua;" .. package.path

local hypr = require("hypr")
local state = require("state")

local addr = hypr.active_window_address()
if not addr then
  os.exit(0)
end

local wsname = hypr.active_window_workspace_name()
local base = hypr.resolve_base_workspace_id()
if not base then
  os.exit(0)
end

local s = state.load()

local bspec, dspec = hypr.parse_special_ws_name(wsname or "")
if bspec then
  local short = assert(wsname:match("^special:(.+)$"))
  s.window_home[addr] = short
  state.save(s)
  hypr.dispatch("movetoworkspace " .. tostring(bspec))
  os.exit(0)
end

local home = s.window_home[addr]
if home then
  hypr.dispatch("movetoworkspace special:" .. home)
  s.window_home[addr] = nil
  state.save(s)
  os.exit(0)
end

local target_d = s.stack[base]
if not target_d or target_d < 1 then
  target_d = 1
end
local short = hypr.special_short_name(base, target_d)
hypr.dispatch("movetoworkspace special:" .. short)
state.save(s)
