-- Run from the repository root: nvim --clean --headless -l tests/directory_history.lua
local root = vim.fn.getcwd()
local tmp = vim.fn.tempname()
local dirs = { tmp .. "/first % project", tmp .. "/second project" }
for _, path in ipairs(dirs) do assert(vim.fn.mkdir(path, "p") == 1) end

local function launch(script)
  return vim.system({ vim.v.progpath, "--clean", "--headless",
    "-c", "lua vim.opt.runtimepath:prepend(vim.fn.getcwd()); require('termode').setup()",
    "-c", "lua local ok, err = pcall(function() " .. script ..
      " end); if not ok then print(err); vim.cmd('cquit 1') end", "-c", "qa!" },
    { cwd = root, env = { XDG_STATE_HOME = tmp .. "/state" }, text = true })
end

local writers = {}
for _, path in ipairs(dirs) do
  writers[#writers + 1] = launch(("vim.cmd.lcd(vim.fn.fnameescape(%q))"):format(path))
end
for _, writer in ipairs(writers) do
  local result = writer:wait()
  assert(result.code == 0, result.stderr)
end

local result = launch(([[
  local matches = vim.fn.getcompletion('TermodeCd ', 'cmdline')
  for _, path in ipairs({ %q, %q }) do
    path = vim.uv.fs_realpath(path)
    local candidate = vim.fn.fnameescape(path)
    assert(vim.tbl_contains(matches, candidate), vim.inspect(matches))
    vim.cmd('TermodeCd ' .. candidate)
    assert(vim.fn.getcwd(-1, 0) == path and #vim.api.nvim_list_wins() == 1)
  end
]]):format(dirs[1], dirs[2])):wait()
assert(result.code == 0, result.stderr)
vim.env.XDG_STATE_HOME = tmp .. "/state"
vim.opt.runtimepath:prepend(root)
require("termode").setup()
local function candidates() return vim.fn.getcompletion("TermodeCd ", "cmdline") end
assert(#candidates() > 0)
local cleared = launch([[
  local cwd, win = vim.fn.getcwd(), vim.api.nvim_get_current_win()
  vim.cmd.TermodeClearCwdHistory()
  assert(vim.fn.getcwd() == cwd and vim.api.nvim_get_current_win() == win)
  assert(#vim.fn.getcompletion('TermodeCd ', 'cmdline') == 0)
]]):wait()
assert(cleared.code == 0, cleared.stderr)
assert(#candidates() == 0)
vim.cmd.lcd(vim.fn.fnameescape(dirs[1]))
assert(vim.deep_equal(candidates(), { vim.fn.fnameescape(vim.uv.fs_realpath(dirs[1])) }))
print("cross-session directory history passed")
