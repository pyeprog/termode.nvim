local api = vim.api
local session = require("termode.session")
local map = require("termode.map")
local M = {}
local supported_layouts = { "vertical", "horizontal", "float", "tab" }
local config = { open_command = "e", shell_args = { "-l" }, layouts = supported_layouts, toggle_key = "<leader>tt", focus_key = "<leader>ti", submit_key = { "<CR>", "<C-s>" },
  complete_key = "<Tab>", newline_key = "<S-CR>", show_hints = true, force_close_terminal = true, float_width = 0.8, float_height = 0.8, help_key = "<leader>t?",
  shell_highlight = "#FFAF00", -- Selected shell background (#RRGGBB), or false to disable.
  switch_key = "<leader>ts", new_key = "<leader>tn", close_key = "<leader>tx",
  prev_key = "<leader>t<", next_key = "<leader>t>",
  jump_key = "<leader>tj", sync_cwd = true,
  new_file_dir_key = "<leader>tf", rename_key = "<leader>tr", renumber_key = "<leader>t#", layout_key = "<leader>tl",
  interact_key = "<leader>tI", input_interact_key = "<M-i>", leave_interact_key = "<C-[>",
  output_focus_keys = { "i", "a", "A", "o", "O", "s" }, output_interact_key = "I",
  output_open_file_key = "<CR>",
  output_change_keys = { "cc", "C", "S", "r", "R" }, output_delete_keys = { "dd", "D" },
  history_search_key = "<M-r>", history_prev_keys = { "<C-p>", "<Up>" }, history_next_keys = { "<C-n>", "<Down>" }, interrupt_key = "<C-c>" }
local sessions, tabs = {}, {}
local group = api.nvim_create_augroup("Termode", { clear = true })
local last_id = 1
local selection_count = 0
local selected_layout = config.layouts[1]
local splits_open = false

local commands = {
  { "layout_key", "TermodeLayout" }, { "rename_key", "TermodeRename" },
  { "renumber_key", "TermodeRenumber" }, { "help_key", "TermodeHelp" },
  { "new_key", "TermodeNew" }, { "new_file_dir_key", "TermodeNew %:p:h" }, { "close_key", "TermodeClose", " [id|name ...]" },
  { "prev_key", "TermodePrev" }, { "next_key", "TermodeNext" },
  { "vertical_key", "TermodeLayout vertical" }, { "horizontal_key", "TermodeLayout horizontal" },
  { "float_key", "TermodeLayout float" }, { "tab_key", "TermodeLayout tab" },
}

local display_names = { ["<cr>"] = "Enter", ["<enter>"] = "Enter", ["<s-cr>"] = "Shift-Enter", ["<s-enter>"] = "Shift-Enter" }

local function key_names(keys, fallback)
  if not keys then return fallback or "" end
  local names = {}
  for _, key in ipairs(type(keys) == "table" and keys or { keys }) do
    names[#names + 1] = display_names[key:lower()] or key
  end
  return #names > 0 and table.concat(names, " / ") or fallback or ""
end

local function find_page(tab)
  if tabs[tab] then return tabs[tab] end
  for _, p in pairs(tabs) do
    if p.view == tab then return p end
  end
end

local function page()
  local tab = api.nvim_get_current_tabpage()
  local p = find_page(tab)
  if p then return p end
  tabs[tab] = { used = {} }
  return tabs[tab]
end

local function ids()
  local result = vim.tbl_keys(sessions)
  table.sort(result)
  return result
end

local function set_shell_highlight(color)
  if color == false then return end
  assert(type(color) == "string" and color:match("^#%x%x%x%x%x%x$"), "shell_highlight must be #RRGGBB or false")
  local r, g, b = tonumber(color:sub(2, 3), 16), tonumber(color:sub(4, 5), 16), tonumber(color:sub(6, 7), 16)
  local light = (299 * r + 587 * g + 114 * b) >= 128000
  -- Approximate the background on the standard 256-color terminal cube.
  local function cube(channel)
    return channel < 48 and 0 or math.max(1, math.floor((channel - 35) / 40))
  end
  api.nvim_set_hl(0, "TermodeSelectedShell", {
    bg = color, fg = light and "#000000" or "#FFFFFF",
    ctermbg = 16 + 36 * cube(r) + 6 * cube(g) + cube(b), ctermfg = light and 16 or 231,
  })
end

set_shell_highlight(config.shell_highlight)
api.nvim_create_autocmd("ColorScheme", { group = group, callback = function()
  set_shell_highlight(config.shell_highlight)
end })

local draft_prefix = [[%{%v:lnum == line('.') && v:virtnum == 0 ? '%#Special#❯' : '%#Comment#│'%} ]]

local function session_label(s)
  local path = vim.fs.normalize(s.cwd, { expand_env = false })
  return s.label or (path == vim.uv.os_homedir() and "~") or (path == "/" and "/") or vim.fs.basename(path)
end

local function refresh()
  for _, p in pairs(tabs) do
    if sessions[p.id] and p.wins and api.nvim_win_is_valid(p.wins.output) and api.nvim_win_is_valid(p.wins.input) then
      local output_focused = api.nvim_get_current_win() == p.wins.output
      local interactive = output_focused and api.nvim_get_mode().mode == "t"
      vim.wo[p.wins.input][0].statuscolumn = output_focused and "%#Comment#│ " or draft_prefix
      local names = {}
      for _, id in ipairs(ids()) do
        local text = ("[%d:%s]"):format(id, session_label(sessions[id]):gsub("%%", "%%%%"))
        if id == p.id and config.shell_highlight then
          text = "%#TermodeSelectedShell#" .. text .. "%*"
        end
        names[#names + 1] = "%" .. id .. "@v:lua.TermodeClick@" .. text .. "%T"
      end
      local path = vim.fn.fnamemodify(sessions[p.id].cwd, ":~")
      local divider = "%<" .. path:gsub("%%", "%%%%") .. " %=" .. table.concat(names, "   ")
      local help = config.show_hints and ("%=help: " .. key_names(config.help_key, ":TermodeHelp"):gsub("%%", "%%%%")) or " "
      local footer = (interactive and "interactive" or "") .. help
      local winbar = p.layout == "float" or vim.o.laststatus == 3
      if vim.o.laststatus == 3 then
        vim.wo[p.wins.output][0].statusline = footer
      else
        vim.wo[p.wins.output][0].statusline = winbar and "" or divider
      end
      vim.wo[p.wins.input][0].statusline = footer
      if winbar and vim.wo[p.wins.input].winbar == "" and api.nvim_win_get_height(p.wins.input) == 1 then
        api.nvim_win_set_height(p.wins.input, 2)
      end
      vim.wo[p.wins.input].winbar = winbar and divider or ""
    end
  end
end

api.nvim_create_autocmd("WinEnter", { group = group, callback = refresh })
api.nvim_create_autocmd("ModeChanged", { group = group, pattern = { "*:t", "t:*" }, callback = refresh })
api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, { group = group, pattern = "termode://input/*",
  callback = function() api.nvim__redraw({ win = api.nvim_get_current_win(), statuscolumn = true }) end })
api.nvim_create_autocmd("OptionSet", { group = group, pattern = "laststatus", callback = refresh })

local function has_editor(tab, wins)
  return vim.iter(api.nvim_tabpage_list_wins(tab)):any(function(win)
    return not vim.tbl_contains(wins, win) and api.nvim_win_get_config(win).relative == ""
  end)
end

local function hide(p)
  local wins = p.wins
  local view = p.view
  local in_view = view == api.nvim_get_current_tabpage()
  if not wins then return end
  if not view and #api.nvim_list_tabpages() == 1 and not has_editor(0, wins) then
    vim.cmd("topleft new")
  end
  p.wins, p.view = nil, nil
  if in_view then
    if p.code and api.nvim_win_is_valid(p.code) then
      api.nvim_set_current_win(p.code)
    elseif #api.nvim_list_tabpages() == 1 then
      vim.cmd.tabnew()
      tabs[api.nvim_get_current_tabpage()] = p
    end
  end
  for _, win in ipairs({ wins.input, wins.output }) do
    if api.nvim_win_is_valid(win) then api.nvim_win_close(win, true) end
  end
  if not view and p.code and api.nvim_win_is_valid(p.code) and api.nvim_win_get_tabpage(p.code) == api.nvim_get_current_tabpage() then
    api.nvim_set_current_win(p.code)
  end
end

local function hide_all()
  splits_open = false
  local current = find_page(api.nvim_get_current_tabpage())
  for _, p in pairs(tabs) do
    if p ~= current then hide(p) end
  end
  if current then hide(current) end
end

local function terminal_page()
  for _, p in pairs(tabs) do
    if p.view and api.nvim_tabpage_is_valid(p.view) then return p end
  end
end

local termode_tabline = "%!v:lua.require'termode'.tabline()"

function M.tabline()
  local items = {}
  for nr, tab in ipairs(api.nvim_list_tabpages()) do
    local label = vim.t[tab].termode_title
    if not label then
      local buf = api.nvim_win_get_buf(api.nvim_tabpage_get_win(tab))
      local name = vim.fn.bufname(buf)
      local wins = api.nvim_tabpage_list_wins(tab)
      local modified = vim.iter(wins):any(function(win) return vim.bo[api.nvim_win_get_buf(win)].modified end)
      label = (#wins > 1 and tostring(#wins) .. " " or "") .. (modified and "+ " or "")
        .. (name == "" and "[No Name]" or vim.fn.pathshorten(vim.fn.fnamemodify(name, ":~:.")))
    end
    local hl = tab == api.nvim_get_current_tabpage() and "TabLineSel" or "TabLine"
    items[#items + 1] = ("%%#%s#%%%dT %s %%T"):format(hl, nr, label:gsub("%%", "%%%%"))
  end
  return table.concat(items) .. "%#TabLineFill#%=%999X X %X"
end

-- Keep the terminal windows, but bind their directory and return target to the caller.
local function adopt_view(p, win)
  local previous = terminal_page()
  if not previous then return end
  if previous ~= p then
    if tabs[previous.view] == previous then tabs[previous.view] = nil end
    p.wins, p.view, p.layout = previous.wins, previous.view, "tab"
    previous.wins, previous.view = nil, nil
  end
  p.code = win
end

local function split(buf, placement, size)
  vim.cmd(placement == "tab" and "tab split" or (placement .. " " .. (size or "") .. "split"))
  api.nvim_win_set_buf(0, buf)
  local win = api.nvim_get_current_win()
  local wo = vim.wo[win]
  wo.signcolumn = "no"
  wo.foldcolumn, wo.winbar, wo.statusline = "0", "", " "
  wo.winfixheight, wo.winfixwidth = false, false
  return win
end

-- The outer dimensions include the border and the input's one-row divider.
local function float_geometry()
  local available = math.max(5, vim.o.lines - vim.o.cmdheight - (vim.o.laststatus == 3 and 1 or 0))
  local height = math.max(5, math.floor(available * config.float_height))
  local width = math.max(3, math.floor(vim.o.columns * config.float_width))
  return math.floor((available - height) / 2), math.floor((vim.o.columns - width) / 2), width - 2, height - 3
end

local function place_float(win, row, col, width, height)
  local old = api.nvim_win_get_config(win)
  if old.row ~= row or old.col ~= col or old.width ~= width or old.height ~= height then
    api.nvim_win_set_config(win, { relative = "editor", row = row, col = col, width = width, height = height })
  end
end

local function resize_input(p)
  local w = p.wins
  local height = api.nvim_win_get_height(w.input)
  local bar_rows = (p.layout == "float" or vim.o.laststatus == 3) and 1 or 0
  local total = height - bar_rows + api.nvim_win_get_height(w.output)
  local row, col, width
  if p.layout == "float" then
    row, col, width, total = float_geometry()
    if api.nvim_win_get_width(w.input) ~= width then api.nvim_win_set_width(w.input, width) end
  end
  local limit = math.max(1, math.floor(total / 2))
  local rows = api.nvim_win_text_height(w.input, { max_height = limit + 1 }).all
  local target = math.max(1, math.min(rows, limit))
  if p.layout == "float" then
    place_float(w.output, row, col, width, total - target)
    place_float(w.input, row + 1 + total - target, col, width, target + 1)
  elseif height ~= target + bar_rows then
    api.nvim_win_set_height(w.input, target + bar_rows)
  end
  -- Enter can scroll the old one-line window before TextChangedI grows it.
  if rows <= target then
    api.nvim_win_call(w.input, function()
      local view = vim.fn.winsaveview()
      if view.topline > 1 or view.skipcol > 0 then
        vim.fn.winrestview({ topline = 1, skipcol = 0 })
      end
    end)
  end
end

local function bind_keys(s)
  local function redirect()
    M.focus(s.id)
  end
  local function clear_command()
    -- Move to the end first so the shell also erases text after its cursor.
    vim.fn.chansend(s.job, vim.keycode("<C-e><C-u>"))
  end
  map("n", config.output_delete_keys, clear_command, s.output)
  map("n", config.output_change_keys, function()
    clear_command()
    redirect()
  end, s.output)
  for _, key in ipairs({ "p", "P" }) do
    map("n", key, function()
      local reg, count = vim.v.register, vim.v.count1
      api.nvim_set_current_win(page().wins.input)
      local tick = api.nvim_buf_get_changedtick(s.input)
      vim.cmd.normal({ args = { '"' .. reg .. (reg == "=" and "\r" or "") .. count .. key }, bang = true })
      if api.nvim_buf_get_changedtick(s.input) ~= tick then
        local edge = key == "p" and "`[" or "`]"
        vim.cmd.normal({ args = { edge }, bang = true, mods = { keepjumps = true } })
      end
    end, s.output)
  end
  map("n", config.output_focus_keys, redirect, s.output)
  local function interact() M.interact(s.id) end
  map("n", config.output_interact_key, interact, s.output)
  map({ "n", "i" }, config.input_interact_key, interact, s.input)
  map("t", config.leave_interact_key, [[<C-\><C-n>]], s.output)
end

local function open_windows(layout, s)
  if layout == "float" then
    local row, col, width, total = float_geometry()
    local function open(buf, y, height, border)
      return api.nvim_open_win(buf, false, {
        relative = "editor", row = y, col = col, width = width, height = height,
        style = "minimal", border = border,
      })
    end
    return {
      output = open(s.output, row, total - 1, { "╭", "─", "╮", "│", "", "", "", "│" }),
      input = open(s.input, row + total, 2, { "", "", "", "│", "╯", "─", "╰", "│" }),
    }
  end
  local vertical = layout == "vertical"
  local output = split(s.output, vertical and "botright vertical" or (layout == "tab" and "tab" or "botright"))
  if layout == "horizontal" then
    local top = api.nvim_win_get_position(output)[1]
    for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
      if api.nvim_win_get_config(win).relative == "" then
        top = math.min(top, api.nvim_win_get_position(win)[1])
      end
    end
    local bottom = api.nvim_win_get_position(output)[1] + api.nvim_win_get_height(output)
    local height = math.floor((bottom - top) / 2)
    api.nvim_win_set_height(output, height)
  end
  local input = split(s.input, "belowright", 1)
  vim.wo[input].winfixheight = true
  if vertical then api.nvim_win_set_width(output, math.floor(vim.o.columns / 2)) end
  return { output = output, input = input }
end

local function file_directory()
  local p = page()
  local win = api.nvim_get_current_win()
  if p.wins and vim.tbl_contains(p.wins, win) then win = p.code end
  if win and api.nvim_win_is_valid(win) then
    local buf = api.nvim_win_get_buf(win)
    local name = api.nvim_buf_get_name(buf)
    if vim.bo[buf].buftype == "" and name ~= "" and not name:match("^%a[%w+.-]*://") then
      return vim.fs.dirname(name)
    end
  end
end

local open_script = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h:h") .. "/shell/open-file"

local function attach_open_command(s, name)
  local dir = vim.fn.tempname()
  assert(vim.fn.mkdir(dir, "", 448) == 1, "Termode: could not create command directory")
  api.nvim_create_autocmd("BufWipeout", { group = group, buffer = s.input, callback = function()
    vim.fn.delete(dir, "rf")
  end })
  assert(vim.uv.fs_symlink(open_script, dir .. "/" .. name))
  s.env = s.env or {}
  s.env.PATH = dir .. ":" .. vim.env.PATH
  s.env.TERMODE_OPEN_TOKEN = vim.base64.encode(assert(vim.uv.random(24)))
  local prefix = "\027]777;termode-open;" .. s.env.TERMODE_OPEN_TOKEN .. ";"
  api.nvim_create_autocmd("TermRequest", { group = group, buffer = s.output, callback = function(ev)
    local sequence = ev.data.sequence
    if not vim.startswith(sequence, prefix) then return end
    local ok, path = pcall(vim.base64.decode, sequence:sub(#prefix + 1))
    if not ok or not vim.startswith(path, "/") or path:find("%z") then return end
    vim.schedule(function()
      local p = find_page(api.nvim_get_current_tabpage())
      if not p or not p.wins or sessions[p.id] ~= s then return end
      vim.cmd.stopinsert()
      local file, line = session.file_location(path)
      local buf = vim.fn.bufadd(file)
      vim.bo[buf].buflisted = true
      vim.cmd.sbuffer({ args = { tostring(buf) }, mods = { tab = vim.fn.tabpagenr() } })
      if line then api.nvim_win_set_cursor(0, { math.min(line, api.nvim_buf_line_count(buf)), 0 }) end
    end)
  end })
end

local function tab_directory(tab)
  return vim.fn.getcwd(-1, tab and api.nvim_tabpage_get_number(tab) or 0)
end

local function directory_key(path)
  return vim.uv.fs_realpath(path) or path
end

local state_dir = vim.fn.stdpath("state") .. "/termode"
local history_file = state_dir .. "/directories.jsonl"
local directory_history = {}
local function load_directory_history()
  if vim.fn.filereadable(history_file) == 0 then return end
  local entries = vim.fn.readfile(history_file)
  directory_history = {}
  local seen = {}
  for i = #entries, 1, -1 do
    local ok, path = pcall(vim.json.decode, entries[i])
    if ok and type(path) == "string" and not seen[path] then
      directory_history[#directory_history + 1] = path
      seen[path] = true
    end
  end
end

local function remember_directory(path)
  local key = directory_key(path)
  local previous = vim.fn.index(directory_history, key)
  if previous >= 0 then table.remove(directory_history, previous + 1) end
  table.insert(directory_history, 1, key)
  -- Append visits so overlapping Neovim sessions cannot overwrite each other's history.
  local ok, err = pcall(function()
    vim.fn.mkdir(state_dir, "p", 448)
    vim.fn.writefile({ vim.json.encode(key) }, history_file, "a")
  end)
  if not ok then vim.notify_once("Termode: could not save directory history: " .. err, vim.log.levels.WARN) end
end

remember_directory(vim.fn.getcwd())

local function get(id, cwd)
  if not sessions[id] then
    local s = session.new(id, config, group)
    attach_open_command(s, config.open_command)
    local dir = cwd or vim.fn.getcwd()
    if vim.fn.isdirectory(dir) == 0 then
      local file_dir = file_directory()
      dir = file_dir and vim.fn.isdirectory(file_dir) == 1 and file_dir or vim.fn.expand("~")
    end
    s.cwd = dir
    remember_directory(dir)
    sessions[id] = s
  end
  return sessions[id]
end

-- Prefer the last selection in this tab, then the most recent selection elsewhere.
local function recent_session(p, cwd)
  local selected = sessions[p.id]
  local key = cwd and directory_key(cwd)
  if selected and (not key or directory_key(selected.cwd) == key) then return selected end
  local best
  for _, s in pairs(sessions) do
    if not key or directory_key(s.cwd) == key then
      local rank = p.used[s] or 0
      if not best or rank > (p.used[best] or 0)
        or (rank == (p.used[best] or 0) and (s.used or 0) > (best.used or 0)) then
        best = s
      end
    end
  end
  return best
end

local function select_session(p, cwd)
  local s = recent_session(p, config.sync_cwd and cwd or nil)
  if s then return s end
  local list = ids()
  return get((list[#list] or 0) + 1, cwd)
end

local directory_sync_paused = false
local function without_directory_sync(fn)
  local previous = directory_sync_paused
  directory_sync_paused = true
  local ok, err = pcall(fn)
  directory_sync_paused = previous
  if not ok then error(err, 0) end
end

local function set_tab_directory(win, path)
  if not win or not api.nvim_win_is_valid(win) then return end
  local tab = api.nvim_win_get_tabpage(win)
  local nr = api.nvim_tabpage_get_number(tab)
  if vim.fn.haslocaldir(-1, nr) == 1 and directory_key(tab_directory(tab)) == directory_key(path) then return end
  api.nvim_win_call(win, function()
    local local_dir = vim.fn.haslocaldir() == 1 and vim.fn.getcwd()
    api.nvim_cmd({ cmd = "tcd", args = { path }, magic = { file = false } }, {})
    if local_dir then
      api.nvim_cmd({ cmd = "lcd", args = { local_dir }, magic = { file = false } }, {})
    end
  end)
end

local function follow_shell(p, s)
  if not config.sync_cwd or directory_sync_paused or vim.fn.isdirectory(s.cwd) == 0 then return end
  without_directory_sync(function()
    set_tab_directory(p.wins.output, s.cwd)
    if p.view then set_tab_directory(p.code, s.cwd) end
  end)
end

local function shell_directory_changed(s)
  remember_directory(s.cwd)
  local tab = api.nvim_get_current_tabpage()
  local p = find_page(tab)
  if config.sync_cwd and p and p.wins and (not p.view or p.view == tab) and p.id == s.id and vim.fn.isdirectory(s.cwd) == 1 then
    follow_shell(p, s)
    api.nvim_echo({ { "tcd sync to " .. s.cwd } }, true, {})
  end
  refresh()
end

local function remember_selection(p, s)
  selection_count = selection_count + 1
  p.used[s], s.used = selection_count, selection_count
  last_id = s.id
end

local close_session
local function show_session(p, s)
  p.id = s.id
  -- Changing a buffer in another tab can fire DirChanged before both panes are ready.
  without_directory_sync(function()
    for pane, win in pairs(p.wins) do
      api.nvim_win_set_buf(win, s[pane])
      local options = vim.wo[win][0]
      options.number, options.relativenumber = false, false
    end
    if not s.job then
      api.nvim_win_call(p.wins.output, function() session.start(s, shell_directory_changed, close_session) end)
      bind_keys(s)
    end
    resize_input(p)
  end)
end

close_session = function(s)
  if not s or sessions[s.id] ~= s then return end
  sessions[s.id] = nil
  if not next(sessions) then splits_open = false end
  for _, p in pairs(tabs) do
    p.used[s] = nil
    if p.id == s.id then
      local next_shell = recent_session(p)
      if next_shell and p.wins and api.nvim_win_is_valid(p.wins.input) and api.nvim_win_is_valid(p.wins.output) then
        show_session(p, next_shell)
        local tab = api.nvim_win_get_tabpage(p.wins.input)
        api.nvim_tabpage_set_win(tab, p.wins.input)
        if tab == api.nvim_get_current_tabpage() then
          remember_selection(p, next_shell)
          follow_shell(p, next_shell)
          vim.cmd.stopinsert()
        end
      else
        hide(p)
        p.id = next_shell and next_shell.id
      end
    end
  end
  if last_id == s.id then last_id = ids()[1] or 1 end
  for _, buf in ipairs({ s.output, s.input }) do
    if api.nvim_buf_is_valid(buf) then api.nvim_buf_delete(buf, { force = true }) end
  end
  refresh()
end

local function display(id, target, cwd)
  local p = page()
  local dir = cwd or tab_directory()
  local s = id and get(id, dir) or select_session(p, dir)
  if p.wins and p.layout ~= selected_layout then hide(p) end
  splits_open = selected_layout == "vertical" or selected_layout == "horizontal"
  if selected_layout == "tab" and p.view ~= api.nvim_get_current_tabpage() then
    adopt_view(p, api.nvim_get_current_win())
  end
  if not p.wins then
    p.layout = selected_layout
    p.code = api.nvim_get_current_win()
    p.wins = open_windows(p.layout, s)
    if p.layout == "tab" then
      p.view = api.nvim_get_current_tabpage()
      vim.t[p.view].termode_title = "termode"
      if vim.o.tabline == "" then vim.o.tabline = termode_tabline end
    end
  end
  show_session(p, s)
  remember_selection(p, s)
  follow_shell(p, s)
  refresh()
  api.nvim_set_current_win(p.wins[target or "input"])
  if target then vim.cmd.startinsert() else vim.cmd.stopinsert() end
end

local function follow_tab(ev)
  if directory_sync_paused or (ev.event == "DirChanged" and vim.v.event.changed_window) then return end
  local tab = api.nvim_get_current_tabpage()
  local p = find_page(tab)
  if not p or not p.wins or (p.view and p.view ~= tab) then return end
  local cwd = tab_directory()
  if ev.event == "TabEnter" and p.view and p.code and api.nvim_win_is_valid(p.code) then
    cwd = tab_directory(api.nvim_win_get_tabpage(p.code))
  end
  local s = select_session(p, cwd)
  if s.id ~= p.id or api.nvim_win_get_buf(p.wins.input) ~= s.input then show_session(p, s) end
  remember_selection(p, s)
  follow_shell(p, s)
  refresh()
end

api.nvim_create_autocmd("DirChanged", { group = group, callback = function(ev)
  if not vim.v.event.changed_window then remember_directory(vim.v.event.cwd) end
  if config.sync_cwd and ev.match ~= "window" then follow_tab(ev) end
end })
local departing_editor
api.nvim_create_autocmd("TabLeave", { group = group, callback = function()
  local tab = api.nvim_get_current_tabpage()
  local p = find_page(tab)
  departing_editor = (not p or p.view ~= tab) and api.nvim_get_current_win() or nil
end })

api.nvim_create_autocmd("TabEnter", { group = group, callback = function(ev)
  local tab = api.nvim_get_current_tabpage()
  for owner, p in pairs(tabs) do
    if owner ~= tab and p.wins and p.layout == "float" then hide(p) end
  end
  local p = find_page(tab)
  if p and p.view == tab and departing_editor and api.nvim_win_is_valid(departing_editor) then
    local owner = api.nvim_win_get_tabpage(departing_editor)
    tabs[owner] = tabs[owner] or { used = {} }
    adopt_view(tabs[owner], departing_editor)
  elseif splits_open and (not p or not p.wins) then
    local editor = api.nvim_get_current_win()
    display()
    api.nvim_set_current_win(editor)
    return
  end
  follow_tab(ev)
end })

function M.focus(id)
  display(id, "input")
end

-- Interact and New stay in Normal mode when switching away from a live shell.
local function display_or_switch(id, target, cwd)
  local current = page().id or last_id
  if id and id ~= current and sessions[current] then target = nil end
  display(id, target, cwd)
end

function M.interact(id)
  display_or_switch(id, "output")
end

function M.toggle(id)
  local p = page()
  if p.wins and (not p.view or p.view == api.nvim_get_current_tabpage()) and (not id or id == p.id) then hide_all() else display(id) end
end

local pending_splits = {}
api.nvim_create_autocmd("WinNew", { group = group, callback = function()
  local tab = api.nvim_get_current_tabpage()
  local p = find_page(tab)
  if not p or not p.wins then return end
  local win = api.nvim_get_current_win()
  if vim.tbl_contains(p.wins, win) or api.nvim_win_get_config(win).relative ~= "" then return end
  local source = vim.fn.win_getid(vim.fn.winnr("#"))
  source = pending_splits[source] or source
  local buf = api.nvim_get_current_buf()
  if not vim.tbl_contains(p.wins, source) or api.nvim_win_get_buf(source) ~= buf then return end

  -- :new and :split file replace the inherited buffer after WinEnter.
  pending_splits[win] = source
  vim.schedule(function()
    pending_splits[win] = nil
    if not api.nvim_win_is_valid(win) then return end
    if api.nvim_win_get_buf(win) ~= buf then
      if tabs[tab] == p and api.nvim_get_current_win() == win then p.code = win end
      return
    end
    local focused = api.nvim_get_current_win() == win
    api.nvim_win_close(win, false)
    if focused and api.nvim_win_is_valid(source) then api.nvim_set_current_win(source) end
    api.nvim_echo({ { "Termode panels cannot be split", "WarningMsg" } }, false, {})
  end)
end })

api.nvim_create_autocmd("WinEnter", { group = group, callback = function()
  local p = tabs[api.nvim_get_current_tabpage()]
  local win = api.nvim_get_current_win()
  if p and p.wins and not pending_splits[win] and not vim.tbl_contains(p.wins, win) and api.nvim_win_get_config(win).relative == "" then
    p.code = win
  end
end })

-- Let Neovim reap the shell only after its other quit checks succeed.
api.nvim_create_autocmd("ExitPre", { group = group, callback = function()
  if not config.force_close_terminal then return end
  for _, s in pairs(sessions) do
    if api.nvim_buf_is_valid(s.output) then vim.bo[s.output].modified = false end
    if api.nvim_buf_is_valid(s.input) then vim.bo[s.input].modified = false end
  end
end })

api.nvim_create_autocmd("WinClosed", { group = group, callback = function(ev)
  local closed = tonumber(ev.match)
  for tab, p in pairs(tabs) do
    local wins = p.wins
    local panel = wins and vim.tbl_contains(wins, closed)
    if panel or (wins and splits_open and api.nvim_win_get_tabpage(closed) == tab) then
      vim.schedule(function()
        if tabs[tab] ~= p or p.wins ~= wins or not api.nvim_tabpage_is_valid(tab) then return end
        if panel then
          hide_all()
        elseif #api.nvim_list_tabpages() > 1 and not has_editor(tab, wins) then
          local active = api.nvim_get_current_tabpage() == tab
          hide(p)
          local next_page = tabs[api.nvim_get_current_tabpage()]
          if active and next_page and next_page.code and api.nvim_win_is_valid(next_page.code) then
            api.nvim_set_current_win(next_page.code)
          end
        end
      end)
    end
  end
end })

api.nvim_create_autocmd("TabClosed", { group = group, callback = function()
  if vim.o.tabline == termode_tabline then
    local remaining = vim.iter(api.nvim_list_tabpages()):any(function(tab)
      return vim.t[tab].termode_title ~= nil
    end)
    if not remaining then vim.o.tabline = "" end
  end
  for tab, p in pairs(tabs) do
    if not api.nvim_tabpage_is_valid(tab) then
      tabs[tab] = nil
      if p.view and api.nvim_tabpage_is_valid(p.view) then tabs[p.view] = p end
    elseif p.view and not api.nvim_tabpage_is_valid(p.view) then
      p.view, p.wins = nil, nil
    end
  end
end })

-- Splits have no native group lock. Rebuild only when a pane leaves the stack.
local function maintain_layout()
  local p = find_page(api.nvim_get_current_tabpage())
  if not p or not p.wins or (p.view and p.view ~= api.nvim_get_current_tabpage()) then return end
  local w = p.wins
  for _, win in pairs(w) do
    if not api.nvim_win_is_valid(win) then return end
  end
  local function adjacent(upper, lower)
    local a = api.nvim_win_get_position(upper)
    local b = api.nvim_win_get_position(lower)
    return a[2] == b[2] and api.nvim_win_get_width(upper) == api.nvim_win_get_width(lower)
      and a[1] + api.nvim_win_get_height(upper) + 1 == b[1]
  end
  if p.layout ~= "float" and not adjacent(w.output, w.input) then
    hide(p)
    display(p.id)
  else
    resize_input(p)
  end
end

api.nvim_create_autocmd({ "VimResized", "WinResized", "SafeState", "TextChanged", "TextChangedI", "TextChangedP" }, { group = group, callback = maintain_layout })
api.nvim_create_autocmd({ "WinResized", "VimResized" }, { group = group, callback = refresh })

-- Neovim statusline click handlers receive the numeric prefix as their first argument.
function _G.TermodeClick(id, _, button)
  if button == "l" and sessions[id] then display(id) end
end

local function select_layout(value)
  if value == selected_layout then return end
  local p = page()
  local visible = splits_open or p.wins or terminal_page()
  local id = p.wins and p.id
  if visible then hide_all() end
  selected_layout = value
  if visible then display(id) end
end

function M.setup(opts)
  local settings = vim.tbl_extend("force", config, opts or {})
  assert(type(settings.open_command) == "string" and settings.open_command:match("^[%w_][%w_.-]*$"),
    "Expected open_command to be a shell command name")
  assert(settings.shell == nil or (type(settings.shell) == "string" and settings.shell ~= ""), "Expected a shell executable")
  assert(type(settings.shell_args) == "table" and vim.islist(settings.shell_args), "Expected a list of shell arguments")
  for _, arg in ipairs(settings.shell_args) do assert(type(arg) == "string", "Expected a string shell argument") end
  assert(type(settings.layouts) == "table" and vim.islist(settings.layouts) and #settings.layouts > 0,
    "Expected layouts to be a non-empty list")
  local seen = {}
  for _, name in ipairs(settings.layouts) do
    assert(vim.tbl_contains(supported_layouts, name), "Unknown layout: " .. tostring(name))
    assert(not seen[name], "Duplicate layout: " .. name)
    seen[name] = true
  end
  for _, name in ipairs({ "float_width", "float_height" }) do
    local value = settings[name]
    assert(type(value) == "number" and value > 0 and value <= 1, name .. " must be in (0, 1]")
  end
  set_shell_highlight(settings.shell_highlight)
  config = settings
  if opts and opts.layouts then select_layout(config.layouts[1]) end
  refresh()
  for option, action in pairs({ toggle_key = M.toggle, focus_key = M.focus, interact_key = M.interact }) do
    map("n", config[option], function() action(vim.v.count > 0 and vim.v.count or nil) end)
  end
  map("n", config.switch_key, ":<C-U>TermodeSwitch ")
  map("n", config.jump_key, ":<C-U>TermodeCd ")
  for _, entry in ipairs(commands) do
    map("n", config[entry[1]], "<Cmd>" .. entry[2] .. "<CR>")
  end
end

api.nvim_create_user_command("TermodeHelp", function()
  if vim.b.termode_help then return end
  local origin = api.nvim_get_current_win()
  local mode = api.nvim_get_mode().mode
  local lines = {}
  local function add(action, option)
    local keys = key_names(config[option])
    lines[#lines + 1] = ("%-30s %s"):format(action, keys ~= "" and keys or "—")
  end
  add(":TermodeCd {directory}", "jump_key")
  lines[#lines + 1] = ":TermodeClearCwdHistory"
  add(":Termode [count]", "toggle_key")
  add(":TermodeSwitch {name} [n]", "switch_key")
  add("Focus input [count]", "focus_key")
  add("Interact [count]", "interact_key")
  for _, entry in ipairs(commands) do add(":" .. entry[2] .. (entry[3] or ""), entry[1]) end
  lines[#lines + 1] = ":TermodeCloseAll"
  lines[#lines + 1] = ""
  for _, entry in ipairs({
    { "Input: execute (:w)", "submit_key" }, { "Input: newline (Insert)", "newline_key" },
    { "Input: shell completion", "complete_key" },
    { "Input: search history", "history_search_key" },
    { "Input: up / older", "history_prev_keys" }, { "Input: down / newer", "history_next_keys" },
    { "Input: interact", "input_interact_key" }, { "Output: edit draft", "output_focus_keys" },
    { "Output: open selected file (Visual)", "output_open_file_key" },
    { "Output: clear command and edit draft", "output_change_keys" }, { "Output: clear command", "output_delete_keys" },
    { "Output: interact", "output_interact_key" }, { "Terminal: leave interaction", "leave_interact_key" },
    { "Interrupt (Normal)", "interrupt_key" },
  }) do add(entry[1], entry[2]) end
  lines[#lines + 1] = "Input (Normal): page output up / down       <C-b> / <C-f>"
  lines[#lines + 1] = "Input (Normal): half page up / down         <C-u> / <C-d>"
  lines[#lines + 1] = "Output: put after / before draft cursor    p / P"
  lines[#lines + 1] = "Click a session to switch.  q closes help."
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.b[buf].termode_help = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  local width = math.max(1, math.min(vim.o.columns - 2, vim.fn.max(vim.tbl_map(vim.fn.strdisplaywidth, lines))))
  local height = math.max(1, math.min(#lines, vim.o.lines - vim.o.cmdheight - 3))
  local win = api.nvim_open_win(buf, true, {
    relative = "editor", width = width, height = height, row = math.floor((vim.o.lines - height - 2) / 2),
    col = math.floor((vim.o.columns - width - 2) / 2), style = "minimal", border = "rounded",
    title = " Termode ", zindex = 70,
  })
  vim.cmd.stopinsert()
  vim.keymap.set("n", "q", function()
    api.nvim_win_close(win, true)
    if api.nvim_get_current_win() == origin and (mode == "i" or mode == "t") then vim.cmd.startinsert() end
  end, { buffer = buf })
end, {})

local function ids_by_name()
  local names = {}
  for _, id in ipairs(ids()) do
    local name = session_label(sessions[id])
    names[name] = names[name] or {}
    table.insert(names[name], id)
  end
  return names
end

local function complete_sessions(lead, include_ids)
  local choices = {}
  if include_ids then
    for _, id in ipairs(ids()) do table.insert(choices, tostring(id)) end
  end
  for _, name in ipairs(vim.fn.sort(vim.tbl_keys(ids_by_name()))) do
    if name:find('[%s"]') or (include_ids and name:match("^%d+$")) then
      if include_ids then name = vim.fn.escape(name, [[\"]]) end
      name = '"' .. name .. '"'
    end
    table.insert(choices, name)
  end
  return lead == "" and choices or vim.fn.matchfuzzy(choices, lead)
end

api.nvim_create_user_command("Termode", function(cmd) M.toggle(cmd.count > 0 and cmd.count or nil) end, { count = 0 })
api.nvim_create_user_command("TermodeSwitch", function(cmd)
  local args = vim.trim(cmd.args)
  local name, index = args:match("^(.-)%s+(%d+)$")
  name = name or args
  name = name:match('^"(.*)"$') or name

  local matches = ids_by_name()[name]
  if not matches then error("Termode: session not found: " .. name) end
  display(matches[math.max(1, math.min(tonumber(index) or 1, #matches))])
end, { nargs = 1, complete = function(lead) return complete_sessions(lead, false) end })
api.nvim_create_user_command("TermodeLayout", function(cmd)
  local value = cmd.args
  if value == "" then
    local cycle = config.layouts
    value = cycle[(vim.fn.index(cycle, selected_layout) + 1) % #cycle + 1]
  end
  assert(vim.tbl_contains(supported_layouts, value), "Expected vertical, horizontal, float or tab")
  select_layout(value)
end, { nargs = "?", complete = function() return supported_layouts end })
api.nvim_create_user_command("TermodeClearCwdHistory", function()
  vim.fn.writefile({}, history_file)
  directory_history = {}
  api.nvim_echo({ { "Termode: directory history cleared" } }, false, {})
end, {})

api.nvim_create_user_command("TermodeCd", function(cmd)
  load_directory_history()
  for _, path in ipairs(directory_history) do
    if cmd.args == path or cmd.args == vim.fn.fnameescape(path) then
      api.nvim_cmd({ cmd = "tcd", args = { path }, magic = { file = false } }, {})
      return
    end
  end
  error("Termode: select a visited directory with Tab")
end, { nargs = 1, complete = function(lead)
  load_directory_history()
  local current = directory_key(tab_directory())
  local matches = {}
  for _, path in ipairs(directory_history) do
    if path ~= current and vim.fn.isdirectory(path) == 1 and
        (lead == "" or #vim.fn.matchfuzzy({ path }, lead) > 0) then
      matches[#matches + 1] = vim.fn.fnameescape(path)
    end
  end
  return matches
end })

api.nvim_create_user_command("TermodeNew", function(cmd)
  local cwd
  if cmd.args == "%:p:h" then
    cwd = file_directory()
    if not cwd then error("Termode: the current buffer has no file directory") end
  elseif cmd.args ~= "" then
    local path = cmd.args:gsub("\\ ", " ")
    cwd = vim.fn.fnamemodify(vim.fs.normalize(path), ":p")
    if vim.fn.isdirectory(cwd) == 0 then error("Termode: directory not found: " .. cwd) end
  end
  local list = ids()
  display_or_switch((list[#list] or 0) + 1, "input", cwd)
end, {
  nargs = "?",
  -- Built-in "dir" completion expands % before we can resolve the source window.
  complete = function(lead)
    local path = lead:gsub("\\ ", " ")
    return vim.tbl_map(vim.fn.fnameescape, vim.fn.getcompletion(path, "dir"))
  end,
})
for command, step in pairs({ TermodeNext = 1, TermodePrev = -1 }) do
  api.nvim_create_user_command(command, function()
    local list = ids()
    local current = vim.fn.index(list, page().id or last_id)
    local neighbor = list[current + 1 + step]
    if current >= 0 and neighbor then display(neighbor) end
  end, {})
end

-- Neovim splits fargs even inside quotes. Keep quoted names and escaped quotes together.
local function close_arguments(args)
  return vim.fn.matchstrlist({ args }, [[\v"([^"\\]|\\.)*("|$)\S*|\S+]])
end

local function complete_close(lead, line, pos)
  local choices = complete_sessions(lead, true)
  -- Tab replaces only the last word, even inside a quoted name.
  local args = close_arguments(line:sub(1, pos))
  local last = args[#args]
  if last and last.byteidx + #last.text == pos and #last.text > #lead then
    local prefix = last.text:sub(1, #last.text - #lead)
    choices = vim.tbl_filter(function(choice) return vim.startswith(choice, prefix) end, choices)
    return vim.tbl_map(function(choice) return choice:sub(#prefix + 1) end, choices)
  end
  return choices
end

api.nvim_create_user_command("TermodeClose", function(cmd)
  local current = page().id or last_id
  if cmd.args == "" then return close_session(sessions[current]) end

  -- Resolve every name before closing anything so repeated names select the same session.
  local names, targets = ids_by_name(), {}
  for _, match in ipairs(close_arguments(cmd.args)) do
    local arg = match.text
    if arg:match("^%d+$") then
      targets[tonumber(arg)] = true
    else
      local quoted = arg:match('^"(.*)"$')
      local name = quoted and quoted:gsub('\\([\\"])', '%1') or arg
      if names[name] then targets[names[name][1]] = true end
    end
  end
  -- Avoid switching to another target when the current session closes.
  for id in pairs(targets) do
    if id ~= current then close_session(sessions[id]) end
  end
  if targets[current] then close_session(sessions[current]) end
end, { nargs = "*", complete = complete_close })

api.nvim_create_user_command("TermodeCloseAll", function()
  hide_all()
  for _, s in ipairs(vim.tbl_values(sessions)) do close_session(s) end
end, {})

local function edit_session(command, field, nargs, apply)
  api.nvim_create_user_command(command, function(cmd)
    local s = sessions[page().id or last_id]
    if not s then error("Termode: no current session") end
    local function change(value)
      if value and value ~= "" and sessions[s.id] == s then
        apply(s, value)
        refresh()
      end
    end
    if cmd.args ~= "" then change(cmd.args); return end
    vim.ui.input({ prompt = command .. ": ", default = field == "label" and session_label(s) or tostring(s[field]) }, change)
  end, { nargs = nargs })
end

edit_session("TermodeRename", "label", "*", function(s, value) s.label = value end)
edit_session("TermodeRenumber", "id", "?", function(s, value)
  local id = tonumber(value)
  if not value:match("^%d+$") or not id or id < 1 or id > 2147483647 then
    error("Termode: expected a positive 32-bit session number")
  end
  local old = s.id
  if id == old then return end
  if sessions[id] then error("Termode: session " .. id .. " already exists") end
  api.nvim_buf_set_name(s.input, "termode://input/" .. id)
  sessions[old], sessions[id], s.id = nil, s, id
  if last_id == old then last_id = id end
  for _, p in pairs(tabs) do
    if p.id == old then p.id = id end
  end
end)

return M
