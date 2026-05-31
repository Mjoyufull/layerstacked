#!/usr/bin/env lua
--[[
  Change view depth: navigate.lua up | down | deeper | shallower | <n>
  Uses `workspace special:…` / `workspace <id>` — NOT togglespecialworkspace (toggle closes when
  the target is already the active special, which breaks multi-layer navigation).
]]

local src = debug.getinfo(1, "S").source
local DIR = (src:sub(1, 1) == "@" and src:sub(2):match("(.+)/[^/]+$")) or "."
package.path = DIR .. "/?.lua;" .. package.path

local hypr = require("hypr")
local state = require("state")

local raw = arg[1]
if not raw then
  os.exit(1)
end
local cmd = raw
if raw == "deeper" then
  cmd = "up"
elseif raw == "shallower" then
  cmd = "down"
end

local base = hypr.resolve_view_base_workspace_id()
if not base then
  os.exit(0)
end

local s = state.load()
local depth_now = hypr.monitor_current_view_depth()

local function save_stack(d)
  if d and d >= 1 then
    s.stack[base] = d
  else
    s.stack[base] = nil
  end
  state.save(s)
end

local function go_layer(depth)
  hypr.workspace_to("special:" .. hypr.special_short_name(base, depth))
  save_stack(depth)
end

if cmd == "up" then
  local new_d = math.max(1, depth_now + 1)
  go_layer(new_d)
elseif cmd == "down" then
  if depth_now <= 0 then
    os.exit(0)
  end
  if depth_now <= 1 then
    hypr.workspace_to(tostring(base))
    save_stack(1)
  else
    go_layer(depth_now - 1)
  end
else
  local n = tonumber(cmd)
  if not n or n < 1 then
    os.exit(1)
  end
  go_layer(n)
end
