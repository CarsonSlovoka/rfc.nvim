local M = {}

function M.check()
  local health = vim.health
  local t = require("rfc.i18n").t
  local cfg = require("rfc.config").options
  health.start("rfc.nvim")
  if vim.fn.has("nvim-0.11") == 1 and vim.system and vim.ui.open then
    health.ok("Neovim " .. tostring(vim.version()))
  else
    health.error(t("version"))
  end
  if vim.fn.exists(":RFC") == 2 and vim.fn.exists(":RFCCacheClear") == 2
      and vim.fn.exists(":RFCSearch") == 2 and vim.fn.exists(":RFCCleanup") == 2 then
    health.ok(t("commands"))
  else
    health.warn(t("no_commands"))
  end
  if vim.fn.executable(cfg.curl) == 1 then
    health.ok(vim.fn.exepath(cfg.curl))
  else
    health.error(t("missing_curl", cfg.curl))
  end
  health.info(t("settings", require("rfc.i18n").language(), cfg.mode, cfg.cache, tostring(cfg.timeout)))
  if cfg.cache == "disk" then
    local path = vim.fn.fnamemodify(cfg.cache_dir, ":p")
    while path and not vim.uv.fs_stat(path) do
      local parent = vim.fs.dirname(path)
      if parent == path then break end
      path = parent
    end
    if path and vim.fn.filewritable(path) == 2 then
      health.ok(t("disk_ok", cfg.cache_dir))
    else
      health.error(t("disk_bad", cfg.cache_dir))
    end
  else
    health.info(t("no_disk"))
  end
  if vim.fn.has("clipboard") == 1 then
    health.ok(t("clipboard"))
  else
    health.info(t("no_clipboard"))
  end
  local opener
  for _, cmd in ipairs({ "open", "xdg-open", "wslview", "explorer.exe", "rundll32.exe" }) do
    if vim.fn.executable(cmd) == 1 then
      opener = cmd
      break
    end
  end
  if opener then health.info("gx → " .. opener) else health.info(t("no_browser")) end
end

return M
