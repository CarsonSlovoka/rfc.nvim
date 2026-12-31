if vim.g.loaded_rfc_nvim then return end
vim.g.loaded_rfc_nvim = true

local t = require("rfc.i18n").t
vim.api.nvim_create_user_command("RFC", function(opts)
  require("rfc").command(opts.fargs, opts.bang)
end, { nargs = "*", bang = true, desc = t("command") })

vim.api.nvim_create_user_command("RFCCacheClear", function(opts)
  require("rfc").clear(opts.fargs[1])
end, { nargs = "?", desc = t("clear") })
