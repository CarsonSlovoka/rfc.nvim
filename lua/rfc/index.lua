-- Parse the fields used by the reader, never resolving DTDs or external entities.
local M = {}
local entities = { amp = "&", lt = "<", gt = ">", quot = '"', apos = "'" }

local function decode(key)
  local n = tonumber(key:match("^#(%d+)$") or "")
      or tonumber(key:match("^#[xX](%x+)$") or "", 16)
  if n and n >= 32 and n <= 0x10ffff and (n < 0xd800 or n > 0xdfff) then
    return vim.fn.nr2char(n)
  end
  return entities[key]
end

local function clean(s)
  if not s then return "" end
  s = s:gsub("<[^>]*>", " "):gsub("&([#%w]+);", decode)
  return vim.trim((s:gsub("%s+", " ")))
end

local function entry(chunk)
  local id = chunk:match("<doc%-id>%s*RFC0*([1-9]%d*)%s*</doc%-id>")
  local title = clean(chunk:match("<title>(.-)</title>"))
  if not id or #id > 8 or title == "" or title:lower() == "not issued" then return end
  local keywords = clean(chunk:match("<keywords>(.-)</keywords>"))
  local abstract = clean(chunk:match("<abstract>(.-)</abstract>"))
  return {
    id = id,
    title = title,
    lower = title:lower(),
    keywords = keywords:lower(),
    abstract = abstract:lower()
  }
end

-- Yield between batches so the initial XML parse does not freeze the editor.
function M.parse(xml, done)
  if type(xml) ~= "string" or not xml:find("<rfc%-index[%s>]")
      or not xml:find("</rfc%-index>%s*$") then
    return done(nil)
  end
  local rows, start = {}, 1
  local function batch()
    local deadline = vim.uv.hrtime() + 6000000
    repeat
      local _, a = xml:find("<rfc-entry>", start, true)
      if not a then return done(#rows > 0 and rows or nil) end
      local b, last = xml:find("</rfc-entry>", a + 1, true)
      if not b then return done(nil) end
      local item = entry(xml:sub(a + 1, b - 1))
      if item then rows[#rows + 1] = item end
      start = last + 1
    until vim.uv.hrtime() > deadline
    vim.schedule(batch)
  end
  batch()
end

local function has(s, term)
  return s:find(term, 1, true) ~= nil
end

local function rank(item, query, terms, id)
  if id then return item.id == id and 1 or nil end
  local title = item.lower
  if title == query or title:sub(- #query - 2) == "(" .. query .. ")" then return 1 end
  if has(title, query) then return 2 end
  local score = 3
  for _, term in ipairs(terms) do
    if not has(title, term) then
      if has(item.keywords, term) then
        score = math.max(score, 4)
      elseif has(item.abstract, term) then
        score = 5
      else
        return
      end
    end
  end
  return score
end

function M.find(rows, query)
  local q = vim.trim(query:lower()):gsub("%s+", " ")
  if q == "" then return {} end
  local terms = vim.split(q, " ", { plain = true })
  local id = require("rfc.parser").number(q)
  local buckets = { {}, {}, {}, {}, {} }
  for _, item in ipairs(rows) do
    local score = rank(item, q, terms, id)
    if score then table.insert(buckets[score], item) end
  end
  local result = {}
  for _, items in ipairs(buckets) do
    table.sort(items, function(a, b)
      if #a.title ~= #b.title then return #a.title < #b.title end
      return tonumber(a.id) < tonumber(b.id)
    end)
    vim.list_extend(result, items)
  end
  return result
end

return M
