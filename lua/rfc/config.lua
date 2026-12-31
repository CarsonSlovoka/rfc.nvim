local M = {}

local defaults = {
  language = "auto",
  mode = "clean",
  cache = "memory",
  cache_dir = vim.fn.stdpath("cache") .. "/rfc",
  timeout = 20, -- curl seconds
  curl = "curl",
  keymaps = {},
}

M.options = vim.deepcopy(defaults)

local function check(value, choices, name)
  if not vim.tbl_contains(choices, value) then
    error("rfc.nvim: " .. name .. " = " .. table.concat(choices, " | "))
  end
end

function M.setup(opts)
  opts = vim.deepcopy(opts or {})
  assert(type(opts) == "table", "rfc.nvim: setup expects a table")
  if opts.locale then
    opts.language, opts.locale = opts.locale, nil
  end
  if type(opts.cache) == "table" then
    opts.cache_dir = opts.cache.dir or opts.cache_dir
    opts.cache = opts.cache.mode
  end
  for name in pairs(opts) do
    assert(defaults[name] ~= nil, "rfc.nvim: unknown option " .. name)
  end
  local cfg = vim.tbl_extend("force", defaults, opts)
  check(cfg.language, { "auto", "en", "zh_TW" }, "language")
  check(cfg.mode, { "clean", "original" }, "mode")
  check(cfg.cache, { "memory", "disk", "none" }, "cache")
  assert(type(cfg.timeout) == "number" and cfg.timeout >= 1 and cfg.timeout < math.huge,
    "rfc.nvim: timeout must be a positive number of seconds")
  for _, key in ipairs({ "curl", "cache_dir" }) do
    assert(type(cfg[key]) == "string" and vim.trim(cfg[key]) ~= "", "rfc.nvim: invalid " .. key)
  end
  -- Allow configurations written for the earlier reader to keep loading.
  if type(cfg.keymaps) == "table" then
    cfg.keymaps.back, cfg.keymaps.back_alt = nil, nil
  end
  require("rfc.keymaps").validate(cfg.keymaps)
  M.options = cfg
end

return M
