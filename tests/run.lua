-- Offline integration tests. Run from the project root with nvim -u NONE -i NONE -l tests/run.lua
local api = vim.api
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.cmd("filetype plugin on")
vim.cmd("syntax enable")
vim.cmd("runtime plugin/rfc.lua")

local count = 0
local function eq(actual, expected)
  count = count + 1
  assert(vim.deep_equal(actual, expected), ("check %d: expected %s, got %s"):format(
    count, vim.inspect(expected), vim.inspect(actual)))
end
local function key(s)
  api.nvim_feedkeys(vim.keycode(s), "xt", false)
end
local function line() return api.nvim_get_current_line() end
local function buf() return api.nvim_get_current_buf() end
local function row() return api.nvim_win_get_cursor(0)[1] end
local function seek(pattern)
  local n = vim.fn.search(pattern, "w")
  assert(n > 0, pattern)
  return n
end

local rfc = require("rfc")
local parser = require("rfc.parser")
local cfg = require("rfc.config")
local fetch = require("rfc.fetch")
local en = require("rfc.locales.en")
local zh = require("rfc.locales.zh_TW")
for k in pairs(en) do assert(zh[k], k) end
for k in pairs(zh) do assert(en[k], k) end
eq(cfg.options.cache, "memory")
eq(parser.number("RFC007519"), "7519")
eq(parser.number("0"), nil)
eq(parser.number("1/../../x"), nil)
eq(parser.section("a.1."), "A.1")
eq(parser.section("4..1"), nil)
eq(fetch.valid("<html>RFC 7519</html>", "7519"), false)
eq(fetch.valid("Request for Comments: 75190", "7519"), false)
eq(fetch.valid("RFC # 822", "822"), true)

local function sample(id)
  return table.concat({
    "Request for Comments: " .. id,
    "", "Table of Contents", "   1.  Beginning", "     4.1.4.  Detail . . . . 2",
    "", "1.  Beginning", "   See Section 4.1.4 or Appendix A.",
    "   See [RFC8725] and RFC 7797.", "   See Section 2 of RFC 8725.",
    "   MUST NOT and SHOULD and MAY.", "", "", "Author        [Page 1]", "\f",
    "RFC " .. id .. "           Example              2026", "", "", "2.  Second",
    "4.  Claims", "4.1.  Registered", "4.1.4.  Detail", "   More words.",
    "Appendix A.  Examples", "A.1.  Example", "   See [RFC7519], Section 4.1.4.",
    "Author        [Page 2]", "",
  }, "\n")
end
local test = parser.parse(sample("7519"), "7519", "clean")
eq(#test.sections, 7)
eq(#test.keywords, 3)
eq(#test.refs, 4)
eq(test.lines[test.by_id["4.1.4"].row], "4.1.4.  Detail")
eq(table.concat(test.lines):find("Page", 1, true), nil)
eq(table.concat(test.lines):find("\f", 1, true), nil)
eq(parser.target(test, test.refs[1].row, 23).id, "7797")
eq(parser.target(test, test.refs[3].row, 10).section, "2")
eq(parser.target(test, test.refs[4].row, 28).section, "4.1.4")
eq(fetch.url("7519", "A.1"), "https://www.rfc-editor.org/rfc/rfc7519.html#appendix-A.1")

local calls, callbacks, messages = {}, {}, {}
local original_system, original_open = vim.system, vim.ui.open
local original_notify = vim.notify
local original_input = vim.ui.input
vim.notify = function(msg) table.insert(messages, msg) end
vim.system = function(args, options, callback)
  local id = args[#args]:match("/rfc(%d+)%.txt$")
  assert(id and options.text and args[2] == "-q")
  calls[#calls + 1] = id
  callbacks[#callbacks + 1] = { id = id, cb = callback }
  return { kill = function() end }
end
local function complete(index, err)
  local req = callbacks[index or #callbacks]
  req.cb({ code = err and 22 or 0, stdout = sample(req.id), stderr = err })
  vim.wait(20, function() return false end, 5)
end

local tmp = vim.fn.tempname()
rfc.setup({ language = "zh_TW", cache_dir = tmp, curl = vim.v.progpath })
local origin = buf()
vim.cmd("RFC 7519 4.1.4")
local first = buf()
eq(vim.b.rfc_status, "loading")
eq(vim.bo.buftype, "nofile")
eq(vim.bo.swapfile, false)
eq(vim.bo.undofile, false)
eq(vim.bo.modeline, false)
eq(vim.bo.modifiable, false)
eq(vim.bo.readonly, true)
eq(api.nvim_buf_get_name(0), "rfc://7519")
eq(vim.bo.filetype, "rfc")
eq(vim.b.current_syntax, "rfc")
vim.cmd("RFC 7519 4.1.4")
eq(#calls, 1)
complete()
eq(line(), "4.1.4.  Detail")
local original_setreg = vim.fn.setreg
local copied
vim.fn.setreg = function(_, value)
  copied = value
  return 0
end
key("gy")
vim.fn.setreg = original_setreg
eq(copied, "https://www.rfc-editor.org/rfc/rfc7519.html#section-4.1.4")
eq(vim.fn.synIDattr(vim.fn.synID(row(), 1, 1), "name"), "rfcHeading")
local clean_row = row()
key("gc")
eq(vim.b.rfc_mode, "original")
eq(line(), "4.1.4.  Detail")
eq(row(), 22)
key("gc")
eq(row(), clean_row)
key("[[")
eq(line(), "4.1.  Registered")
key("]]")
eq(row(), clean_row)
key("<C-t>")
eq(line(), "4.1.  Registered")
key("gO")
eq(vim.bo.filetype, "qf")
eq(#vim.fn.getloclist(0), 7)
key("gg<CR>")
eq(line(), "1.  Beginning")
vim.cmd("lclose")
key("]m")
eq(vim.fn.expand("<cword>"), "MUST")
key("]m")
eq(vim.fn.expand("<cword>"), "SHOULD")
key("[m")
eq(vim.fn.expand("<cword>"), "MUST")
key("[r")
eq(vim.fn.expand("<cword>"), "RFC")
key("[r")
eq(vim.fn.expand("<cword>"), "RFC")
key("[r")
eq(vim.fn.expand("<cword>"), "RFC8725")
key("]r")
eq(vim.fn.expand("<cword>"), "RFC")
seek("Section 4.1.4 or")
key("<CR>")
eq(line(), "4.1.4.  Detail")
key("<C-t>")
eq(line(), "   See Section 4.1.4 or Appendix A.")
seek("Section 2")
key("<C-]>")
eq(vim.b.rfc_number, "8725")
complete()
eq(line(), "2.  Second")
key("<C-t>")
eq(vim.b.rfc_number, "7519")
eq(line(), "   See Section 2 of RFC 8725.")
eq(#calls, 2)
seek("Detail \\. \\. ")
key("<CR>")
eq(line(), "4.1.4.  Detail")
local opened
vim.ui.open = function(s)
  opened = s
  return {}
end
key("gx")
eq(opened, fetch.url("7519"))
eq(vim.fn.isdirectory(tmp), 0)
key("?")
eq(line():find("快捷鍵", 1, true) ~= nil, true)
key("q")
eq(vim.bo.filetype, "rfc")
key("gr")
complete(nil, "error 503")
eq(line(), "4.1.4.  Detail")
eq(messages[#messages]:match("503"), "503")
vim.cmd("RFC! 7519 A.1")
complete()
eq(line(), "A.1.  Example")
key("q")
eq(buf(), origin)
eq(api.nvim_buf_is_valid(first), false)
eq(rfc.clear("7519"), 1)
vim.ui.input = function(_, cb) cb("8725 2") end
vim.cmd("RFC")
vim.ui.input = original_input
eq(line(), "2.  Second")
eq(vim.b.rfc_number, "8725")
local first_win = api.nvim_get_current_win()
vim.cmd("vsplit")
vim.cmd("RFC 8725 4.1.4")
eq(line(), "4.1.4.  Detail")
key("gc")
eq(row(), 22)
eq(api.nvim_win_get_cursor(first_win)[1], 19)
key("q")
eq(api.nvim_get_current_win(), first_win)
key("q")
eq(buf(), origin)
local hidden = vim.o.hidden
vim.o.hidden = false
api.nvim_buf_set_lines(origin, 0, -1, false, { "keep my edits" })
vim.cmd("RFC 8725")
eq(#api.nvim_list_wins(), 2)
key("q")
eq(buf(), origin)
eq(line(), "keep my edits")
eq(vim.bo.modified, true)
vim.bo.modified = false
vim.o.hidden = hidden

-- Out-of-order completions must never replace a newer target.
vim.cmd("RFC 7519")
local stale = #callbacks
vim.cmd("RFC! 7519 2")
complete(stale)
eq(vim.b.rfc_status, "loading")
complete()
eq(line(), "2.  Second")
vim.cmd("RFC 99999")
key("q")
complete()
eq(buf(), origin)
eq(rfc.clear("99999"), 0)
vim.cmd("RFC 99999")
complete(nil, "HTTP 404")
eq(vim.b.rfc_status, "error")
eq(line():match("404"), "404")
key("q")
eq(rfc.clear("99999"), 0)

rfc.setup({ cache = "disk", cache_dir = tmp, language = "en", curl = vim.v.progpath })
vim.cmd("RFC 7519")
complete()
eq(vim.fn.filereadable(tmp .. "/rfc7519.txt"), 1)
key("q")
local before = #calls
vim.cmd("RFC 7519 2")
eq(#calls, before)
eq(line(), "2.  Second")
key("q")
vim.fn.writefile({ "keep" }, tmp .. "/other.txt")
vim.cmd("RFCCacheClear")
eq(vim.fn.filereadable(tmp .. "/other.txt"), 1)
eq(vim.fn.filereadable(tmp .. "/rfc7519.txt"), 0)
vim.fn.delete(tmp, "rf")

rfc.setup({ cache = "none", keymaps = { close = "Q", toggle = false }, curl = vim.v.progpath })
for _ = 1, 2 do
  vim.cmd("RFC 7519")
  complete()
  eq(vim.fn.maparg("gc", "n", false, true).buffer == 1, false)
  key("Q")
  eq(buf(), origin)
end
eq(#calls, before + 2)
rfc.setup({ curl = "rfc-nvim-missing-curl", language = "en" })
vim.cmd("RFC 7519")
eq(vim.b.rfc_status, "error")
eq(line():find("Cannot find curl", 1, true) ~= nil, true)
key("q")
eq(pcall(rfc.setup, { cache = "bad" }), false)
eq(pcall(rfc.setup, { keymaps = { close = "?" } }), false)
-- Search without a network connection or a third-party picker.
local xml = [[<rfc-index>
  <bcp-entry><doc-id>BCP225</doc-id><is-also><doc-id>RFC8725</doc-id></is-also></bcp-entry>
  <rfc-entry><doc-id>RFC7519</doc-id><title>JSON Web Token (JWT)</title></rfc-entry>
  <rfc-entry><doc-id>RFC8725</doc-id><title>JSON Web Token Best Current Practices</title>
    <keywords><kw>JWT</kw></keywords></rfc-entry>
  <rfc-entry><doc-id>RFC7797</doc-id><title>Payload &amp; Options</title>
    <abstract><p>JWTs</p><p>are covered</p></abstract></rfc-entry>
  <rfc-entry><doc-id>RFC0001</doc-id><title>Other &#x26; [tests]</title></rfc-entry>
</rfc-index>]]
local downloads = {}
local real_index = fetch.index
fetch.index = function(_, done)
  table.insert(downloads, done)
  return { kill = function() end }
end
rfc.setup({ language = "zh_TW", cache_dir = tmp, curl = vim.v.progpath })
vim.cmd("RFCSearch TLS")
vim.cmd("RFCSearch jwt")
eq(#downloads, 1)
downloads[1](xml)
eq(vim.bo.filetype, "rfcsearch")
eq(api.nvim_buf_line_count(0), 3)
eq(line(), "RFC 7519   JSON Web Token (JWT)")
key("j")
eq(line(), "RFC 8725   JSON Web Token Best Current Practices")
key("j")
eq(line(), "RFC 7797   Payload & Options")
key("q")
eq(buf(), origin)
eq(vim.fn.isdirectory(tmp), 0)
vim.ui.input = function(_, cb) cb("JSON token") end
vim.cmd("RFCSearch")
eq(api.nvim_buf_line_count(0), 2)
key("<Esc>")
vim.ui.input = function(_, cb) cb(nil) end
vim.cmd("RFCSearch")
eq(buf(), origin)
vim.ui.input = original_input
vim.cmd("RFCSearch [tests]")
eq(line(), "RFC 1      Other & [tests]")
key("q")
vim.cmd("RFCSearch no-such-item")
eq(messages[#messages]:find("no-such-item", 1, true) ~= nil, true)
eq(#downloads, 1)
vim.cmd("RFCSearch! jwt")
downloads[2](nil, "503")
eq(vim.bo.filetype, "rfcsearch")
eq(messages[#messages]:find("503", 1, true) ~= nil, true)
key("q")
vim.cmd("RFCSearch RFC 7519")
eq(api.nvim_buf_line_count(0), 1)
key("<CR>")
complete()
eq(vim.b.rfc_number, "7519")
eq(#api.nvim_list_wins(), 1)

-- One window, multiple reader buffers. Go all the way back to the editor.
local anchor = seek("Section 2 of RFC")
local cursor = api.nvim_win_get_cursor(0)
key("<C-]>")
complete()
eq(vim.b.rfc_number, "8725")
eq(line(), "2.  Second")
eq(#api.nvim_list_wins(), 1)
vim.cmd("RFCSearch JWT")
key("G<CR>")
complete()
eq(vim.b.rfc_number, "7797")
vim.cmd("RFCBack")
eq(vim.b.rfc_number, "8725")
eq(line(), "2.  Second")
key("<BS>")
eq(vim.b.rfc_number, "7519")
eq(row(), anchor)
eq(api.nvim_win_get_cursor(0), cursor)
key("<C-t>")
eq(buf(), origin)
eq(#api.nvim_list_wins(), 1)

-- A user may explicitly bind Ctrl-[ (Esc) to follow citations.
rfc.setup({ keymaps = { citation = "<C-[>" }, curl = vim.v.progpath })
vim.cmd("RFC 7519")
seek("Section 2 of RFC")
key("<C-[>")
eq(vim.b.rfc_number, "8725")
key("<C-t>")
eq(vim.b.rfc_number, "7519")
eq(api.nvim_win_get_cursor(0), cursor)
vim.cmd("RFCBack")
eq(buf(), origin)
eq(rfc.clear("index"), 1)
vim.cmd("RFCSearch jwt")
downloads[#downloads]("<html>error</html>")
eq(buf(), origin)
vim.cmd("RFCSearch jwt")
local stale_search = downloads[#downloads]
vim.cmd("RFCSearch! [tests]")
stale_search(xml)
eq(buf(), origin)
downloads[#downloads](xml)
eq(line(), "RFC 1      Other & [tests]")
key("q")
vim.cmd("RFCSearch! jwt")
vim.cmd("RFC 7519")
downloads[#downloads](xml)
eq(vim.bo.filetype, "rfc")
vim.cmd("RFCBack")
eq(buf(), origin)

rfc.setup({ cache = "disk", cache_dir = tmp, curl = vim.v.progpath })
vim.cmd("RFCSearch jwt")
downloads[#downloads](xml)
key("q")
eq(vim.fn.filereadable(tmp .. "/rfc-index.xml"), 1)
local n = #downloads
vim.cmd("RFCSearch jwt")
eq(#downloads, n)
eq(vim.bo.filetype, "rfcsearch")
key("q")
vim.cmd("RFCCacheClear index")
eq(vim.fn.filereadable(tmp .. "/rfc-index.xml"), 0)
vim.fn.delete(tmp, "rf")
rfc.setup({ cache = "none", cache_dir = tmp, curl = vim.v.progpath })
for _ = 1, 2 do
  vim.cmd("RFCSearch jwt")
  downloads[#downloads](xml)
  key("q")
end
eq(#downloads, n + 2)
eq(vim.fn.isdirectory(tmp), 0)
fetch.index = real_index

vim.system, vim.ui.open, vim.notify = original_system, original_open, original_notify
rfc.setup({ language = "zh_TW" })
vim.cmd("checkhealth rfc")
assert(vim.wait(3000, function() return api.nvim_buf_line_count(0) > 4 end))
local health = table.concat(api.nvim_buf_get_lines(0, 0, -1, false), "\n")
eq(health:find("已註冊 RFC 指令", 1, true) ~= nil, true)
eq(health:find("未啟用磁碟快取", 1, true) ~= nil, true)
vim.cmd("help rfc-keymaps")
eq(line():find("*rfc-keymaps*", 1, true) ~= nil, true)
print(("PASS  %d assertions on Neovim %s"):format(count, tostring(vim.version())))
