#!/usr/bin/env lua
--[[
  View-only toggle: if a layer special is visible → workspace <base> (drop overlay);
  else → workspace special:sp{base}_{stack[base] or 1}.
  Uses `workspace` like navigate.lua — not togglespecialworkspace (same toggle bug on re-dispatch).
]]

local src = debug.getinfo(1, "S").source
local DIR = (src:sub(1, 1) == "@" and src:sub(2):match("(.+)/[^/]+$")) or "."
package.path = DIR .. "/?.lua;" .. package.path

local hypr = require("hypr")
local state = require("state")

local wsname = hypr.visible_layer_workspace_name() or hypr.active_window_workspace_name()
local s = state.load()

local b, depth = hypr.parse_special_ws_name(wsname or "")
if b and depth and wsname then
  hypr.workspace_to(tostring(b))
  if depth and depth >= 1 then
    s.stack[b] = depth
  end
  state.save(s)
  os.exit(0)
end

local base = hypr.resolve_base_workspace_id()
if not base then
  os.exit(0)
end

local d = s.stack[base]
if not d or d < 1 then
  d = 1
end
hypr.workspace_to("special:" .. hypr.special_short_name(base, d))
s.stack[base] = d
state.save(s)
