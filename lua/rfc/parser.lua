local M = {}

function M.number(value)
  local s = tostring(value):upper():gsub("^RFC%s*", ""):gsub("^0+", "")
  if s:match("^%d+$") and #s <= 8 then return s end
end

function M.section(value)
  local s = tostring(value):upper():gsub("^#", ""):gsub("^SECTION%-", ""):gsub("^APPENDIX%-", "")
  s = s:gsub("%.$", "")
  local first, rest = s:match("^([A-Z])(.*)$")
  if not first then first, rest = s:match("^(%d+)(.*)$") end
  if first and rest:gsub("%.%d+", "") == "" then return s end
end

local function heading(s)
  local key = s:match("^[Aa][Pp][Pp][Ee][Nn][Dd][Ii][Xx]%s+([A-Z][.%d]*)[.:]?%s+%S")
      or s:match("^(%d[%d%.]*)%s+%S")
      or s:match("^([A-Z]%.[%d%.]*)%s+%S")
      or s:match("^Appendix ([A-Z])%.?$")
  if key then return M.section(key) end
end

-- Page furniture is recognized at form feeds, not from arbitrary body text.
local function margins(lines, id)
  local skip, starts = {}, {}
  for i, s in ipairs(lines) do
    if s:find("\f", 1, true) then
      local prev = i - 1
      while prev > 0 and lines[prev]:match("^%s*$") do prev = prev - 1 end
      local footer = lines[prev] or ""
      if footer:match("%[[Pp]age%s+%d+%]%s*$")
          or footer:match("%-%s*[%divx]+%s*%-%s+RFC%s*#?%s*" .. id .. "%s*$") then
        skip[prev] = true
      end
      if not s:gsub("\f", ""):find("%S") then skip[i] = true end
      local j = i
      while lines[j] and not lines[j]:find("%S") do j = j + 1 end
      if lines[j] then
        local head = vim.trim(lines[j])
        if head:match("^RFC%s*#?%s*0*" .. id .. "%f[%D]%s%s+") then
          skip[j] = true
        elseif footer:match("RFC%s*#%s*" .. id .. "%s*$") then
          starts[head] = starts[head] or {}
          table.insert(starts[head], j)
        end
      end
    end
  end
  for _, rows in pairs(starts) do
    if #rows > 1 then
      for _, row in ipairs(rows) do skip[row] = true end
    end
  end
  local last = #lines
  while last > 0 and lines[last]:match("^%s*$") do last = last - 1 end
  if last > 0 and lines[last]:match("%[[Pp]age%s+%d+%]%s*$") then skip[last] = true end
  return skip
end

local function project(raw, skip, mode)
  local lines, source = {}, {}
  local blank
  for i, s in ipairs(raw) do
    if mode == "original" then
      lines[i], source[i] = s, i
    elseif not skip[i] then
      s = s:gsub("\f", "")
      if s:find("%S") then
        if blank then
          lines[#lines + 1], source[#source + 1] = "", blank
          blank = nil
        end
        lines[#lines + 1], source[#source + 1] = s, i
      elseif #lines > 0 then
        blank = blank or i
      end
    end
  end
  return lines, source
end

-- Index document locations in display order. Columns are zero-based byte offsets.
local words = { MUST = true, SHOULD = true, MAY = true }
local function index_line(doc, row, s)
  if s:find("[Rr][Ff][Cc]") then
    for a, digits, b in s:gmatch("()%f[%w][Rr][Ff][Cc]%s*#?%s*(%d+)%f[%W]()") do
      local id = M.number(digits)
      if id then
        table.insert(doc.refs, { row = row, col = a - 1, stop = b - 2, id = id })
      end
    end
  end
  if not s:find("[MS]") then return end
  for a, word in s:gmatch("()%f[%w_](%u+)%f[^%w_]") do
    if words[word] then table.insert(doc.keywords, { row = row, col = a - 1 }) end
  end
end

function M.parse(text, id, mode)
  local raw = vim.split(text:gsub("^\239\187\191", ""):gsub("\r\n?", "\n"):gsub("\n$", ""), "\n", { plain = true })
  local skip = margins(raw, id)
  local lines, source = project(raw, skip, mode)
  local doc = { lines = lines, source = source, sections = {}, by_id = {}, refs = {}, keywords = {} }
  -- Some early RFCs indent the whole document, including section headings.
  local indent
  for _, s in ipairs(lines) do
    local pad = s:match("^( *)1%.?%s+%S")
    if pad and (#pad == 0 or #pad >= 5) and not s:find("%.%s*%.%s*%.") and (not indent or #pad < #indent) then
      indent =
          pad
    end
  end
  indent = indent or ""
  for row, s in ipairs(lines) do
    if not skip[source[row]] then
      if s:sub(1, #indent) == indent and not s:find("%.%s*%.%s*%.%s*%.") then
        local title = s:sub(#indent + 1)
        local key = heading(title)
        if key and not doc.by_id[key] then
          local item = { row = row, col = #indent, key = key, title = title }
          doc.by_id[key] = item
          table.insert(doc.sections, item)
        end
      end
      index_line(doc, row, s)
    end
  end
  return doc
end

function M.display_row(doc, raw)
  local lo, hi = 1, #doc.source
  while lo < hi do
    local mid = math.floor((lo + hi) / 2)
    if doc.source[mid] < raw then lo = mid + 1 else hi = mid end
  end
  return lo
end

function M.current(doc, row)
  for i = #doc.sections, 1, -1 do
    local h = doc.sections[i]
    if h.row <= row then return h.key end
  end
end

-- Resolve the nearest span, including the brackets of [RFC1234].
-- Combine "Section 2 of RFC 1234" and "[RFC1234], Section 2" into one link.
function M.target(doc, row, col, citation_only)
  local line = doc.lines[row]
  local upper = line:upper()
  local candidates, sections = {}, {}
  for _, word in ipairs({ "SECTION", "APPENDIX" }) do
    for a, token, b in upper:gmatch("()%f[%a]" .. word .. "%s+([%dA-Z][%d%.]*)()") do
      local key = M.section(token)
      if key and not upper:sub(b, b):match("%w") then
        table.insert(sections, { start = a, stop = b - 1, section = key })
      end
    end
  end
  for _, ref in ipairs(doc.refs) do
    if ref.row > row then break end
    if ref.row == row then
      local a, b = ref.col + 1, ref.stop + 1
      if line:sub(a - 1, a - 1) == "[" then a = a - 1 end
      if line:sub(b + 1, b + 1) == "]" then b = b + 1 end
      local link = { start = a, stop = b, id = ref.id }
      for _, sec in ipairs(sections) do
        if sec.stop < a and upper:sub(sec.stop + 1, a - 1):match("^%s+OF%s+$") then
          link.start, link.section, sec.used = sec.start, sec.section, true
        elseif sec.start > b and upper:sub(b + 1, sec.start - 1):match("^%s*,?%s*$") then
          link.stop, link.section, sec.used = sec.stop, sec.section, true
        end
      end
      table.insert(candidates, link)
    end
  end
  if not citation_only then
    for _, sec in ipairs(sections) do
      if not sec.used then table.insert(candidates, sec) end
    end
    local key = heading(vim.trim(line))
    if key and doc.by_id[key] and doc.by_id[key].row ~= row then
      local start = line:find("%S")
      table.insert(candidates, { start = start, stop = start + #key, section = key })
    end
    for a, token, b in line:gmatch("()%f[%w]([%dA-Z]%.[%d%.]+)()") do
      local k = M.section(token)
      if k and doc.by_id[k] and col + 1 >= a and col + 1 < b then
        table.insert(candidates, { start = a, stop = b - 1, section = k })
      end
    end
  end
  local best, distance
  for _, c in ipairs(candidates) do
    local d = math.max(c.start - col - 1, col + 1 - c.stop, 0)
    if not distance or d < distance then best, distance = c, d end
  end
  return best
end

return M
