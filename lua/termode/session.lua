local api = vim.api
local map = require("termode.map")
local M = {}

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

  local function submit()
    local lines = api.nvim_buf_get_lines(s.input, 0, -1, false)
    local command = table.concat(lines, "\n")
    if command:find("%S") then
      send(command .. "\n")
      -- A terminal window follows incoming output while its cursor is on the last line.
      local win = vim.fn.bufwinid(s.output)
      if win ~= -1 then
        api.nvim_win_set_cursor(win, { api.nvim_buf_line_count(s.output), 0 })
      end
      table.insert(s.history, lines)
      api.nvim_buf_set_lines(s.input, 0, -1, false, { "" })
    end
    s.index, s.saved = nil, nil
    vim.bo[s.input].modified = false
  end

  local function browse(step)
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
  map({ "n", "x" }, config.submit_key, submit, s.input)
  map("i", config.submit_key, function()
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
    local searching = false
    map("i", search, function()
      if searching then
        if vim.fn.pumvisible() == 1 then api.nvim_feedkeys(vim.keycode("<C-n>"), "in", false) end
        return
      end
      if #s.history == 0 then return end
      local items, seen = {}, {}
      for i = #s.history, 1, -1 do
        local command = table.concat(s.history[i], "\n")
        if not seen[command] then
          seen[command] = true
          items[#items + 1] = { word = command:gsub("\n", " ↵ "), user_data = i, dup = 1 }
        end
      end

      local draft = api.nvim_buf_get_lines(s.input, 0, -1, false)
      local cursor = api.nvim_win_get_cursor(0)
      local options = vim.bo[s.input].completeopt
      vim.bo[s.input].completeopt = "menuone,noselect,fuzzy,nosort"
      vim.fn.complete(1, items)
      searching = true
      api.nvim_create_autocmd("CompleteDone", { group = group, buffer = s.input, once = true,
        callback = function()
          searching = false
          vim.bo[s.input].completeopt = options
          local reason = vim.v.event.reason
          local lines = s.history[tonumber(vim.v.completed_item.user_data)]
          if reason == "accept" and lines then
            api.nvim_buf_set_lines(s.input, 0, -1, false, lines)
            api.nvim_win_set_cursor(0, { #lines, #lines[#lines] })
            s.index, s.saved = nil, nil
          elseif reason == "cancel" then
            api.nvim_buf_set_lines(s.input, 0, -1, false, draft)
            api.nvim_win_set_cursor(0, cursor)
          end
        end })
    end, s.input)
    map("n", config.history_search_key, "a" .. search, s.input)
    map("i", config.history_search_key, search, s.input)
  end
  for _, buf in ipairs({ s.input, s.output }) do
    map("n", config.interrupt_key, function() send("\003") end, buf)
  end
  s.env = require("termode.completion").attach(s, config.complete_key, group)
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
function M.start(s, refresh, close_session)
  if s.job then return end
  local pending = false
  local function update(path)
    pending = false
    if path and path ~= s.cwd and api.nvim_buf_is_valid(s.output) then
      s.cwd = path
      refresh()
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
    vim.fn.chansend(job, ' [[ -z ${TERMODE_BASH_INIT-} ]] || builtin source "$TERMODE_BASH_INIT"\n')
  end
  vim.bo[s.output].modifiable = false
end

return M
