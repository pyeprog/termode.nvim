local api = vim.api
local session = require("termode.session")
local map = require("termode.map")
local M = {}
local supported_layouts = { "vertical", "horizontal", "float", "tab" }
local config = { shell_args = { "-l" }, layouts = supported_layouts, toggle_key = "<leader>tt", focus_key = "<leader>ti", submit_key = { "<CR>", "<C-s>" },
  complete_key = "<Tab>", newline_key = "<S-CR>", show_hints = true, force_close_terminal = true, float_width = 0.8, float_height = 0.8, help_key = "<leader>t?",
  prev_key = "<leader>t<", next_key = "<leader>t>",
  cd_key = "<leader>t`", tcd_key = "<leader>t~",
  new_file_dir_key = "<leader>tf", rename_key = "<leader>tr", renumber_key = "<leader>t#", layout_key = "<leader>tl",
  interact_key = "<leader>tI", input_interact_key = "<M-i>", leave_interact_key = "<C-[>",
  output_focus_keys = { "i", "a", "A", "o", "O", "R", "s", "S", "C" }, output_interact_key = "I",
  history_search_key = "<M-r>", history_prev_keys = { "<C-p>", "<Up>" }, history_next_keys = { "<C-n>", "<Down>" }, interrupt_key = "<C-c>" }
local sessions, tabs = {}, {}
local group = api.nvim_create_augroup("Termode", { clear = true })
local last_id = 1
local selected_layout = config.layouts[1]

local commands = {
  { "cd_key", "TermodeCd global" }, { "tcd_key", "TermodeCd tab" },
  { "layout_key", "TermodeLayout" }, { "rename_key", "TermodeRename" },
  { "renumber_key", "TermodeRenumber" }, { "help_key", "TermodeHelp" },
  { "new_key", "TermodeNew" }, { "new_file_dir_key", "TermodeNew %:p:h" }, { "close_key", "TermodeClose" },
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
  tabs[tab] = {}
  return tabs[tab]
end

local function ids()
  local result = vim.tbl_keys(sessions)
  table.sort(result)
  return result
end

local function session_label(p, id)
  local label = id .. ":" .. sessions[id].name
  return id == p.id and ("[" .. label .. "]") or label
end

local function refresh()
  for _, p in pairs(tabs) do
    if p.wins and api.nvim_win_is_valid(p.wins.output) and api.nvim_win_is_valid(p.wins.input) then
      local names = {}
      for _, id in ipairs(ids()) do
        local label = session_label(p, id)
        names[#names + 1] = "%" .. id .. "@v:lua.TermodeClick@" .. label:gsub("%%", "%%%%") .. "%T"
      end
      local labels = table.concat(names, "   ")
      vim.wo[p.wins.input].statusline = labels
      if p.layout == "float" then
        vim.wo[p.wins.output].winbar = vim.o.laststatus == 3 and labels or ""
      end
      local path = vim.fn.fnamemodify(sessions[p.id].cwd, ":~"):gsub("%%", "%%%%")
      local hint = p.interactive and "interactive" or ""
      if config.show_hints then
        if p.interactive then
          hint = hint .. "   exit: " .. key_names(config.leave_interact_key, [[<C-\><C-n>]])
        else
          hint = "exec: " .. key_names(config.submit_key, ":w") .. "   newline: " .. key_names(config.newline_key, "—")
        end
        hint = hint .. "   help: " .. key_names(config.help_key, ":TermodeHelp")
      end
      local divider = "%<" .. path .. "%=" .. hint:gsub("%%", "%%%%")
      vim.wo[p.wins.output].statusline = divider
      vim.wo[p.wins.input].winbar = vim.o.laststatus == 3 and divider or ""
    end
  end
end

api.nvim_create_autocmd("OptionSet", { group = group, pattern = "laststatus", callback = refresh })

local function hide(p)
  local wins = p.wins
  local view = p.view
  local in_view = view == api.nvim_get_current_tabpage()
  p.wins, p.interactive, p.view = nil, false, nil
  if not wins then return end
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

local function split(buf, placement, size)
  vim.cmd(placement == "tab" and "tab split" or (placement .. " " .. (size or "") .. "split"))
  api.nvim_win_set_buf(0, buf)
  local win = api.nvim_get_current_win()
  local wo = vim.wo[win]
  wo.number, wo.relativenumber, wo.signcolumn = false, false, "no"
  wo.foldcolumn, wo.winbar, wo.statusline = "0", "", " "
  wo.winfixheight, wo.winfixwidth = false, false
  return win
end

-- Reserve one row per pane for its statusline (or winbar with a global statusline).
local function float_geometry()
  local available = math.max(4, vim.o.lines - vim.o.cmdheight - (vim.o.laststatus == 3 and 1 or 0))
  local height = math.max(4, math.floor(available * config.float_height))
  local width = math.max(1, math.floor(vim.o.columns * config.float_width))
  return math.floor((available - height) / 2), math.floor((vim.o.columns - width) / 2), width, height - 2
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
  local total = height + api.nvim_win_get_height(w.output)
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
    place_float(w.input, row + total - target + 1, col, width, target)
  elseif height ~= target then
    api.nvim_win_set_height(w.input, target)
  end
  -- Enter can scroll the old one-line window before TextChangedI grows it.
  if rows <= api.nvim_win_get_height(w.input) then
    api.nvim_win_call(w.input, function()
      local view = vim.fn.winsaveview()
      if view.topline > 1 or view.skipcol > 0 then
        vim.fn.winrestview({ topline = 1, skipcol = 0 })
      end
    end)
  end
end

local function bind_keys(s)
  -- Floating statuslines render click regions but do not dispatch their callbacks.
  for _, buf in ipairs({ s.output, s.input }) do
    vim.keymap.set({ "n", "i", "t" }, "<LeftRelease>", function()
      local p = page()
      local mouse = vim.fn.getmousepos()
      if p.layout == "float" and p.wins and mouse.winid == p.wins.input
        and mouse.winrow == api.nvim_win_get_height(p.wins.input) + 1 and vim.o.laststatus ~= 3 then
        local col = mouse.wincol
        for _, id in ipairs(ids()) do
          local width = vim.fn.strdisplaywidth(session_label(p, id))
          if col >= 1 and col <= width then
            vim.schedule(function() _G.TermodeClick(id, 1, "l") end)
            return ""
          end
          col = col - width - 3
        end
      end
      return "<LeftRelease>"
    end, { buffer = buf, expr = true })
  end
  local function redirect()
    M.focus(s.id)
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
    local function open(buf, y, height)
      return api.nvim_open_win(buf, false, {
        relative = "editor", row = y, col = col, width = width, height = height,
        style = "minimal", border = "none",
      })
    end
    return { output = open(s.output, row, total - 1), input = open(s.input, row + total, 1) }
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

local function get(id, cwd)
  if not sessions[id] then
    local s = session.new(id, config, group)
    local dir = cwd or vim.fn.getcwd()
    if vim.fn.isdirectory(dir) == 0 then
      local file_dir = file_directory()
      dir = file_dir and vim.fn.isdirectory(file_dir) == 1 and file_dir or vim.fn.expand("~")
    end
    s.cwd = dir
    sessions[id] = s
    api.nvim_create_autocmd({ "TermEnter", "TermLeave" }, {
      group = group, buffer = s.output, callback = function(ev)
        local p = page()
        p.interactive = ev.event == "TermEnter"
        refresh()
      end,
    })
  end
  return sessions[id]
end

local function show_session(p, s)
  p.id = s.id
  api.nvim_win_set_buf(p.wins.output, s.output)
  api.nvim_win_set_buf(p.wins.input, s.input)
  resize_input(p)
end

local function close_session(s)
  if not s or sessions[s.id] ~= s then return end
  local list = ids()
  local index = vim.fn.index(list, s.id) + 1
  local neighbor = list[index - 1] or list[index + 1]
  for _, p in pairs(tabs) do
    if p.id == s.id then
      if neighbor and p.wins and api.nvim_win_is_valid(p.wins.input) and api.nvim_win_is_valid(p.wins.output) then
        show_session(p, sessions[neighbor])
        local tab = api.nvim_win_get_tabpage(p.wins.input)
        api.nvim_tabpage_set_win(tab, p.wins.input)
        if tab == api.nvim_get_current_tabpage() then vim.cmd.stopinsert() end
      else
        hide(p)
      end
      p.id = neighbor
    end
  end
  sessions[s.id] = nil
  if last_id == s.id then last_id = neighbor or 1 end
  for _, buf in ipairs({ s.output, s.input }) do
    if api.nvim_buf_is_valid(buf) then api.nvim_buf_delete(buf, { force = true }) end
  end
  refresh()
end

local function display(id, target, cwd)
  local p = page()
  local current = p.id or last_id
  if id and id ~= current and sessions[current] then target = nil end
  local s = get(id or current, cwd)
  if p.wins and p.layout ~= selected_layout then hide(p) end
  if not p.wins then
    p.layout = selected_layout
    p.code = api.nvim_get_current_win()
    p.wins = open_windows(p.layout, s)
    if p.layout == "tab" then p.view = api.nvim_get_current_tabpage() end
  end
  show_session(p, s)
  if not s.job then
    api.nvim_win_call(p.wins.output, function() session.start(s, refresh, close_session) end)
    -- TermOpen handlers may have installed generic terminal mappings.
    bind_keys(s)
  end
  last_id = s.id
  refresh()
  api.nvim_set_current_win(p.wins[target or "input"])
  if target then vim.cmd.startinsert() else vim.cmd.stopinsert() end
end

function M.focus(id)
  display(id, "input")
end

function M.interact(id)
  display(id, "output")
end

function M.toggle(id)
  local p = page()
  if p.wins and (not p.view or p.view == api.nvim_get_current_tabpage()) and (not id or id == p.id) then hide(p) else display(id) end
end

api.nvim_create_autocmd("WinEnter", { group = group, callback = function()
  local p = tabs[api.nvim_get_current_tabpage()]
  local win = api.nvim_get_current_win()
  if p and p.wins and not vim.tbl_contains(p.wins, win) and api.nvim_win_get_config(win).relative == "" then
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
  for _, p in pairs(tabs) do
    local wins = p.wins
    if wins and vim.tbl_contains(wins, tonumber(ev.match)) then
      vim.schedule(function() if p.wins == wins then hide(p) end end)
    end
  end
end })

api.nvim_create_autocmd("TabClosed", { group = group, callback = function()
  for tab, p in pairs(tabs) do
    if not api.nvim_tabpage_is_valid(tab) then
      tabs[tab] = nil
      if p.view and api.nvim_tabpage_is_valid(p.view) then tabs[p.view] = p end
    elseif p.view and not api.nvim_tabpage_is_valid(p.view) then
      p.view, p.wins, p.interactive = nil, nil, false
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

-- Neovim statusline click handlers receive the numeric prefix as their first argument.
function _G.TermodeClick(id, _, button)
  if button == "l" and sessions[id] then display(id) end
end

function M.setup(opts)
  local settings = vim.tbl_extend("force", config, opts or {})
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
  config = settings
  if opts and opts.layouts then selected_layout = config.layouts[1] end
  refresh()
  for option, action in pairs({ toggle_key = M.toggle, focus_key = M.focus, interact_key = M.interact }) do
    map("n", config[option], function() action(vim.v.count > 0 and vim.v.count or nil) end)
  end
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
  add(":Termode [count]", "toggle_key")
  add("Focus input [count]", "focus_key")
  add("Interact [count]", "interact_key")
  for _, entry in ipairs(commands) do add(":" .. entry[2], entry[1]) end
  lines[#lines + 1] = ""
  for _, entry in ipairs({
    { "Input: execute (:w)", "submit_key" }, { "Input: newline (Insert)", "newline_key" },
    { "Input: shell completion", "complete_key" },
    { "Input: search history", "history_search_key" },
    { "Input: up / older", "history_prev_keys" }, { "Input: down / newer", "history_next_keys" },
    { "Input: interact", "input_interact_key" }, { "Output: edit draft", "output_focus_keys" },
    { "Output: interact", "output_interact_key" }, { "Terminal: leave interaction", "leave_interact_key" },
    { "Interrupt (Normal)", "interrupt_key" },
  }) do add(entry[1], entry[2]) end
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

api.nvim_create_user_command("Termode", function(cmd) M.toggle(cmd.count > 0 and cmd.count or nil) end, { count = 0 })
api.nvim_create_user_command("TermodeLayout", function(cmd)
  local value = cmd.args
  if value == "" then
    local cycle = config.layouts
    value = cycle[(vim.fn.index(cycle, selected_layout) + 1) % #cycle + 1]
  end
  assert(vim.tbl_contains(supported_layouts, value), "Expected vertical, horizontal, float or tab")
  selected_layout = value
  local p = page()
  if p.wins then display(p.id) end
end, { nargs = "?", complete = function() return supported_layouts end })
api.nvim_create_user_command("TermodeCd", function(cmd)
  local scope = cmd.args
  if scope ~= "" and scope ~= "global" and scope ~= "tab" then error("Termode: expected global or tab") end
  local s = sessions[page().id or last_id]
  if not s or not s.job then error("Termode: no current shell") end
  local win = api.nvim_get_current_win()
  session.read_cwd(s, function(path)
    if not api.nvim_win_is_valid(win) or sessions[s.id] ~= s then return end
    if not path or vim.fn.isdirectory(path) == 0 then
      vim.notify("Termode: could not read the shell directory", vim.log.levels.ERROR)
      return
    end
    api.nvim_win_call(win, function()
      api.nvim_cmd({ cmd = scope == "tab" and "tcd" or "cd", args = { path }, magic = { file = false } }, {})
    end)
    s.cwd = path
    refresh()
    api.nvim_echo({ { (scope == "tab" and "tab cwd: " or "cwd: ") .. path } }, true, {})
  end)
end, { nargs = "?", complete = function() return { "global", "tab" } end })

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
  display((list[#list] or 0) + 1, "input", cwd)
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
api.nvim_create_user_command("TermodeClose", function()
  close_session(sessions[page().id or last_id])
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
    vim.ui.input({ prompt = command .. ": ", default = tostring(s[field]) }, change)
  end, { nargs = nargs })
end

edit_session("TermodeRename", "name", "*", function(s, value) s.name = value end)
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
