local M = {}
local en = require("rfc.locales.en")

function M.language()
  local lang = require("rfc.config").options.language
  if lang ~= "auto" then return lang end
  for _, name in ipairs({ "LC_ALL", "LC_MESSAGES", "LANG", "LANGUAGE" }) do
    local v = vim.env[name]
    if v and v ~= "" then
      v = v:lower():gsub("-", "_")
      if v:match("^zh_tw") or v:match("^zh_hant") or v:match("^zh_hk") or v:match("^zh_mo") then
        return "zh_TW"
      end
      return "en"
    end
  end
  return "en"
end

function M.t(key, ...)
  local msg = require("rfc.locales." .. M.language())[key] or en[key] or key
  return string.format(msg, ...)
end

function M.notify(key, ...)
  vim.notify(M.t(key, ...), vim.log.levels.WARN, { title = "rfc.nvim" })
end

return M
