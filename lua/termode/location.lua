local api = vim.api
local M = {}

local function positive(value)
  local n = tonumber(value)
  if n and n > 0 then return n end
end

function M.file_location(path)
  -- A literal filename containing colons takes precedence over a position.
  if not path:find(":", 1, true) or vim.uv.fs_stat(path) then return path end
  local file, row, col = path:match("^(.*[^/]):(%d+):(%d+)$")
  if not file then
    file, row = path:match("^(.*[^/]):([^/:]*)$")
    if not file then return path end
    row = row:match("^%d+$")
  end
  local line = positive(row)
  return file, line, line and positive(col)
end

local quoted = [=[(["'`])(.-)%1]=]
-- Start only at a token boundary, so long words are scanned once.
local path_char = [=[[^%z%s"'`:,;()%[%]{}<>=]]=]
local bare = "%f" .. path_char .. path_char .. "+%.[%w_+%-]+"

local function position(text, start)
  -- Don't borrow coordinates from the next file in a diagnostic.
  local stop = math.min(text:find(bare, start) or #text + 1, text:find(quoted, start) or #text + 1)
  local tail = text:sub(start, stop - 1):lower()
  local row
  for label, number in tail:gmatch("%f[%a](%a+)%s*(%d+)") do
    if label == "line" or label == "l" then
      if row then break end
      row = positive(number)
    elseif row and (label == "column" or label == "col" or label == "c") then
      return row, positive(number)
    end
  end
  return row
end

function M.selected_location(text, cwd)
  text = vim.trim(text)
  local function resolve(path, after)
    if path == "" or path:find("%c") then return end
    if vim.startswith(path, "~/") then
      path = vim.fn.expand("~") .. path:sub(2)
    elseif not vim.startswith(path, "/") then
      if not cwd then return end
      path = cwd .. "/" .. path
    end
    if after then
      local suffix = text:match("^:%d+:%d+", after) or text:match("^:%d+", after)
      if suffix and not text:match("^%.%d", after + #suffix) then path = path .. suffix end
    end
    -- The shell command tolerates invalid suffixes. In prose they may be a diagnostic.
    local file, row, col = path
    if path:match(":%d+$") then file, row, col = M.file_location(path) end
    local stat = vim.uv.fs_stat(file)
    if not stat or stat.type ~= "file" then return end
    if after and not row then row, col = position(text, after) end
    return file, row, col
  end

  -- Exact selections can contain spaces, punctuation or no extension at all.
  local file, row, col = resolve(text)
  if file then return file, row, col end
  for _, path, after in text:gmatch(quoted .. "()") do
    file, row, col = resolve(path, after)
    if file then return file, row, col end
  end
  for path, after in text:gmatch("(" .. bare .. ")()") do
    file, row, col = resolve(path, after)
    if file then return file, row, col end
  end
end

function M.open(file, row, col)
  local buf = vim.fn.bufadd(file)
  vim.bo[buf].buflisted = true
  vim.cmd.sbuffer({ args = { tostring(buf) }, mods = { tab = vim.fn.tabpagenr() } })
  if not row then return end
  row = math.min(row, api.nvim_buf_line_count(buf))
  local offset = 0
  if col then
    local line = vim.fn.getline(row)
    if line ~= "" then offset = vim.fn.byteidx(line, math.min(col, vim.fn.strchars(line, true)) - 1) end
  end
  api.nvim_win_set_cursor(0, { row, offset })
end

return M
