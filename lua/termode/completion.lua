local api, uv = vim.api, vim.uv
local M = {}
local scripts = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h:h") .. "/shell"

local function read(path)
  local file = io.open(path, "rb")
  if not file then return end
  local value = file:read("*a")
  file:close()
  return value
end

-- Supply Bash completion functions with words, without evaluating the draft.
local function bash_context(left, right)
  local line, point = left .. right, #left + 1
  local words, token, quote, start = {}, "", nil, 1
  local head, open_quote, prefix, index
  local i = 1
  while i <= #line + 1 do
    if i == point then
      head, open_quote, prefix, index = left:sub(1, start - 1), quote or "", token, #words
    end
    if i > #line then break end
    local c, next_char = line:sub(i, i), line:sub(i + 1, i + 1)
    if c == "\\" and quote ~= "'" and next_char ~= "" and i + 1 ~= point
      and (not quote or next_char:match('[\\"$`\n]')) then
      i = i + 1
      if next_char ~= "\n" then token = token .. next_char end
    elseif quote then
      if c == quote then quote = nil else token = token .. c end
    elseif c == "'" or c == '"' then
      quote = c
    elseif c:match("[;&|\n]") then
      if i >= point then break end
      words, token, start = {}, "", i + 1
    elseif c:match("%s") then
      if i > start or i == point then words[#words + 1] = token end
      token, start = "", i + 1
    else
      token = token .. c
    end
    i = i + 1
  end
  if i > start or #words == index then words[#words + 1] = token end
  local context = { head, open_quote, prefix, tostring(index) }
  vim.list_extend(context, words)
  return context
end

local function popup(choices, prefix, left, right, buf, group, apply)
  local previous = left:sub(1, #left - #prefix)
  local start = prefix:find("%S*$") - 1
  local items, edits = {}, {}
  for _, choice in ipairs(choices) do
    local line = choice.left:match("([^\n]*)$")
    while start > 0 and prefix:sub(1, start) ~= line:sub(1, start) do
      start = start - 1
    end
  end
  -- complete() inserts from a byte column on the current line.
  while start > 0 and (prefix:byte(start + 1) or 0) >= 128
    and prefix:byte(start + 1) < 192 do start = start - 1 end
  for i, choice in ipairs(choices) do
    local line = choice.left:match("([^\n]*)$")
    local word = line:sub(start + 1)
    items[i] = { word = word, abbr = vim.trim(word), dup = 1, empty = 1, user_data = i }
    if choice.left ~= previous .. line or choice.right ~= right then edits[i] = choice end
  end
  if next(edits) then
    -- Some shell rules also rewrite text outside the popup's insertion range.
    api.nvim_create_autocmd("CompleteDone", { group = group, buffer = buf, once = true,
      callback = function()
        local edit = edits[tonumber(vim.v.completed_item.user_data)]
        if edit and vim.v.event.reason == "accept" then apply(edit) end
      end })
  end
  vim.fn.complete(start + 1, items)
end

function M.attach(s, key, group, history_key)
  if (not key and not history_key) or (s.name ~= "bash" and s.name ~= "zsh") then return end
  local shell = s.name
  local dir = vim.fn.tempname()
  assert(vim.fn.mkdir(dir, "", 448) == 1, "Termode: could not create completion directory")
  local serial = 0
  api.nvim_create_autocmd("BufWipeout", { group = group, buffer = s.input, callback = function()
    serial = serial + 1
    vim.fn.delete(dir, "rf")
  end })

  require("termode.map")("i", key, function()
    if vim.fn.pumvisible() == 1 then
      api.nvim_feedkeys(vim.keycode("<C-n>"), "in", false)
      return
    end
    local win = api.nvim_get_current_win()
    local pos = api.nvim_win_get_cursor(win)
    local tick = api.nvim_buf_get_changedtick(s.input)
    local lines = api.nvim_buf_get_lines(s.input, 0, -1, false)
    local row, col = pos[1], pos[2]
    local left = table.concat(lines, "\n", 1, row - 1)
    if row > 1 then left = left .. "\n" end
    left = left .. lines[row]:sub(1, col)
    local right = lines[row]:sub(col + 1)
    if row < #lines then right = right .. "\n" .. table.concat(lines, "\n", row + 1) end
    serial = serial + 1
    local id = serial
    local base = dir .. "/" .. id
    local function current()
      return serial == id and api.nvim_get_current_win() == win and api.nvim_get_current_buf() == s.input
        and api.nvim_buf_get_changedtick(s.input) == tick and vim.deep_equal(pos, api.nvim_win_get_cursor(win))
    end
    local function apply(choice)
      local updated = vim.split(choice.left .. choice.right, "\n", { plain = true })
      local before = vim.split(choice.left, "\n", { plain = true })
      api.nvim_buf_set_lines(s.input, 0, -1, false, updated)
      api.nvim_win_set_cursor(win, { #before, #before[#before] })
    end
    local request = { left, right }
    if shell == "bash" then
      vim.list_extend(request, bash_context(left, right))
    end
    local file = assert(io.open(base .. ".in", "wb"))
    file:write(table.concat(request, "\0"), "\0")
    file:close()

    local sent, deadline = false, uv.now() + 4000
    local function poll()
      local response = read(base .. ".out")
      if not current() or uv.now() >= deadline or response then
        os.remove(base .. ".in")
        os.remove(base .. ".out")
        if not current() or api.nvim_get_mode().mode:sub(1, 1) ~= "i" then return end
        if not response then
          vim.notify("Termode: shell completion unavailable", vim.log.levels.INFO)
          return
        end
        local choices, seen = {}, {}
        for first, last in response:gmatch("([^%z]*)%z([^%z]*)%z") do
          if not seen[first .. "\0" .. last] then
            seen[first .. "\0" .. last] = true
            choices[#choices + 1] = { left = first, right = last }
          end
        end
        if #choices == 1 then apply(choices[1])
        elseif #choices > 1 then
          popup(choices, lines[row]:sub(1, col), left, right, s.input, group, apply)
        end
        return
      end
      if not sent then
        local fifo = (read(dir .. "/ready") or ""):match("^(request[.%d]*)\n$")
        if fifo then
          local fd = uv.fs_open(dir .. "/" .. fifo, uv.constants.O_WRONLY + uv.constants.O_NONBLOCK, 0)
          if fd then
            sent = uv.fs_write(fd, id .. "\n", -1) ~= nil
            uv.fs_close(fd)
          end
        end
      end
      vim.defer_fn(poll, 20)
    end
    poll()
  end, s.input)

  local env = { TERMODE_BRIDGE_DIR = dir, TERMODE_HISTORY_SEARCH = history_key and "1" or "",
    TERMODE_SHELL_COMPLETE = key and "1" or "" }
  if shell == "bash" then
    env.TERMODE_BASH_INIT = scripts .. "/completion.bash"
  else
    env.TERMODE_BRIDGE_SCRIPT = scripts .. "/completion.zsh"
    env.TERMODE_ORIGINAL_ZDOTDIR = vim.env.ZDOTDIR or ""
    env.TERMODE_ORIGINAL_ZDOTDIR_SET = vim.env.ZDOTDIR and "1" or ""
    env.ZDOTDIR = scripts .. "/zsh"
  end
  return env
end

return M
