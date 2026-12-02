-- Run in a separate Neovim process: a successful :qa ends this test.
local api = vim.api
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.o.shell = "/bin/sh"
require("termode").setup()

local code = api.nvim_get_current_buf()
api.nvim_buf_set_name(code, vim.fn.tempname())
api.nvim_buf_set_lines(code, 0, -1, false, { "unsaved code" })
vim.cmd.Termode()
local input = api.nvim_get_current_buf()
api.nvim_buf_set_lines(input, 0, -1, false, { "unfinished command" })
assert(not pcall(vim.cmd.qa), ":qa discarded unsaved code")
assert(vim.bo[code].modified)
assert(api.nvim_buf_get_lines(input, 0, -1, false)[1] == "unfinished command")

api.nvim_buf_call(code, function() vim.cmd.write() end)
api.nvim_buf_set_lines(input, 0, -1, false, { "another unfinished command" })
vim.cmd.qa()
error(":qa should have exited")
