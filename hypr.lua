--[[
  Hyprland 0.55+ helpers for layerstacked.
  External lua scripts — uses hyprctl dispatch with hl.dsp.* (Lua config manager).
]]

local M = {}

function M.sh_one(cmd)
	local h = io.popen(cmd .. " 2>/dev/null")
	if not h then
		return ""
	end
	local out = h:read("*l") or ""
	h:close()
	return (out:gsub("%s+$", ""))
end

function M.dispatch_lua(lua_code)
	os.execute("hyprctl dispatch " .. string.format("%q", lua_code))
end

--- @param ws number|string workspace id or selector (e.g. "special:sp4_1", "e+1")
function M.focus_workspace(ws)
	local lua
	if type(ws) == "number" then
		lua = string.format("hl.dsp.focus({ workspace = %d })", ws)
	elseif ws:match("^[%d%+%-~erms].") or ws:match("^%d+$") then
		-- numeric id or workspace selector (e+1, m+1, etc.)
		lua = string.format("hl.dsp.focus({ workspace = %q })", tostring(ws))
	else
		lua = string.format("hl.dsp.focus({ workspace = %q })", ws)
	end
	M.dispatch_lua(lua)
end

--- Back-compat alias used by navigate.lua / toggle_layer.lua
M.workspace_to = M.focus_workspace

--- @param ws number|string full or short special name, or numeric workspace id
--- @param opts? { silent?: boolean }
function M.move_window_to(ws, opts)
	opts = opts or {}
	local silent = opts.silent and ", silent = true" or ""
	local target = ws
	if type(ws) == "string" and ws:match("^sp%d") then
		target = "special:" .. ws
	end
	local lua
	if type(target) == "number" then
		lua = string.format("hl.dsp.window.move({ workspace = %d%s })", target, silent)
	elseif type(target) == "string" and target:match("^%d+$") then
		lua = string.format("hl.dsp.window.move({ workspace = %s%s })", target, silent)
	else
		lua = string.format("hl.dsp.window.move({ workspace = %q%s })", target, silent)
	end
	M.dispatch_lua(lua)
end

--- @param short_name string e.g. "sp4_2" (no special: prefix)
function M.toggle_special(short_name)
	M.dispatch_lua(string.format('hl.dsp.workspace.toggle_special(%q)', short_name))
end

function M.monitor_focused_workspace_id()
	local id = M.sh_one([[hyprctl monitors -j | jq -r '.[] | select(.focused==true) | .activeWorkspace.id']])
	return tonumber(id)
end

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

function M.monitor_visible_layer_workspace_name()
	return M.focused_monitor_special_workspace_name()
end

function M.visible_layer_workspace_name()
	local vis = M.monitor_visible_layer_workspace_name()
	if vis then
		return vis
	end
	local aw = M.active_window_workspace_name()
	if aw and M.parse_special_ws_name(aw) then
		return aw
	end
	return nil
end

function M.resolve_view_base_workspace_id()
	local vis = M.monitor_visible_layer_workspace_name()
	if vis then
		local b = M.parse_special_ws_name(vis)
		if b then
			return b
		end
	end
	return M.monitor_focused_workspace_id()
end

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

function M.monitor_current_view_depth()
	local vis = M.monitor_visible_layer_workspace_name()
	if not vis then
		return 0
	end
	local _, d = M.parse_special_ws_name(vis)
	if d then
		return d
	end
	return 0
end

function M.current_view_depth()
	return M.monitor_current_view_depth()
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

function M.legacy_short_name(base_id)
	return string.format("sp%d", base_id)
end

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
