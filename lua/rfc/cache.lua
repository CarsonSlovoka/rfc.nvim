local M = {}
local uv = vim.uv
local memory = {}

local function path(cfg, id)
  if id == "index" then return vim.fs.joinpath(cfg.cache_dir, "rfc-index.xml") end
  assert(id:match("^%d+$"))
  return vim.fs.joinpath(cfg.cache_dir, "rfc" .. id .. ".txt")
end

local function guarded(fn)
  local ok, value = pcall(fn)
  if ok then return value end
  require("rfc.i18n").notify("cache_error", tostring(value))
end

function M.get(cfg, id)
  if cfg.cache == "memory" then return memory[id] end
  if cfg.cache ~= "disk" then return end
  return guarded(function()
    local file = path(cfg, id)
    local stat = uv.fs_lstat(file)
    if not stat or stat.type ~= "file" or stat.size > (id == "index" and 33554432 or 16777216) then return end
    local fd = assert(uv.fs_open(file, "r", 0))
    local data, err = uv.fs_read(fd, stat.size, 0)
    uv.fs_close(fd)
    return assert(data, err)
  end)
end

function M.put(cfg, id, text)
  if cfg.cache == "memory" then memory[id] = text end
  if cfg.cache ~= "disk" then return end
  guarded(function()
    local file = path(cfg, id)
    vim.fn.mkdir(cfg.cache_dir, "p", 448)
    local fd, tmp = uv.fs_mkstemp(file .. ".XXXXXX")
    assert(fd, tmp)
    local n, err = uv.fs_write(fd, text, 0)
    uv.fs_close(fd)
    if n == #text then
      local ok
      ok, err = uv.fs_rename(tmp, file)
      if ok then return end
    end
    uv.fs_unlink(tmp)
    error(err or "short write")
  end)
end

function M.clear(cfg, id)
  local count = 0
  if cfg.cache == "memory" then
    for key in pairs(memory) do
      if not id or key == id then
        memory[key] = nil
        count = count + 1
      end
    end
  elseif cfg.cache == "disk" and uv.fs_stat(cfg.cache_dir) then
    return guarded(function()
      for name, kind in vim.fs.dir(cfg.cache_dir) do
        local key = name == "rfc-index.xml" and "index" or name:match("^rfc([1-9]%d*)%.txt$")
        if kind == "file" and key and (not id or key == id) then
          assert(uv.fs_unlink(path(cfg, key)))
          count = count + 1
        end
      end
      return count
    end)
  end
  return count
end

return M
