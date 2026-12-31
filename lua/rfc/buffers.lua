-- Reader lifetime is independent of the download cache. The only list of
-- jump destinations is Neovim's jumplist, inspected at collection time.
local M = {}
local api = vim.api
local entries = {}
local queued = false
local group = api.nvim_create_augroup("RfcBuffers", { clear = true })

local function references()
  local keep = {}
  for _, tab in ipairs(api.nvim_list_tabpages()) do
    local tabnr = api.nvim_tabpage_get_number(tab)
    for _, win in ipairs(api.nvim_tabpage_list_wins(tab)) do
      local list = vim.fn.getjumplist(api.nvim_win_get_number(win), tabnr)[1]
      for _, mark in ipairs(list or {}) do keep[mark.bufnr] = true end
    end
  end
  return keep
end

function M.collect(force)
  local hidden = {}
  for buf in pairs(entries) do
    if api.nvim_buf_is_valid(buf) and #vim.fn.win_findbuf(buf) == 0 then
      hidden[#hidden + 1] = buf
    end
  end
  if #hidden == 0 then return 0 end
  local keep = not force and references() or {}
  local removed = 0
  for _, buf in ipairs(hidden) do
    local reader = entries[buf]
    if reader and api.nvim_buf_is_valid(buf) and #vim.fn.win_findbuf(buf) == 0 then
      -- A retained destination needs its text and buffer number. Rebuild
      -- section, citation, keyword and source line indexes on next entry.
      reader.doc = nil
      if not keep[buf] and not vim.bo[buf].modified then
        if pcall(api.nvim_buf_delete, buf, { force = false }) then removed = removed + 1 end
      end
    end
  end
  return removed
end

local function later()
  if queued or not next(entries) then return end
  queued = true
  vim.schedule(function()
    queued = false
    if vim.v.exiting == vim.NIL then M.collect(false) end
  end)
end

-- Inspect all windows after buffer changes finish, never in the middle of
-- a native CTRL-O/CTRL-I transition. CursorHold also covers :clearjumps.
api.nvim_create_autocmd({ "BufHidden", "WinClosed", "TabClosed", "CursorHold" }, {
  group = group, callback = later,
})

function M.track(reader, release)
  local buf = reader.buf
  entries[buf] = reader
  api.nvim_create_autocmd("BufEnter", {
    group = group,
    buffer = buf,
    callback = function()
      if reader.text and not reader.doc then
        reader.doc = require("rfc.parser").parse(reader.text, reader.id, reader.mode)
      end
    end,
  })
  api.nvim_create_autocmd("BufWinLeave", {
    group = group,
    buffer = buf,
    callback = function()
      reader.pending[api.nvim_get_current_win()] = nil
    end,
  })
  api.nvim_create_autocmd({ "BufUnload", "BufWipeout" }, {
    group = group,
    buffer = buf,
    once = true,
    callback = function()
      entries[buf] = nil
      -- :bunload leaves buffer-local autocmds alive unless explicitly removed.
      api.nvim_clear_autocmds({ group = group, buffer = buf })
      if reader.job then pcall(reader.job.kill, reader.job, 15) end
      release()
    end,
  })
end

return M
