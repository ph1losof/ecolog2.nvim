---@class EcologVimEnv
---Sync environment variables to vim.env
local M = {}

local added_vars = {} -- Track vars currently managed by Ecolog
local original_vars = {} -- Preserve the process environment before Ecolog first overrides a key
local NIL = {} -- Sentinel: Lua tables cannot store a nil value

---Check if vim.uv API is available
local has_uv_setenv = vim.uv and vim.uv.os_setenv ~= nil
local has_uv_unsetenv = vim.uv and vim.uv.os_unsetenv ~= nil

---Set an environment variable
---@param key string
---@param value string
local function set_env_var(key, value)
  if has_uv_setenv then
    vim.uv.os_setenv(key, tostring(value))
  else
    vim.env[key] = value
  end
end

---Unset an environment variable
---@param key string
local function unset_env_var(key)
  if has_uv_unsetenv then
    vim.uv.os_unsetenv(key)
  else
    vim.env[key] = nil
  end
end

---Restore the value that was present before Ecolog started managing a key
---@param key string
local function restore_env_var(key)
  local original = original_vars[key]
  if original == NIL then
    unset_env_var(key)
  elseif original ~= nil then
    set_env_var(key, original)
  end
  original_vars[key] = nil
end

---Sync variables to vim.env
---@param vars EcologVariable[]
function M.sync(vars)
  local next_vars = {}

  for _, var in ipairs(vars) do
    if var.name and var.value then
      next_vars[var.name] = var.value
    end
  end

  -- Restore keys that were managed by the previous sync but are no longer present.
  for key, _ in pairs(added_vars) do
    if next_vars[key] == nil then
      restore_env_var(key)
    end
  end

  -- Capture each key's original value only the first time Ecolog takes ownership.
  -- Keep that baseline across consecutive syncs so clear() never restores an
  -- intermediate Ecolog value.
  for key, value in pairs(next_vars) do
    if not added_vars[key] then
      local original = vim.env[key]
      original_vars[key] = original == nil and NIL or original
    end
    set_env_var(key, value)
  end

  added_vars = {}
  for key, _ in pairs(next_vars) do
    added_vars[key] = true
  end
end

---Clear all synced variables and restore their original process values
function M.clear()
  for key, _ in pairs(added_vars) do
    restore_env_var(key)
  end
  added_vars = {}
end

---Get count of synced variables
---@return number
function M.count()
  local n = 0
  for _ in pairs(added_vars) do
    n = n + 1
  end
  return n
end

return M
