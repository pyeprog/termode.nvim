local api = vim.api
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.o.shell = "/bin/sh"
local term = require("termode")
term.setup()

local inputs = {}
local function open(id, name)
  term.focus(id)
  vim.cmd.stopinsert()
  vim.cmd("TermodeRename " .. name)
  inputs[id] = api.nvim_get_current_buf()
end

open(8, "build")
open(4, "build")
open(5, "api server")
open(6, "worker")
open(7, "6")

vim.cmd("TermodeClose 99 missing bui")
assert(api.nvim_get_current_buf() == inputs[7])
local choices = vim.fn.getcompletion("TermodeClose ", "cmdline")
for _, choice in ipairs({ "4", "5", "6", "7", "8", "build", '"api server"', '"6"', "worker" }) do
  assert(vim.tbl_contains(choices, choice), choice)
end
assert(vim.deep_equal(vim.fn.getcompletion("TermodeClose 6 bui", "cmdline"), { "build" }))
assert(vim.deep_equal(vim.fn.getcompletion("TermodeClose 6 api", "cmdline"), { '"api server"' }))
assert(vim.deep_equal(vim.fn.getcompletion('TermodeClose 6 "api s', "cmdline"), { 'server"' }))

vim.cmd([[TermodeClose 6 build 99 missing "api server" build]])
for _, id in ipairs({ 4, 5, 6 }) do assert(not api.nvim_buf_is_valid(inputs[id])) end
assert(api.nvim_get_current_buf() == inputs[7] and api.nvim_buf_is_valid(inputs[8]))
vim.cmd([[TermodeClose "6"]])
assert(not api.nvim_buf_is_valid(inputs[7]) and api.nvim_get_current_buf() == inputs[8])
vim.cmd.TermodeClose()
assert(not api.nvim_buf_is_valid(inputs[8]) and #api.nvim_tabpage_list_wins(0) == 1)

for _, id in ipairs({ 4, 5, 6 }) do open(id, "shell") end
vim.cmd("TermodeClose 6 4 5")
for _, id in ipairs({ 4, 5, 6 }) do assert(not api.nvim_buf_is_valid(inputs[id])) end
assert(#api.nvim_tabpage_list_wins(0) == 1)

local first = api.nvim_get_current_win()
vim.cmd.tabnew()
local second = api.nvim_get_current_win()
open(2, "hidden")
open(5, "build")
api.nvim_set_current_win(first)
open(9, "build")
vim.cmd.TermodeCloseAll()
for _, id in ipairs({ 2, 5, 9 }) do assert(not api.nvim_buf_is_valid(inputs[id])) end
assert(#vim.fn.getcompletion("TermodeClose ", "cmdline") == 0)
assert(#api.nvim_list_wins() == 2 and api.nvim_get_current_win() == first and api.nvim_win_is_valid(second))
vim.cmd.TermodeCloseAll()
assert(#api.nvim_list_wins() == 2)
print("session closing passed")
