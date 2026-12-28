-- Run from the repository root: nvim --clean --headless -l tests/follow_path.lua
local root = vim.fn.getcwd()
local home = vim.fn.tempname()
vim.fn.mkdir(home, "p")
home = assert(vim.uv.fs_realpath(home))
local directory = "test directory"
local file = directory .. "/some ' % # | 文件.txt"
vim.fn.mkdir(home .. "/" .. directory)
vim.fn.writefile({ "opened", "middle", "last" }, home .. "/" .. file)
vim.fn.mkdir(home .. "/src")
local source = "src/main.py"
vim.fn.writefile({ "first", "甲乙abc", "last" }, home .. "/" .. source)
vim.fn.writefile({ "plain" }, home .. "/Makefile")
vim.fn.writefile({ "literal" }, home .. "/src/main.py:42")

local job = vim.fn.jobstart({ vim.v.progpath, "--clean", "--embed", "-i", "NONE" }, {
  rpc = true, cwd = home,
  env = { HOME = home, ZDOTDIR = home, XDG_STATE_HOME = home, NVIM_LOG_FILE = home .. "/nvim.log", PROMPT = "ready> " },
})
local function request(method, ...) return vim.rpcrequest(job, method, ...) end
local function run(code, ...) return request("nvim_exec_lua", code, { ... }) end
local function keys(input) request("nvim_input", input) end
local function expect(check, message) assert(vim.wait(5000, check), message) end

local ok, err = xpcall(function()
  request("nvim_ui_attach", 160, 32, { rgb = true })
  run([[vim.opt.rtp:prepend(...)
    vim.o.cmdheight = 4
    require("termode").setup({ shell = "/bin/zsh", shell_args = { "-f" }, layouts = { "horizontal" } })
    vim.cmd.Termode()]], root)
  local input = request("nvim_get_current_buf")
  local output = run([[return vim.fn.win_getid(vim.fn.winnr("k"))]])
  local terminal = request("nvim_win_get_buf", output)
  local function output_lines() return request("nvim_buf_get_lines", terminal, 0, -1, false) end
  local function transcript() return vim.trim(table.concat(output_lines(), "\n")) end
  local function prompt_ready() return transcript():match("[^\n]*$") == "ready>" end
  expect(prompt_ready, "shell prompt")
  local separator = "path missing"
  -- Expected cursor positions use Neovim's zero-based byte offsets.
  local cases = {
    { file .. ":2", file, { 2, 0 } },
    { 'File "' .. file .. '", line 2, column 4, in run', file, { 2, 3 } },
    { "error at src/main.py:2:3: bad syntax", source, { 2, 6 } },
    { "src/main.py:3 error in run", source, { 3, 0 } },
    { "src/main.py:1.5", source, { 3, 0 } },
    { "src/main.py: line 2, column 2", source, { 2, 3 } },
    { "warning: 'missing' in 'src/main.py' L 3 C 2", source, { 3, 1 } },
    { "see `src/main.py` at Line 2, Col 4", source, { 2, 7 } },
    { "trace (src/ma\nin.py:1:3)", source, { 1, 2 } },
    { "failed: src/main.py\nLine 3 Column 99", source, { 3, 3 } },
    { "also see src/main.py L2C3", source, { 2, 6 } },
    { "see 'src/main.py':1:3", source, { 1, 2 } },
    { "src/main.py failed before unknown.py line 2", source, { 1, 2 } },
    { "use \"Makefile\" instead of src/main.py:2:3", "Makefile", { 1, 0 } },
    { "src/main.py:42", "src/main.py:42", { 1, 0 } },
  }
  local samples = { directory, file, separator }
  for _, case in ipairs(cases) do table.insert(samples, case[1]) end
  request("nvim_buf_set_lines", input, 0, -1, false, {
    "printf '  %b  \\n' " .. table.concat(vim.tbl_map(function(text)
      return vim.fn.shellescape((text:gsub("\n", "\\n")))
    end, samples), " "),
  })
  run([[vim.cmd.write()]])
  assert(vim.wait(5000, function()
    return vim.tbl_contains(output_lines(), "  " .. separator .. "  ") and prompt_ready()
  end), vim.inspect(output_lines()))

  local draft = { "echo draft", "second line" }
  request("nvim_buf_set_lines", input, 0, -1, false, draft)
  run([[vim.fn.setreg('"', "preserved register")]])
  local function select(path, motion)
    local first = vim.split("  " .. path .. "  ", "\n")[1]
    local row = vim.fn.index(output_lines(), first) + 1
    assert(row > 0, first)
    request("nvim_set_current_win", output)
    request("nvim_win_set_cursor", output, { row, 0 })
    keys(motion)
    expect(function() return run([[return vim.fn.mode()]]) == motion:sub(1, 1) end, "Visual selection")
    keys("<CR>")
  end
  local function check_preserved()
    assert(vim.deep_equal(request("nvim_buf_get_lines", input, 0, -1, false), draft))
    assert(run([[return vim.fn.getreg('"')]]) == "preserved register")
  end

  for _, path in ipairs({ directory, separator }) do
    local messages = run([[return vim.fn.execute("messages")]])
    local before = transcript()
    select(path, "V")
    assert(not vim.wait(500, function()
      return run([[return vim.fn.mode() ~= "V" or vim.fn.execute("messages") ~= ...]], messages)
        or transcript() ~= before
    end), "ignored selection should stay silent: " .. path)
    assert(run([[return vim.fn.getcwd(-1, 0)]]) == home)
    check_preserved()
    keys("<Esc>")
    expect(function() return run([[return vim.fn.mode()]]) == "n" end, "leave selection")
  end

  run([[require("termode").interact()]])
  expect(function() return run([[return vim.fn.mode()]]) == "t" end, "shell interaction")
  keys("echo pending<C-[>")
  local function pending() return vim.endswith(transcript(), "ready> echo pending") end
  expect(function() return pending() and run([[return vim.fn.mode()]]) == "n" end, "pending shell command")
  local tabs = #request("nvim_list_tabpages")
  select(file, "v$")
  expect(function() return request("nvim_buf_get_name", 0) == home .. "/" .. file end, "open selected file")
  assert(#request("nvim_list_tabpages") == tabs + 1)
  check_preserved()
  for _, case in ipairs(cases) do
    run([[vim.cmd.tabclose()]])
    assert(pending(), "opening a file changed the pending shell command")
    select(case[1], case[1]:find("\n") and "Vj" or "V")
    expect(function() return request("nvim_buf_get_name", 0) == home .. "/" .. case[2] end, case[1])
    local cursor = request("nvim_win_get_cursor", 0)
    assert(vim.deep_equal(cursor, case[3]), case[1] .. ": " .. vim.inspect(cursor))
    check_preserved()
  end
  assert(pending(), "opening a file changed the pending shell command")
end, debug.traceback)

vim.fn.jobstop(job)
vim.fn.delete(home, "rf")
assert(ok, err)
print("visual file opening passed")
