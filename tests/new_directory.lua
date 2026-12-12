-- Run from the repository root: nvim --clean --headless -l tests/new_directory.lua
local api = vim.api
local root = vim.fn.getcwd()
vim.opt.runtimepath:prepend(root)
vim.o.shell = "/bin/sh"
vim.o.swapfile = false
vim.g.mapleader = ","
require("termode").setup()

local function check_pwd(dir)
  local output = api.nvim_win_get_buf(vim.fn.win_getid(vim.fn.winnr("k")))
  api.nvim_buf_set_lines(0, 0, -1, false, { [[printf '<%s>\n' "$(pwd -P)"]] })
  vim.cmd.write()
  assert(vim.wait(2000, function()
    local screen = table.concat(api.nvim_buf_get_lines(output, 0, -1, false))
    return screen:find("<" .. vim.uv.fs_realpath(dir) .. ">", 1, true) ~= nil
  end), dir)
end

local function file_shell()
  api.nvim_feedkeys(",tf", "mx", false)
end

assert(not pcall(vim.cmd, "TermodeNew %:p:h"))
assert(not pcall(vim.cmd, "TermodeNew does-not-exist"))
assert(#api.nvim_tabpage_list_wins(0) == 1)
local dir = vim.fn.tempname() .. " with spaces"
vim.fn.mkdir(dir, "p")
vim.cmd.edit(vim.fn.fnameescape(dir .. "/example.lua"))
vim.cmd.TermodeNew()
check_pwd(root)
file_shell()
check_pwd(dir)
require("termode").toggle()
file_shell()
check_pwd(dir)
vim.cmd("TermodeNew " .. vim.fn.fnameescape(dir))
check_pwd(dir)
assert(vim.fn.mkdir(dir .. "/child") == 1)
vim.cmd("TermodeNew child")
check_pwd(dir .. "/child")
assert(vim.fn.delete(dir .. "/child", "d") == 0)
require("termode").focus(1)
check_pwd(root)
assert(vim.fn.getcwd() == root)

require("termode").toggle()
local work = vim.fn.tempname()
assert(vim.fn.mkdir(work) == 1)
vim.cmd.cd(work)
vim.cmd.TermodeNew()
check_pwd(work)
assert(vim.fn.delete(work, "d") == 0)
vim.cmd.TermodeNew()
check_pwd(dir)
vim.cmd.TermodeClose()
vim.cmd.cd(root)
assert(vim.fn.delete(dir, "d") == 0)
vim.cmd("TermodeNew %:p:h")
check_pwd(vim.fn.expand("~"))
print("shell startup directories passed")
