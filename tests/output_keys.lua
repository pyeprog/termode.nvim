-- Run from the repository root: nvim --clean --headless -l tests/output_keys.lua
local home = vim.fn.tempname()
vim.fn.mkdir(home, "p")
local job = vim.fn.jobstart({ vim.v.progpath, "--clean", "--embed", "-i", "NONE" }, {
  rpc = true, env = { HOME = home, ZDOTDIR = home, PROMPT = "ready> " },
})
local function request(method, ...) return vim.rpcrequest(job, method, ...) end
local function run(code) return request("nvim_exec_lua", code, {}) end
local function keys(input) request("nvim_input", input) end
local function expect(check, message) assert(vim.wait(3000, check), message) end
request("nvim_ui_attach", 100, 32, { rgb = true })
run([[vim.opt.rtp:prepend(vim.fn.getcwd())
  require("termode").setup({shell = "/bin/zsh", shell_args = {"-f"}, complete_key = false})
  vim.cmd.Termode()]])
local input = request("nvim_get_current_buf")
local output = run([[return vim.fn.win_getid(vim.fn.winnr("k"))]])
local terminal = request("nvim_win_get_buf", output)
local function screen()
  local lines = request("nvim_buf_get_lines", terminal, 0, -1, false)
  return vim.trim(table.concat(lines, "\n")):match("[^\n]*$")
end
expect(function() return screen() == "ready>" end, "shell prompt")
local draft = { "first", "abc" }
request("nvim_buf_set_lines", input, 0, -1, false, draft)
for _, key in ipairs({ "dd", "D", "cc", "C", "S", "r", "R" }) do
  run([[require("termode").interact()]])
  expect(function() return run([[return vim.fn.mode()]]) == "t" end, "terminal interaction")
  keys("pending-command<Left><Left><C-[>")
  expect(function() return screen() == "ready> pending-command" and run([[return vim.fn.mode()]]) == "n" end, "pending command")
  local cursor = request("nvim_win_get_cursor", output)
  keys(key)
  expect(function() return screen() == "ready>" end, key .. " should erase the pending command")
  if key == "dd" or key == "D" then
    assert(request("nvim_get_current_win") == output and run([[return vim.fn.mode()]]) == "n")
    assert(vim.deep_equal(request("nvim_win_get_cursor", output), cursor))
  else
    expect(function() return request("nvim_get_current_buf") == input and run([[return vim.fn.mode()]]) == "i" end, key)
    keys("<Esc>")
  end
  assert(vim.deep_equal(request("nvim_buf_get_lines", input, 0, -1, false), draft))
end
local input_win = request("nvim_get_current_win")
for _, case in ipairs({
  { '"a2p', "v", "X", { "first", "abXXc" }, { 2, 2 } },
  { '"a2P', "v", "X", { "first", "aXXbc" }, { 2, 2 } },
  { '"ap', "V", { "XY", "ZW" }, { "first", "abc", "XY", "ZW" }, { 3, 0 } },
  { '"aP', "V", { "XY", "ZW" }, { "first", "XY", "ZW", "abc" }, { 3, 1 } },
}) do
  local keys_to_put, regtype, contents, expected, cursor = unpack(case)
  request("nvim_buf_set_lines", input, 0, -1, false, draft)
  request("nvim_win_set_cursor", input_win, { 2, 1 })
  request("nvim_set_current_win", output)
  request("nvim_exec_lua", [[local text, kind = ...; vim.fn.setreg("a", text, kind)]], { contents, regtype })
  keys(keys_to_put)
  expect(function()
    return request("nvim_get_current_buf") == input
      and vim.deep_equal(request("nvim_buf_get_lines", input, 0, -1, false), expected)
  end, keys_to_put)
  assert(vim.deep_equal(request("nvim_win_get_cursor", input_win), cursor), keys_to_put .. " cursor")
  assert(run([[return vim.fn.mode()]]) == "n")
end
vim.fn.jobstop(job)
print("output editing keys passed")
