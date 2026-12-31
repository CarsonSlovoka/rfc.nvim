if vim.g.loaded_rfc_nvim then return end
vim.g.loaded_rfc_nvim = true

local t = require("rfc.i18n").t
vim.api.nvim_create_user_command("RFC", function(opts)
  require("rfc").command(opts.fargs, opts.bang)
end, { nargs = "*", bang = true, desc = t("command") })

vim.api.nvim_create_user_command("RFCCacheClear", function(opts)
  require("rfc").clear(opts.fargs[1])
end, { nargs = "?", desc = t("clear") })

vim.api.nvim_create_user_command("RFCSearch", function(opts)
  require("rfc").search(opts.args, opts.bang)
end, { nargs = "*", bang = true, desc = t("search") })

vim.api.nvim_create_user_command("RFCCleanup", function(opts)
  vim.notify(t("cleaned", require("rfc").cleanup(opts.bang)))
end, { bang = true, desc = t("cleanup") })
