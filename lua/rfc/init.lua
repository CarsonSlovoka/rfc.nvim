local M = {}
local api = vim.api
local config = require("rfc.config")
local i18n = require("rfc.i18n")
local cache = require("rfc.cache")
local fetch = require("rfc.fetch")
local parser = require("rfc.parser")
local nav = require("rfc.navigation")
local maps = require("rfc.keymaps")
local buffers = require("rfc.buffers")
local view = require("rfc.view")
local write = view.write
local readers, by_id = {}, {}

function M.setup(opts)
  local previous = config.options
  config.setup(opts)
  if previous.cache == "memory" and config.options.cache ~= "memory" then
    cache.clear(previous)
  end
  for _, reader in pairs(readers) do maps.attach(reader) end
end

function M.cleanup(force)
  return buffers.collect(force == true)
end

local function create(id, mode)
  local buf = api.nvim_create_buf(false, true)
  local reader = { buf = buf, id = id, mode = mode, pending = {} }
  local bo = vim.bo[buf]
  bo.buftype, bo.bufhidden = "nofile", "hide"
  bo.swapfile, bo.undofile, bo.modeline, bo.undolevels = false, false, false, -1
  api.nvim_buf_set_name(buf, "rfc://" .. id)
  readers[buf], by_id[id] = reader, reader
  buffers.track(reader, function()
    readers[buf], by_id[id] = nil, nil
  end)
  vim.b[buf].rfc_number = id
  vim.b[buf].rfc_mode = mode
  vim.b[buf].rfc_status = "loading"
  bo.filetype = "rfc"
  maps.attach(reader)
  write(reader, { i18n.t("loading", id) })
  return reader
end

local function render(reader, text, mode)
  local positions = view.capture(reader)
  mode = mode or reader.mode
  local doc = parser.parse(text, reader.id, mode)
  if reader.doc and reader.text == text then
    if reader.mode ~= mode then write(reader, doc.lines, doc) end
  else
    write(reader, doc.lines)
  end
  reader.text, reader.doc, reader.mode = text, doc, mode
  vim.b[reader.buf].rfc_mode = mode
  vim.b[reader.buf].rfc_status = "ready"
  local wins = vim.fn.win_findbuf(reader.buf)
  for _, win in ipairs(wins) do
    if api.nvim_win_is_valid(win) and api.nvim_win_get_buf(win) == reader.buf then
      view.restore(doc, win, positions[win])
      if reader.pending[win] then nav.place(reader, win, reader.pending[win]) end
      api.nvim_win_call(win, function() nav.toc(reader, true) end)
    end
  end
  reader.pending = {}
  if #wins == 0 then reader.doc = nil end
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
      if reader.text then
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

local function open(target, force)
  local win = api.nvim_get_current_win()
  local buf = api.nvim_get_current_buf()
  local prev = readers[buf]
  if not prev then
    -- Keep one exit destination for q only. Native jumps use no plugin state.
    local split = vim.bo[buf].buftype ~= "" or (vim.bo[buf].modified and not vim.o.hidden)
    if split then
      vim.cmd("aboveleft new")
      win, buf = api.nvim_get_current_win(), api.nvim_get_current_buf()
    end
    vim.w[win].rfc_exit = { split = split, origin = buf, view = vim.fn.winsaveview() }
  end
  local reader = by_id[target.id] or create(target.id, config.options.mode)
  target.jump = prev == reader and reader.doc ~= nil and target.section ~= nil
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
  local state = vim.w[win].rfc_exit or {}
  vim.w[win].rfc_exit = nil
  local origin = state.origin
  nav.dismiss_toc()
  if state.split and #api.nvim_tabpage_list_wins(0) > 1 then
    api.nvim_win_close(win, false)
  elseif origin and api.nvim_buf_is_valid(origin) and not readers[origin] then
    vim.cmd("keepjumps buffer " .. origin)
    if state.view then vim.fn.winrestview(state.view) end
  elseif #api.nvim_tabpage_list_wins(0) > 1 then
    api.nvim_win_close(win, false)
  else
    vim.cmd("enew")
  end
  buffers.collect(false)
end

local movement = {
  section = "sections", rfc = "refs", keyword = "keywords",
}
function M.action(name)
  local reader = readers[api.nvim_get_current_buf()]
  if not reader then return end
  local win = api.nvim_get_current_win()
  if name == "close" then return close(win) end
  if name == "help" then return maps.help(reader) end
  if name == "browser" then return nav.browser(reader) end
  if name == "refresh" then return load(reader, true) end
  if not reader.doc then return i18n.notify("busy") end
  if name == "toggle" then
    local mode = reader.mode == "clean" and "original" or "clean"
    return render(reader, reader.text, mode)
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
