#!/usr/bin/env lua
--[[
  Move focused window to layer n: send_to_layer.lua <n>
  FOLLOW_AFTER_SEND = true → togglespecialworkspace that layer after move (see your view).
]]

local FOLLOW_AFTER_SEND = false

local src = debug.getinfo(1, "S").source
local DIR = (src:sub(1, 1) == "@" and src:sub(2):match("(.+)/[^/]+$")) or "."
package.path = DIR .. "/?.lua;" .. package.path

local hypr = require("hypr")
local state = require("state")

local n = tonumber(arg[1])
if not n or n < 1 then
  io.stderr:write("usage: send_to_layer.lua <layer_number>\n")
  os.exit(1)
end

local base = hypr.resolve_base_workspace_id()
if not base then
  os.exit(0)
end

local short = hypr.special_short_name(base, n)
hypr.dispatch("movetoworkspacesilent special:" .. short)

if FOLLOW_AFTER_SEND then
  hypr.dispatch("togglespecialworkspace " .. short)
end

local s = state.load()
s.stack[base] = n
state.save(s)
