local M = {}
local api = vim.api
local config = require("rfc.config")
local i18n = require("rfc.i18n")
local cache = require("rfc.cache")
local fetch = require("rfc.fetch")
local parser = require("rfc.parser")
local nav = require("rfc.navigation")
local maps = require("rfc.keymaps")
local readers, by_id = {}, {}

function M.setup(opts)
  local previous = config.options
  config.setup(opts)
  if previous.cache == "memory" and config.options.cache ~= "memory" then
    cache.clear(previous)
  end
  for _, reader in pairs(readers) do maps.attach(reader) end
end

local function write(reader, lines)
  local bo = vim.bo[reader.buf]
  bo.readonly, bo.modifiable = false, true
  api.nvim_buf_set_lines(reader.buf, 0, -1, false, lines)
  bo.modified, bo.modifiable, bo.readonly = false, false, true
end

local function create(id, mode)
  local buf = api.nvim_create_buf(false, true)
  local reader = { buf = buf, id = id, mode = mode, pending = {} }
  local bo = vim.bo[buf]
  bo.buftype, bo.bufhidden = "nofile", "wipe"
  bo.swapfile, bo.undofile, bo.modeline, bo.undolevels = false, false, false, -1
  api.nvim_buf_set_name(buf, "rfc://" .. id)
  readers[buf], by_id[id] = reader, reader
  api.nvim_create_autocmd("BufWipeout", {
    buffer = buf,
    once = true,
    callback = function()
      readers[buf], by_id[id] = nil, nil
      if reader.job then pcall(reader.job.kill, reader.job, 15) end
    end,
  })
  vim.b[buf].rfc_number = id
  vim.b[buf].rfc_mode = mode
  vim.b[buf].rfc_status = "loading"
  bo.filetype = "rfc"
  maps.attach(reader)
  write(reader, { i18n.t("loading", id) })
  return reader
end

local function render(reader, text)
  local positions = {}
  for _, win in ipairs(vim.fn.win_findbuf(reader.buf)) do
    positions[win] = reader.doc and nav.snapshot(reader, win) or { row = 1 }
  end
  reader.text = text
  reader.doc = parser.parse(text, reader.id, reader.mode)
  write(reader, reader.doc.lines)
  vim.b[reader.buf].rfc_mode = reader.mode
  vim.b[reader.buf].rfc_status = "ready"
  for win, pos in pairs(positions) do
    if api.nvim_win_is_valid(win) and api.nvim_win_get_buf(win) == reader.buf then
      nav.place(reader, win, pos)
      if reader.pending[win] then nav.place(reader, win, reader.pending[win]) end
      api.nvim_win_call(win, function() nav.toc(reader, true) end)
    end
  end
  reader.pending = {}
end

local function load(reader, force)
  local cfg = config.options
  local id = reader.id
  if not force then
    if reader.busy then return end
    local old = cache.get(cfg, id)
    if fetch.valid(old, id) then return render(reader, old) end
  end
  if reader.job then pcall(reader.job.kill, reader.job, 15) end
  local token = {}
  reader.busy = token
  vim.b[reader.buf].rfc_status = "loading"
  if not reader.doc then write(reader, { i18n.t("loading", id) }) end
  reader.job = fetch.start(cfg, id, function(text, err)
    -- A newer refresh or a wiped buffer owns any subsequent UI updates.
    if readers[reader.buf] ~= reader or reader.busy ~= token then return end
    reader.job, reader.busy = nil, nil
    if text then
      if cfg == config.options then cache.put(cfg, id, text) end
      render(reader, text)
    else
      reader.pending = {}
      if reader.doc then
        vim.b[reader.buf].rfc_status = "ready"
        i18n.notify("failed", id, err)
      else
        vim.b[reader.buf].rfc_status = "error"
        local lines = vim.split(i18n.t("failed", id, err), "\n", { plain = true })
        vim.list_extend(lines, { "", i18n.t("retry", id) })
        write(reader, lines)
      end
    end
  end)
end

local function open(target, force, returning)
  local win = api.nvim_get_current_win()
  local buf = api.nvim_get_current_buf()
  local prev = readers[buf]
  if not prev and (vim.bo[buf].buftype ~= "" or (vim.bo[buf].modified and not vim.o.hidden)) then
    vim.cmd("aboveleft new")
    win, buf = api.nvim_get_current_win(), api.nvim_get_current_buf()
    nav.state(win).split = true
  end
  local state = nav.state(win)
  if not prev then
    state.origin, state.history = buf, {}
    state.origin_view = vim.fn.winsaveview()
  elseif not returning and (prev.id ~= target.id or target.section) then
    nav.remember(prev, win)
  end
  local reader = by_id[target.id] or create(target.id, target.mode or config.options.mode)
  if prev and prev ~= reader then
    prev.pending[win] = nil
    nav.dismiss_toc()
  end
  if buf ~= reader.buf then api.nvim_win_set_buf(win, reader.buf) end
  if reader.doc and not force then
    nav.place(reader, win, target)
  else
    reader.pending[win] = target
    load(reader, force)
  end
  return reader.buf
end

function M.open(number, section, force)
  local id = parser.number(number)
  local key = section ~= nil and parser.section(section) or nil
  if not id or (section ~= nil and not key) then
    i18n.notify("usage")
    return
  end
  return open({ id = id, section = key }, force == true)
end

function M.command(args, force)
  if #args == 0 then
    vim.ui.input({ prompt = i18n.t("prompt") }, function(input)
      if input and vim.trim(input) ~= "" then
        M.command(vim.split(vim.trim(input), "%s+"), force)
      end
    end)
  elseif #args <= 2 then
    M.open(args[1], args[2], force)
  else
    i18n.notify("usage")
  end
end

function M.search(query, force)
  return require("rfc.search").start(query, force)
end

function M.clear(number)
  local id = number == "index" and "index" or parser.number(number)
  if number ~= nil and not id then return i18n.notify("cache_usage") end
  local count = cache.clear(config.options, id)
  if count then vim.notify(i18n.t("cleared", count)) end
  return count
end

local function close(win)
  local state = nav.state(win)
  local origin = state.origin
  nav.dismiss_toc()
  if state.split and #api.nvim_tabpage_list_wins(0) > 1 then
    api.nvim_win_close(win, false)
  elseif origin and api.nvim_buf_is_valid(origin) and not readers[origin] then
    api.nvim_win_set_buf(win, origin)
    if state.origin_view then vim.fn.winrestview(state.origin_view) end
  elseif #api.nvim_tabpage_list_wins(0) > 1 then
    api.nvim_win_close(win, false)
  else
    vim.cmd("enew")
  end
  state.history, state.origin, state.split = {}, nil, nil
end

local movement = {
  section = "sections", rfc = "refs", keyword = "keywords",
}
function M.action(name)
  local reader = readers[api.nvim_get_current_buf()]
  if not reader then
    if name == "back" then i18n.notify("no_back") end
    return
  end
  local win = api.nvim_get_current_win()
  if name == "close" then return close(win) end
  if name == "help" then return maps.help(reader) end
  if name == "browser" then return nav.browser(reader) end
  if name == "refresh" then return load(reader, true) end
  if name == "back" or name == "back_alt" then
    local state = nav.state(win)
    local target = table.remove(state.history)
    if target then return open(target, false, true) end
    if state.origin or state.split then return close(win) end
    return i18n.notify("no_back")
  end
  if not reader.doc then return i18n.notify("busy") end
  if name == "toggle" then
    reader.mode = reader.mode == "clean" and "original" or "clean"
    return render(reader, reader.text)
  end
  if name == "toc" then return nav.toc(reader, false) end
  if name == "copy_url" then return nav.copy_url(reader) end
  if name == "follow" or name == "citation" then
    local pos = api.nvim_win_get_cursor(win)
    local dest = parser.target(reader.doc, pos[1], pos[2], name == "citation")
    if not dest then return i18n.notify("no_link") end
    dest.id = dest.id or reader.id
    return open(dest)
  end
  local dir, kind = name:match("^(%a+)_(%a+)$")
  if movement[kind] and (dir == "next" or dir == "prev") then
    return nav.move(reader, movement[kind], dir == "next" and 1 or -1)
  end
end

return M
