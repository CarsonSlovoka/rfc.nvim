local M = {}
local t = require("rfc.i18n").t

function M.url(id, section)
  local url = "https://www.rfc-editor.org/rfc/rfc" .. id .. ".html"
  if not section then return url end
  return url .. (section:match("^%d") and "#section-" or "#appendix-") .. section
end

function M.valid(text, id)
  if not text or text == "" or text:find("%z") then return false end
  local header = text:sub(1, 8192):lower()
  if header:find("<!doctype%s+html") or header:find("<html[%s>]") then return false end
  local num = "0*" .. id .. "%f[%D]"
  return header:find("request%s+for%s+comments[%s:#%-]*" .. num) ~= nil
      or header:find("%f[%a]rfc[%s:#%-%(%)%[%]]*" .. num) ~= nil
end

local function download(cfg, url, limit, done)
  if vim.fn.executable(cfg.curl) ~= 1 then
    done(nil, t("missing_curl", cfg.curl))
    return
  end
  local args = {
    cfg.curl, "-q", "--fail", "--silent", "--show-error", "--location",
    "--proto", "=https", "--max-redirs", "4", "--max-time", tostring(cfg.timeout),
    "--compressed", "--max-filesize", tostring(limit), url,
  }
  local ok, job = pcall(vim.system, args, { text = true, stdin = false }, vim.schedule_wrap(function(result)
    if result.code ~= 0 then
      local err = vim.trim(result.stderr or "")
      done(nil, err ~= "" and err or ("curl exit " .. result.code))
    elseif not result.stdout or #result.stdout > limit then
      done(nil, t("invalid"))
    else
      done(result.stdout)
    end
  end))
  if ok then return job end
  done(nil, tostring(job))
end

function M.start(cfg, id, done)
  local url = "https://www.rfc-editor.org/rfc/rfc" .. id .. ".txt"
  return download(cfg, url, 16777216, function(text, err)
    if text and not M.valid(text, id) then return done(nil, t("invalid")) end
    done(text, err)
  end)
end

function M.index(cfg, done)
  return download(cfg, "https://www.rfc-editor.org/rfc-index.xml", 33554432, done)
end

return M
