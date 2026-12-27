local api = vim.api
local M = {}
local max_rows = 16

local function history_matches(items, query)
  if query == "" then return items end
  local prefixes, rest = {}, {}
  for _, item in ipairs(items) do
    if vim.startswith(item.word, query) then
      prefixes[#prefixes + 1] = item
      if #prefixes == max_rows then return prefixes end
    else
      rest[#rest + 1] = item
    end
  end
  return vim.list_extend(prefixes, vim.fn.matchfuzzy(rest, query, { key = "word" }))
end

function M.open(input, items, complete_key, on_accept, on_close)
  local owner = api.nvim_get_current_win()
  local draft = api.nvim_buf_get_lines(input, 0, -1, false)
  local cursor = api.nvim_win_get_cursor(owner)
  local buffer = api.nvim_create_buf(false, true)
  api.nvim_buf_set_name(buffer, "termode://history/" .. input)
  local group = api.nvim_create_augroup("TermodeHistory" .. input, { clear = true })
  local win, query, matches, above
  local rank, count = 1, 0
  local menu = {}
  local saved_maps = {}
  local function bind(key, callback)
    saved_maps[key] = saved_maps[key] or vim.fn.maparg(key, "i", false, true)
    vim.keymap.set("i", key, callback, { buffer = input })
  end

  local function close()
    api.nvim_del_augroup_by_id(group)
    api.nvim_buf_call(input, function()
      for key, previous in pairs(saved_maps) do
        vim.keymap.del("i", key, { buffer = input })
        if previous.buffer == 1 then vim.fn.mapset(previous) end
      end
    end)
    if win and api.nvim_win_is_valid(win) then api.nvim_win_close(win, true) end
    api.nvim_buf_delete(buffer, { force = true })
    on_close()
  end

  local function render(step, by_rank)
    local pos = api.nvim_win_get_cursor(owner)
    local base = api.nvim_buf_get_lines(input, pos[1] - 1, pos[1], false)[1]:sub(1, pos[2])
    if base ~= query then
      query, rank = base, 1
      matches = history_matches(items, base)
    end
    local screen = vim.fn.screenpos(owner, pos[1], pos[2] + 1)
    local row, col = screen.row, screen.curscol
    local below = vim.o.lines - vim.o.cmdheight - row
    local wanted = math.min(max_rows, #matches)
    above = below < wanted and row - 1 > below
    count = math.max(0, math.min(wanted, above and row - 1 or below))
    if count == 0 then
      if win then api.nvim_win_close(win, true); win = nil end
      return
    end
    rank = math.min(rank, count)
    if step then
      rank = (rank - 1 + (above and not by_rank and -step or step)) % count + 1
    end
    local rows, width = {}, 1
    for i = 1, count do
      local word = matches[i].word
      rows[above and count - i + 1 or i] = word
      width = math.max(width, vim.fn.strdisplaywidth(word))
    end
    width = math.min(width, vim.o.columns)
    local config = { relative = "editor", row = above and row - 1 - count or row,
      col = math.min(col - 1, vim.o.columns - width), width = width, height = count,
      focusable = false, noautocmd = true, style = "minimal", border = "none", zindex = 100 }
    api.nvim_buf_set_lines(buffer, 0, -1, false, rows)
    if win and api.nvim_win_is_valid(win) then
      config.noautocmd = nil
      api.nvim_win_set_config(win, config)
    else
      win = api.nvim_open_win(buffer, false, config)
      vim.wo[win].wrap = false
      vim.wo[win].cursorline = true
      vim.wo[win].winhighlight = "Normal:Pmenu,NormalNC:Pmenu,CursorLine:PmenuSel"
    end
    api.nvim_win_set_cursor(win, { above and count - rank + 1 or rank, 0 })
  end

  function menu.move(step)
    render(step)
  end

  function menu.next()
    render(1, true)
  end

  function menu.accept()
    render()
    local choice = count > 0 and matches[rank]
    close()
    if choice then on_accept(choice.command) end
  end

  for _, key in ipairs(type(complete_key) == "table" and complete_key or { complete_key }) do
    if key then bind(key, menu.next) end
  end
  bind("<C-y>", menu.accept)
  bind("<C-e>", function()
    close()
    api.nvim_buf_set_lines(input, 0, -1, false, draft)
    api.nvim_win_set_cursor(owner, cursor)
  end)
  api.nvim_create_autocmd({ "TextChangedI", "CursorMovedI" }, { buffer = input, group = group, callback = function() render() end })
  api.nvim_create_autocmd({ "WinResized", "VimResized" }, { group = group, callback = function() render() end })
  api.nvim_create_autocmd({ "WinLeave", "InsertLeave", "BufLeave" },
    { buffer = input, group = group, callback = close })
  render()
  return menu
end

return M
