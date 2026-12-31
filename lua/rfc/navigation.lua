local M = {}
local api = vim.api
local parser = require("rfc.parser")
local i18n = require("rfc.i18n")

-- The buffer switch itself records a native jump. Same-buffer movements
-- need m' because nvim_win_set_cursor alone does not set the context mark.
local function mark(win, row)
  if api.nvim_win_get_cursor(win)[1] ~= row then
    api.nvim_win_call(win, function() vim.cmd("normal! m'") end)
  end
end

function M.place(reader, win, target)
  if not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= reader.buf then return end
  local row, col
  if target.section then
    local h = reader.doc.by_id[target.section]
    if not h then
      i18n.notify("no_section", target.section, reader.id)
      return
    end
    row, col = h.row, h.col
  else
    row, col = target.row, target.col
  end
  if row then
    if target.jump then mark(win, row) end
    api.nvim_win_set_cursor(win, { row, col or 0 })
    if target.section then api.nvim_win_call(win, function() vim.cmd("normal! zt") end) end
  end
end

function M.move(reader, kind, direction)
  local win = api.nvim_get_current_win()
  local pos = api.nvim_win_get_cursor(win)
  local list = reader.doc[kind]
  local remain = vim.v.count1
  for i = direction > 0 and 1 or #list, direction > 0 and #list or 1, direction do
    local item = list[i]
    local diff = item.row - pos[1]
    if diff == 0 and kind ~= "sections" then diff = item.col - pos[2] end
    if direction * diff > 0 then
      remain = remain - 1
      if remain == 0 then
        if kind == "sections" then mark(win, item.row) end
        M.place(reader, win, item)
        return
      end
    end
  end
  i18n.notify("boundary")
end

function M.dismiss_toc()
  local context = vim.fn.getloclist(0, { context = 1 }).context
  if type(context) == "table" and context.rfc_buf then
    vim.cmd("silent! lclose")
    -- Release only the location list owned by the reader.
    vim.fn.setloclist(0, {}, "r", { items = {}, context = {}, title = "" })
  end
end

function M.toc(reader, update)
  local win = api.nvim_get_current_win()
  local current = vim.fn.getloclist(0, { context = 1 }).context
  local ours = type(current) == "table" and current.rfc_buf == reader.buf
  if update and not ours then return end
  if #reader.doc.sections == 0 then
    if not update then i18n.notify("empty_toc") end
    return
  end
  local items, index = {}, 1
  local row = api.nvim_win_get_cursor(win)[1]
  for i, h in ipairs(reader.doc.sections) do
    items[i] = { bufnr = reader.buf, lnum = h.row, col = h.col + 1, text = h.title }
    if h.row <= row then index = i end
  end
  vim.fn.setloclist(0, {}, ours and "r" or " ", {
    title = i18n.t("toc_title", reader.id), items = items, idx = index, context = { rfc_buf = reader.buf },
  })
  if not update then
    -- The location list registers the jump when an entry is selected.
    vim.cmd("botright lopen " .. math.min(12, #items))
  end
end

function M.copy_url(reader)
  local key = parser.current(reader.doc, api.nvim_win_get_cursor(0)[1])
  local url = require("rfc.fetch").url(reader.id, key)
  local reg = '"'
  if vim.fn.has("clipboard") == 1 then
    local ok, status = pcall(vim.fn.setreg, "+", url, "v")
    if ok and status == 0 then reg = "+" end
  end
  if reg == '"' then vim.fn.setreg('"', url, "v") end
  vim.notify(i18n.t("copied", reg, url))
end

function M.browser(reader)
  local ok, job, err = pcall(vim.ui.open, require("rfc.fetch").url(reader.id))
  if not ok or not job then i18n.notify("browser_error", tostring(err or job)) end
end

return M
