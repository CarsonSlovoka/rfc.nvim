local M = {}
local api = vim.api
local parser = require("rfc.parser")

-- Both projections use strictly increasing original line numbers. Keep
-- shared lines in the buffer and edit only the gaps between them. Native
-- marks and jumps then track insertions/deletions in every window.
local function reproject(buf, old, new)
  local i, j = #old.source, #new.source
  local last_i, last_j = i, j
  local function gap()
    if i == last_i and j == last_j then return end
    local lines = {}
    for k = j + 1, last_j do lines[#lines + 1] = new.lines[k] end
    api.nvim_buf_set_lines(buf, i, last_i, true, lines)
  end
  while i > 0 and j > 0 do
    if old.source[i] > new.source[j] then
      i = i - 1
    elseif old.source[i] < new.source[j] then
      j = j - 1
    else
      gap()
      if old.lines[i] ~= new.lines[j] then
        api.nvim_buf_set_lines(buf, i - 1, i, true, { new.lines[j] })
      end
      i, j = i - 1, j - 1
      last_i, last_j = i, j
    end
  end
  i, j = 0, 0
  gap()
end

function M.write(reader, lines, projection)
  local bo = vim.bo[reader.buf]
  bo.readonly, bo.modifiable = false, true
  local ok, err = pcall(function()
    if projection then
      reproject(reader.buf, reader.doc, projection)
    else
      api.nvim_buf_set_lines(reader.buf, 0, -1, false, lines)
    end
  end)
  bo.modified, bo.modifiable, bo.readonly = false, false, true
  if not ok then error(err) end
end

-- Capture views only for the duration of a redraw. Store both the cursor
-- and the first visible line in coordinates of the original RFC text.
function M.capture(reader)
  local positions = {}
  if not reader.doc then return positions end
  for _, win in ipairs(vim.fn.win_findbuf(reader.buf)) do
    local view = api.nvim_win_call(win, vim.fn.winsaveview)
    view.lnum = reader.doc.source[view.lnum] or 1
    view.topline = reader.doc.source[view.topline] or 1
    positions[win] = view
  end
  return positions
end

function M.restore(doc, win, view)
  if not view then return end
  view.lnum = parser.display_row(doc, view.lnum)
  view.topline = parser.display_row(doc, view.topline)
  api.nvim_win_call(win, function() vim.fn.winrestview(view) end)
end

return M
