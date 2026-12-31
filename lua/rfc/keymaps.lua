local M = {}
local api = vim.api
local t = require("rfc.i18n").t
local bindings = {
  { "close",    "q" }, { "help", "?" }, { "follow", "<CR>" },
  { "citation", "<C-]>" }, { "back", "<C-t>" }, { "back_alt", "<BS>" },
  { "next_section", "]]" }, { "prev_section", "[[" },
  { "next_rfc",     "]r" }, { "prev_rfc", "[r" },
  { "next_keyword", "]m" }, { "prev_keyword", "[m" },
  { "toc",          "gO" }, { "browser", "gx" }, { "toggle", "gc" },
  { "refresh", "gr" }, { "copy_url", "gy" },
}

local function keys(opts)
  local result = {}
  if opts == false then return result end
  for _, pair in ipairs(bindings) do
    local action, key = pair[1], pair[2]
    -- Preserve existing custom back bindings, including back = false.
    if action == "back_alt" and opts.back ~= nil then key = false end
    if opts[action] ~= nil then key = opts[action] end
    if key then table.insert(result, { action = action, key = key }) end
  end
  return result
end

function M.validate(opts)
  if opts == false then return end
  assert(type(opts) == "table", "rfc.nvim: keymaps must be a table or false")
  local valid, seen = {}, {}
  for _, pair in ipairs(bindings) do valid[pair[1]] = true end
  for name, key in pairs(opts) do
    assert(valid[name], "rfc.nvim: unknown action " .. name)
    assert(key == false or (type(key) == "string" and key ~= ""), "rfc.nvim: invalid mapping for " .. name)
  end
  for _, entry in ipairs(keys(opts)) do
    local code = api.nvim_replace_termcodes(entry.key, true, true, true)
    assert(not seen[code], "rfc.nvim: duplicate mapping " .. entry.key)
    seen[code] = true
  end
end

function M.attach(reader)
  local buf = reader.buf
  for _, entry in ipairs(reader.maps or {}) do
    pcall(vim.keymap.del, "n", entry.key, { buffer = buf })
  end
  reader.maps = keys(require("rfc.config").options.keymaps)
  for _, entry in ipairs(reader.maps) do
    local name = entry.action
    vim.keymap.set("n", entry.key, function()
      require("rfc").action(name)
    end, { buffer = buf, silent = true, nowait = true, desc = t(name) })
  end
end

function M.help(reader)
  local lines = { "  " .. t("help_title"), "" }
  local size = 8
  for _, entry in ipairs(reader.maps) do
    size = math.max(size, vim.fn.strdisplaywidth(entry.key))
  end
  for _, entry in ipairs(reader.maps) do
    local pad = (" "):rep(size - vim.fn.strdisplaywidth(entry.key) + 2)
    table.insert(lines, "  " .. entry.key .. pad .. t(entry.action))
  end
  table.insert(lines, "")
  table.insert(lines, "  " .. t("help_close"))
  local width = 1
  for _, line in ipairs(lines) do width = math.max(width, vim.fn.strdisplaywidth(line) + 2) end
  width = math.max(1, math.min(width, vim.o.columns - 4))
  local height = math.max(1, math.min(#lines, vim.o.lines - 5))
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].modeline = false
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  local win = api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    style = "minimal",
    border = "rounded",
    row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
    col = math.max(0, math.floor((vim.o.columns - width) / 2) - 1),
  })
  local function close()
    if api.nvim_win_is_valid(win) then api.nvim_win_close(win, true) end
  end
  for _, key in ipairs({ "q", "<Esc>", "?" }) do
    vim.keymap.set("n", key, close, { buffer = buf, silent = true, nowait = true })
  end
  api.nvim_create_autocmd("BufLeave", { buffer = buf, once = true, callback = function() vim.schedule(close) end })
end

return M
