local M = {}
local api = vim.api
local cache = require("rfc.cache")
local config = require("rfc.config")
local index = require("rfc.index")
local fetch = require("rfc.fetch")
local i18n = require("rfc.i18n")
local t = i18n.t
local pending, picker

local function active(req)
  return api.nvim_get_current_win() == req.win and api.nvim_get_current_buf() == req.buf
end

local function choose(req, rows)
  if not active(req) then return end
  local results = index.find(rows, req.query)
  if #results == 0 then return i18n.notify("search_empty", req.query) end
  local lines = {}
  for i, item in ipairs(results) do
    lines[i] = ("RFC %-5s  %s"):format(item.id, item.title)
  end
  local buf = api.nvim_create_buf(false, true)
  local bo = vim.bo[buf]
  bo.bufhidden, bo.modeline, bo.undolevels = "wipe", false, -1
  bo.filetype = "rfcsearch"
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  bo.modifiable, bo.readonly = false, true
  local width = math.max(1, math.min(108, vim.o.columns - 6))
  local height = math.max(1, math.min(math.max(#lines, 4), math.floor(vim.o.lines * 0.68), vim.o.lines - 5))
  local win = api.nvim_open_win(buf, true, {
    relative = "editor",
    style = "minimal",
    border = "rounded",
    title = " " .. t("search_title", req.query, #results) .. " ",
    footer = " " .. t("search_keys") .. " ",
    row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
    col = math.max(0, math.floor((vim.o.columns - width) / 2) - 1),
    width = width,
    height = height,
  })
  local wo = vim.wo[win]
  wo.wrap, wo.linebreak, wo.cursorline = true, true, true
  wo.showbreak = "           "
  vim.fn.matchadd("Identifier", [[^RFC \d\+]])
  local function close()
    if picker and picker.win == win then picker = nil end
    if api.nvim_win_is_valid(win) then api.nvim_win_close(win, true) end
  end
  picker = { win = win, close = close }
  local function map(key, fn)
    vim.keymap.set("n", key, fn, { buffer = buf, silent = true, nowait = true })
  end
  for _, key in ipairs({ "q", "<Esc>", "<C-c>" }) do map(key, close) end
  map("<CR>", function()
    local item = results[api.nvim_win_get_cursor(win)[1]]
    close()
    if item and api.nvim_win_is_valid(req.win) and api.nvim_win_get_buf(req.win) == req.buf then
      api.nvim_set_current_win(req.win)
      require("rfc").open(item.id)
    end
  end)
  api.nvim_create_autocmd("BufLeave", {
    buffer = buf, once = true, callback = function() vim.schedule(close) end,
  })
end

local function request(req, force)
  local cfg = config.options
  -- One index download is enough for several rapidly repeated queries.
  if pending and pending.cfg == cfg and not force then
    pending.req = req
    return
  end
  if pending and pending.job then pcall(pending.job.kill, pending.job, 15) end
  local op = { cfg = cfg, req = req }
  pending = op

  local function finish(rows, err)
    if pending ~= op then return end
    pending = nil
    if not active(op.req) then return end
    if not rows then return i18n.notify("search_error", err or t("search_invalid")) end
    if err then i18n.notify("search_retry", err) end
    choose(op.req, rows)
  end

  local function cached(done)
    local old = cache.get(cfg, "index")
    if type(old) == "table" then return done(old) end
    if not old then return done(nil) end
    index.parse(old, done)
  end

  local function download()
    if pending ~= op then return end
    vim.notify(t("search_load"))
    op.job = fetch.index(cfg, function(xml, err)
      if pending ~= op then return end
      index.parse(xml, function(rows)
        if pending ~= op then return end
        if rows then
          if cfg == config.options then
            cache.put(cfg, "index", cfg.cache == "memory" and rows or xml)
          end
          finish(rows)
        elseif force then
          cached(function(old) finish(old, err or t("search_invalid")) end)
        else
          finish(nil, err)
        end
      end)
    end)
  end
  if force then return download() end
  cached(function(rows)
    if rows then finish(rows) else download() end
  end)
end

function M.start(query, force)
  if picker then picker.close() end
  local req = { win = api.nvim_get_current_win(), buf = api.nvim_get_current_buf() }
  local function submit(value)
    if not value or not active(req) then return end
    req.query = vim.trim((value:gsub("%s+", " ")))
    if req.query ~= "" then request(req, force) end
  end
  if not query or vim.trim(query) == "" then
    vim.ui.input({ prompt = t("search_prompt") }, submit)
  else
    submit(query)
  end
end

return M
