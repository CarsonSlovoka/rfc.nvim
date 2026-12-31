vim.api.nvim_create_user_command("RFC", function(opts)
  local id = opts.args

  if not id:match("^%d+$") then
    vim.notify("Invalid RFC number", vim.log.levels.ERROR)
    return
  end

  local url = ("https://www.rfc-editor.org/rfc/rfc%s.txt"):format(id)
  local name = "rfc://" .. id

  -- 已經開啟的 RFC 直接重用
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_get_name(buf) == name then
      local win = vim.fn.bufwinid(buf)

      if win ~= -1 then
        vim.api.nvim_set_current_win(win)
      else
        vim.cmd.tabnew()
        vim.api.nvim_set_current_buf(buf)
      end

      return
    end
  end

  vim.cmd.tabnew()

  local buf = vim.api.nvim_get_current_buf()

  vim.api.nvim_buf_set_name(buf, name)

  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].undofile = false
  vim.bo[buf].modeline = false
  vim.bo[buf].filetype = "rfc"

  vim.wo.number = false
  vim.wo.relativenumber = false
  vim.wo.signcolumn = "no"
  vim.wo.foldenable = false
  vim.wo.wrap = false
  vim.wo.list = false
  vim.wo.cursorcolumn = false

  local function set_lines(lines)
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modified = false
    vim.bo[buf].modifiable = false
  end

  set_lines({ "Loading RFC " .. id .. " ..." })

  -- 關閉文件
  vim.keymap.set("n", "q", "<cmd>close<CR>", {
    buffer = buf,
    silent = true,
  })

  -- 使用瀏覽器開啟 HTML 版本
  vim.keymap.set("n", "gx", function()
    vim.ui.open(
      ("https://www.rfc-editor.org/rfc/rfc%s.html"):format(id)
    )
  end, {
    buffer = buf,
    silent = true,
  })

  vim.system({
    "curl",
    "-fsSL",
    "--max-time", "30",
    url,
  }, {
    text = true,
  }, vim.schedule_wrap(function(result)
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end

    if result.code ~= 0 then
      set_lines(vim.split(
        result.stderr or "Failed to load RFC",
        "\n"
      ))
      return
    end

    local lines = vim.split(result.stdout, "\n")

    set_lines(lines)

    vim.api.nvim_buf_call(buf, function()
      vim.cmd([[
        syntax match RfcSection /^\d\+\(\.\d\+\)*\.\s\+.*$/
        syntax match RfcReference /\c\<RFC\s*\d\+\>/
        syntax match RfcPage /^\S.*\[Page \d\+\]\s*$/

        syntax keyword RfcMust MUST REQUIRED SHALL
        syntax keyword RfcShould SHOULD RECOMMENDED
        syntax keyword RfcMay MAY OPTIONAL

        highlight default link RfcSection Title
        highlight default link RfcReference Underlined
        highlight default link RfcPage Comment
        highlight default link RfcMust DiagnosticError
        highlight default link RfcShould DiagnosticWarn
        highlight default link RfcMay DiagnosticInfo
      ]])
    end)
  end))
end, {
  nargs = 1,
  desc = "Read RFC document",
})
