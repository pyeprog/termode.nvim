-- Run from the repository root: nvim --clean --headless -l tests/follow_path.lua
local root = vim.fn.getcwd()
local home = vim.fn.tempname()
vim.fn.mkdir(home, "p")
home = assert(vim.uv.fs_realpath(home))
local directory = "test directory"
local file = directory .. "/some ' % # | 文件.txt"
vim.fn.mkdir(home .. "/" .. directory)
vim.fn.writefile({ "opened", "middle", "last" }, home .. "/" .. file)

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
  request("nvim_buf_set_lines", input, 0, -1, false, {
    "alias e=false",
    "printf '  %s  \\n' " .. table.concat(vim.tbl_map(vim.fn.shellescape, { directory, file, file .. ":2", separator }), " "),
  })
  run([[vim.cmd.write()]])
  assert(vim.wait(5000, function()
    return vim.tbl_contains(output_lines(), "  " .. separator .. "  ") and prompt_ready()
  end), vim.inspect(output_lines()))

  local draft = { "echo draft", "second line" }
  request("nvim_buf_set_lines", input, 0, -1, false, draft)
  run([[vim.fn.setreg('"', "preserved register")]])
  local function select(path, motion)
    local row = vim.fn.index(output_lines(), "  " .. path .. "  ") + 1
    assert(row > 0)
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

  local tabs = #request("nvim_list_tabpages")
  select(file, "v$")
  expect(function() return request("nvim_buf_get_name", 0) == home .. "/" .. file end, "open selected file")
  assert(#request("nvim_list_tabpages") == tabs + 1)
  check_preserved()
  run([[vim.cmd.tabclose()]])
  expect(prompt_ready, "shell prompt after opening file")
  select(file .. ":2", "V")
  expect(function() return request("nvim_buf_get_name", 0) == home .. "/" .. file end, "open selected location")
  assert(request("nvim_win_get_cursor", 0)[1] == 2)
  check_preserved()
end, debug.traceback)

vim.fn.jobstop(job)
vim.fn.delete(home, "rf")
assert(ok, err)
print("visual file opening passed")
