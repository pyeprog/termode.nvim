local api = vim.api
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.o.shell = "/bin/sh"
local term = require("termode")
term.setup()

local tab = api.nvim_get_current_tabpage()
for _, layout in ipairs({ "vertical", "horizontal" }) do
  local code = api.nvim_get_current_win()
  term.toggle()
  vim.cmd("TermodeLayout " .. layout)
  local draft = api.nvim_get_current_buf()
  api.nvim_buf_set_lines(draft, 0, -1, false, { "unfinished" })
  vim.cmd.wincmd("k")
  local output = api.nvim_get_current_buf()
  assert(vim.bo[output].buftype == "terminal")
  api.nvim_set_current_win(code)
  vim.cmd.close()
  term.toggle()
  assert(api.nvim_get_current_tabpage() == tab and #api.nvim_list_wins() == 1)
  assert(vim.bo.buftype == "" and api.nvim_buf_get_name(0) == "")
  assert(vim.deep_equal(api.nvim_buf_get_lines(0, 0, -1, false), { "" }))

  term.toggle()
  vim.cmd.wincmd("k")
  assert(api.nvim_get_current_buf() == output)
  api.nvim_feedkeys("i", "mx", false)
  assert(api.nvim_get_current_buf() == draft and vim.fn.getline(1) == "unfinished")
  term.toggle()
end

vim.cmd.tabnew()
local code = api.nvim_get_current_win()
term.toggle()
api.nvim_set_current_win(code)
vim.cmd.close()
term.toggle()
assert(#api.nvim_list_tabpages() == 1 and api.nvim_get_current_tabpage() == tab)
print("last split passed")
