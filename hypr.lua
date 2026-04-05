--[[
  hyprctl + jq helpers for layerstacked.
  Depends: hyprctl, jq on PATH.
]]

local M = {}

--- Run shell pipeline, return first line trimmed.
function M.sh_one(cmd)
  local h = io.popen(cmd .. " 2>/dev/null")
  if not h then
    return ""
  end
  local out = h:read("*l") or ""
  h:close()
  return (out:gsub("%s+$", ""))
end

function M.dispatch(args)
  os.execute("hyprctl dispatch " .. args)
end

--- Switch view with the `workspace` dispatcher (not togglespecialworkspace).
--- Use `special:sp7_2` to open/swap to that layer; use `"7"` for numeric base workspace id (drops special with hide_special_on_workspace_change).
function M.workspace_to(arg)
  if not arg or arg == "" then
    return
  end
  os.execute("hyprctl dispatch workspace " .. arg)
end

function M.monitor_focused_workspace_id()
  local id = M.sh_one([[hyprctl monitors -j | jq -r '.[] | select(.focused==true) | .activeWorkspace.id']])
  return tonumber(id)
end

--- Hyprland sometimes reports `sp7_1` without the `special:` prefix in monitor JSON; normalize for parsing.
function M.normalize_special_workspace_name(name)
  if not name or name == "" or name == "null" then
    return nil
  end
  if name:match("^special:") then
    return name
  end
  if name:match("^sp%d") then
    return "special:" .. name
  end
  return name
end

--- Resolve workspace name from id (fallback when monitor leaves specialWorkspace.name empty).
function M.workspace_name_from_id(idn)
  if not idn or idn == 0 then
    return nil
  end
  local cmd = string.format(
    "hyprctl workspaces -j | jq -r --argjson id %d '.[] | select(.id == $id) | .name' 2>/dev/null",
    idn
  )
  local wn = M.sh_one(cmd)
  if wn == "" or wn == "null" then
    return nil
  end
  return wn
end

--- Parse special:sp4_2 or special:sp4 → base_id, depth (legacy spN counts as depth 1).
function M.parse_special_ws_name(name)
  name = M.normalize_special_workspace_name(name)
  if not name then
    return nil
  end
  local b, d = name:match("^special:sp(%d+)_(%d+)$")
  if b then
    return tonumber(b), tonumber(d)
  end
  b = name:match("^special:sp(%d+)$")
  if b then
    return tonumber(b), 1
  end
  return nil
end

--- Name of the special workspace currently shown on the focused monitor (truth for "what layer is visible").
--- Uses name, then specialWorkspace.id → workspaces list, and normalizes `sp7_1` → `special:sp7_1`.
function M.focused_monitor_special_workspace_name()
  local line = M.sh_one(
    [[hyprctl monitors -j | jq -r '.[] | select(.focused==true) | [(.specialWorkspace.name // ""), (.specialWorkspace.id // 0)] | @tsv']])
  if not line or line == "" then
    return nil
  end
  local raw_name, sid_s = line:match("^([^\t]*)\t(.-)$")
  raw_name = (raw_name or ""):gsub("%s+$", "")
  sid_s = (sid_s or "0"):gsub("%s+$", "")
  local norm = M.normalize_special_workspace_name((raw_name ~= "" and raw_name) or nil)
  if norm and M.parse_special_ws_name(norm) then
    return norm
  end
  local idn = tonumber(sid_s)
  if idn and idn ~= 0 then
    local wn = M.workspace_name_from_id(idn)
    norm = M.normalize_special_workspace_name(wn)
    if norm and M.parse_special_ws_name(norm) then
      return norm
    end
  end
  return nil
end

--- Prefer monitor's visible special; else activewindow if that window is on a special (rare fallback).
function M.visible_layer_workspace_name()
  local m = M.focused_monitor_special_workspace_name()
  if m then
    return m
  end
  local aw = M.active_window_workspace_name()
  if aw and M.parse_special_ws_name(aw) then
    return aw
  end
  return nil
end

--- Base workspace id for layer ops: visible special on monitor first, then active window, then monitor ws id.
function M.resolve_base_workspace_id()
  local vis = M.visible_layer_workspace_name()
  if vis then
    local b = M.parse_special_ws_name(vis)
    if b then
      return b
    end
  end
  local name = M.sh_one([[hyprctl activewindow -j | jq -r '.workspace.name // empty']])
  if name ~= "" and name ~= "null" then
    local base = M.parse_special_ws_name(name)
    if base then
      return base
    end
  end
  local wid = M.sh_one([[hyprctl activewindow -j | jq -r '.workspace.id // empty']])
  local n = tonumber(wid)
  if n then
    return n
  end
  return M.monitor_focused_workspace_id()
end

--- Current view depth: from focused monitor's visible special (not activewindow — fixes empty / fallthrough).
function M.current_view_depth()
  local vis = M.visible_layer_workspace_name()
  if not vis then
    return 0
  end
  local _, d = M.parse_special_ws_name(vis)
  if d then
    return d
  end
  return 0
end

function M.active_window_address()
  local addr = M.sh_one([[hyprctl activewindow -j | jq -r '.address // empty']])
  if addr == "" or addr == "null" then
    return nil
  end
  return addr
end

function M.active_window_workspace_name()
  local name = M.sh_one([[hyprctl activewindow -j | jq -r '.workspace.name // empty']])
  if name == "" or name == "null" then
    return nil
  end
  return name
end

function M.special_short_name(base_id, depth)
  return string.format("sp%d_%d", base_id, depth)
end

--- Short name for legacy single scratch sp{n} (depth 1, no underscore in name).
function M.legacy_short_name(base_id)
  return string.format("sp%d", base_id)
end

--- Short name to pass to togglespecialworkspace for the focused special workspace (legacy sp4 vs sp4_1).
function M.toggle_short_from_workspace_name(wsname)
  if not wsname then
    return nil
  end
  local legacy = wsname:match("^special:sp(%d+)$")
  if legacy then
    return "sp" .. legacy
  end
  local b, d = M.parse_special_ws_name(wsname)
  if b and d then
    return M.special_short_name(b, d)
  end
  return nil
end

return M
