--[[
  Persisted state: ~/.local/state/hypr_layerstack/state.lua
  Only this module reads/writes the file (atomic replace).
]]

local M = {}

local function state_path()
  local root = os.getenv("XDG_STATE_HOME")
  if not root or root == "" then
    root = (os.getenv("HOME") or "") .. "/.local/state"
  end
  return root .. "/hypr_layerstack/state.lua"
end

M.path = state_path()

function M.load()
  local f = io.open(M.path, "r")
  if not f then
    return { stack = {}, window_home = {} }
  end
  local body = f:read("*a")
  f:close()
  local chunk, err = load(body, "@" .. M.path, "t", {})
  if not chunk then
    return { stack = {}, window_home = {} }
  end
  local ok, data = pcall(chunk)
  if not ok or type(data) ~= "table" then
    return { stack = {}, window_home = {} }
  end
  data.stack = type(data.stack) == "table" and data.stack or {}
  data.window_home = type(data.window_home) == "table" and data.window_home or {}
  return data
end

function M.save(data)
  local dir = M.path:match("(.+)/[^/]+$")
  if dir then
    os.execute("mkdir -p '" .. dir:gsub("'", "'\\''") .. "'")
  end
  local tmp = M.path .. ".tmp"
  local f = io.open(tmp, "w")
  if not f then
    return false
  end
  f:write("return {\n  stack = {\n")
  for k, v in pairs(data.stack) do
    if type(k) == "number" and type(v) == "number" then
      f:write(string.format("    [%d] = %d,\n", k, v))
    end
  end
  f:write("  },\n  window_home = {\n")
  for k, v in pairs(data.window_home) do
    if type(k) == "string" and type(v) == "string" then
      f:write(string.format("    [%q] = %q,\n", k, v))
    end
  end
  f:write("  },\n}\n")
  f:close()
  os.rename(tmp, M.path)
  return true
end

return M
