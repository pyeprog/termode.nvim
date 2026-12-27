local api = vim.api
local map = require("termode.map")
local M = {}
local bash_init = ' [[ -z ${TERMODE_BASH_INIT-} ]] || builtin source "$TERMODE_BASH_INIT"'

function M.file_location(path)
  local file, suffix = path:match("^(.*[^/]):([^/:]*)$")
  -- An existing filename containing a colon takes precedence over a line suffix.
  if not file or vim.uv.fs_stat(path) then return path end
  local line = tonumber(suffix:match("^%d+$"))
  if line and line > 0 then return file, line end
  return file
end

local function shell_history(s)
  if not s.env then return {} end
  local file = io.open(s.env.TERMODE_BRIDGE_DIR .. "/history", "rb")
  if not file then return end
  local data = file:read("*a")
  file:close()
  if s.name == "bash" then
    -- Bash prefixes each entry with its number, modification flag and our record marker.
    data = ("\n" .. data):gsub("\n *%d+[ *]+\30", "\0"):gsub("\n$", "")
  end
  return vim.split(data, "\0", { plain = true, trimempty = true })
end

function M.new(id, config, group)
  local shell = config.shell or vim.o.shell
  local s = {
    id = id, name = vim.fs.basename(shell), argv = vim.list_extend({ shell }, config.shell_args),
    output = api.nvim_create_buf(false, true),
    input = api.nvim_create_buf(false, true),
    history = {},
  }
  for _, buf in ipairs({ s.output, s.input }) do
    vim.bo[buf].bufhidden = "hide"
    vim.bo[buf].swapfile = false
  end
  api.nvim_buf_set_name(s.input, "termode://input/" .. id)
  -- LSP auto-attachment requires a normal buffer. BufWriteCmd handles :write.
  vim.bo[s.input].buftype = ""
  local shell_types = { bash = "bash", sh = "sh", dash = "sh", zsh = "zsh" }
  vim.bo[s.input].filetype = shell_types[s.name] or "termode_input"

  -- Use the shell runtime's keyword indentation for incomplete, interactive scripts.
  if shell_types[s.name] and vim.b[s.input].did_indent and vim.fn.exists("*GetShIndent") == 1 then
    vim.bo[s.input].indentexpr = "GetShIndent()"
  end

  local function send(data)
    if not s.job or vim.fn.chansend(s.job, data) == 0 then
      error("Termode: shell has exited")
    end
  end

  local function run(command)
    send(command .. "\n")
    -- A terminal window follows incoming output while its cursor is on the last line.
    local win = vim.fn.bufwinid(s.output)
    if win ~= -1 then
      api.nvim_win_set_cursor(win, { api.nvim_buf_line_count(s.output), 0 })
    end
  end

  local function submit()
    local lines = api.nvim_buf_get_lines(s.input, 0, -1, false)
    local command = table.concat(lines, "\n")
    if command:find("%S") then
      run(command)
      table.insert(s.history, lines)
      api.nvim_buf_set_lines(s.input, 0, -1, false, { "" })
    end
    s.index, s.saved = nil, nil
    vim.bo[s.input].modified = false
  end

  map("x", config.output_open_file_key, function()
    local win, mode = api.nvim_get_current_win(), vim.fn.mode()
    local first, last = vim.fn.getpos("v"), vim.fn.getpos(".")
    local lines = vim.fn.getregion(first, last, { type = mode })
    local path = #lines == 1 and vim.trim(lines[1]) or ""
    if path == "" or path:find("%c") then return end
    if path == "~" or vim.startswith(path, "~/") then
      path = vim.fn.expand("~") .. path:sub(2)
    end

    local function open_file(absolute)
      if absolute:find("%c") then return end
      local file = M.file_location(absolute)
      local stat = vim.uv.fs_stat(file)
      if not stat or stat.type ~= "file" then return end
      local argument = "'" .. absolute:gsub("'", [['\'']]) .. "'"
      vim.cmd.normal({ args = { vim.keycode("<Esc>") }, bang = true })
      run("\\" .. config.open_command .. " " .. argument)
    end

    if vim.startswith(path, "/") then
      open_file(path)
    else
      M.read_cwd(s, function(cwd)
        if api.nvim_get_current_win() ~= win or api.nvim_get_current_buf() ~= s.output or vim.fn.mode() ~= mode
          or not vim.deep_equal(first, vim.fn.getpos("v")) or not vim.deep_equal(last, vim.fn.getpos(".")) then return end
        if cwd then open_file(cwd .. "/" .. path) end
      end)
    end
  end, s.output)

  local history_menu
  local function browse(step)
    if history_menu then return history_menu.move(step) end
    if vim.fn.pumvisible() == 1 then
      api.nvim_feedkeys(vim.keycode(step < 0 and "<C-p>" or "<C-n>"), "in", false)
      return
    end
    local target = api.nvim_win_get_cursor(0)[1] + step
    if target >= 1 and target <= api.nvim_buf_line_count(s.input) then
      local arrow = step < 0 and "<Up>" or "<Down>"
      api.nvim_feedkeys(vim.keycode(arrow), "in", false)
      return
    end
    local newest = #s.history + 1
    local index = s.index or newest
    local next_index = math.max(1, math.min(newest, index + step))
    if next_index == index then return end
    if not s.index then
      s.saved = api.nvim_buf_get_lines(s.input, 0, -1, false)
    end
    local lines = s.history[next_index] or s.saved
    api.nvim_buf_set_lines(s.input, 0, -1, false, lines)
    local row = step < 0 and 1 or #lines
    api.nvim_win_set_cursor(0, { row, #lines[row] })
    s.index = next_index < newest and next_index or nil
  end

  api.nvim_create_autocmd("BufWriteCmd", { group = group, buffer = s.input, callback = submit })
  api.nvim_create_autocmd("WinEnter", { group = group, buffer = s.output, callback = function()
    if vim.fn.winbufnr(vim.fn.winnr("#")) ~= s.input then return end
    local row = vim.fn.prevnonblank(vim.fn.line("$"))
    if row > 0 then api.nvim_win_set_cursor(0, { row, 0 }) end
  end })
  for _, key in ipairs({ "<C-f>", "<C-b>", "<C-u>", "<C-d>" }) do
    map("n", key, function()
      local win = vim.fn.bufwinid(s.output)
      if win == -1 then return end
      -- An explicit count of 1 would change the half-page scroll distance.
      local count = vim.v.count > 0 and vim.v.count or ""
      api.nvim_win_call(win, function()
        vim.cmd.normal({ args = { count .. vim.keycode(key) }, bang = true })
      end)
    end, s.input)
  end
  map({ "n", "x" }, config.submit_key, submit, s.input)
  map("i", config.submit_key, function()
    if history_menu then return history_menu.accept() end
    if vim.fn.pumvisible() == 1 then
      local accept = vim.fn.complete_info({ "selected" }).selected < 0 and "<C-n><C-y>" or "<C-y>"
      api.nvim_feedkeys(vim.keycode(accept), "in", false)
    else
      submit()
    end
  end, s.input)
  map("i", config.newline_key, "<CR>", s.input)
  map({ "n", "i" }, config.history_prev_keys, function() browse(-1) end, s.input)
  map({ "n", "i" }, config.history_next_keys, function() browse(1) end, s.input)
  if config.history_search_key then
    local search = "<Plug>(TermodeHistorySearch)"
    local function open_history(history)
      local items, seen = {}, {}
      local function add(command)
        if command ~= bash_init and not seen[command] then
          seen[command] = true
          items[#items + 1] = { word = command:gsub("\n", " ↵ "), command = command }
        end
      end

      for i = #s.history, 1, -1 do add(table.concat(s.history[i], "\n")) end
      for i = #history, 1, -1 do add(history[i]) end
      if #items == 0 then return end

      history_menu = require("termode.history_menu").open(s.input, items, config.complete_key, function(command)
        local lines = vim.split(command, "\n", { plain = true })
        api.nvim_buf_set_lines(s.input, 0, -1, false, lines)
        api.nvim_win_set_cursor(0, { #lines, #lines[#lines] })
        s.index, s.saved = nil, nil
      end, function() history_menu = nil end)
    end

    local pending = 0
    map("i", search, function()
      if history_menu then return history_menu.next() end
      pending = pending + 1
      local request, win = pending, api.nvim_get_current_win()
      local deadline = vim.uv.now() + 4000
      local function poll()
        if request ~= pending or api.nvim_get_current_win() ~= win or api.nvim_get_current_buf() ~= s.input
          or vim.fn.mode() ~= "i" then return end
        local history = shell_history(s)
        if history or #s.history > 0 or vim.uv.now() >= deadline then
          open_history(history or {})
        else
          vim.defer_fn(poll, 20)
        end
      end
      poll()
    end, s.input)
    map("n", config.history_search_key, "a" .. search, s.input)
    map("i", config.history_search_key, search, s.input)
  end
  for _, buf in ipairs({ s.input, s.output }) do
    map("n", config.interrupt_key, function() send("\003") end, buf)
  end
  s.env = require("termode.completion").attach(s, config.complete_key, group, config.history_search_key)
  return s
end

-- Read the shell process itself; foreground programs may have their own cwd.
function M.read_cwd(s, callback)
  local pid = vim.fn.jobpid(s.job)
  if vim.fn.has("mac") == 1 then
    vim.system({ "/usr/sbin/lsof", "-a", "-p", tostring(pid), "-d", "cwd", "-Fn0" }, {}, function(result)
      local path = (result.stdout or ""):match("%zn([^%z]+)")
      vim.schedule(function() callback(path) end)
    end)
  else
    callback(vim.uv.fs_readlink("/proc/" .. pid .. "/cwd"))
  end
end

-- Start inside the visible output window, so the PTY inherits its size.
function M.start(s, directory_changed, close_session)
  if s.job then return end
  local pending = false
  local function update(path)
    pending = false
    if path and path ~= s.cwd and api.nvim_buf_is_valid(s.output) then
      s.cwd = path
      directory_changed(s)
    end
  end
  -- Sample after terminal activity, including commands typed in interactive mode.
  local function on_output()
    if pending then return end
    pending = true
    vim.defer_fn(function()
      if not api.nvim_buf_is_valid(s.output) or vim.fn.jobwait({ s.job }, 0)[1] ~= -1 then
        pending = false
        return
      end
      M.read_cwd(s, update)
    end, 250)
  end
  -- Launch via env so Neovim leaves panel cleanup to our on_exit handler.
  local argv = vim.list_extend({ "env" }, s.argv)
  local job = vim.fn.jobstart(argv, {
    term = true,
    env = s.env,
    cwd = s.cwd,
    on_stdout = on_output,
    on_exit = function() vim.schedule(function() close_session(s) end) end,
  })
  if job <= 0 then error("Termode: could not start " .. s.argv[1]) end
  s.job = job
  if s.env and s.env.TERMODE_BASH_INIT then
    -- A profile using the old startup hook may already have loaded the script.
    vim.fn.chansend(job, bash_init .. "\n")
  end
  vim.bo[s.output].modifiable = false
end

return M
