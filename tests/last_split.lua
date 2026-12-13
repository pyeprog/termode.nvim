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

for _, layout in ipairs({ "vertical", "horizontal" }) do
  local editor = api.nvim_get_current_win()
  vim.cmd("TermodeLayout " .. layout)
  if layout == "horizontal" then term.toggle() end
  vim.cmd.tabnew()
  local source = api.nvim_get_current_tabpage()
  local code = api.nvim_get_current_win()
  if layout == "vertical" then term.toggle() end
  api.nvim_set_current_win(code)
  vim.cmd.split()
  vim.cmd.close()
  vim.wait(30, function() return not api.nvim_tabpage_is_valid(source) end)
  assert(api.nvim_get_current_tabpage() == source and api.nvim_win_is_valid(code))

  vim.cmd.close()
  assert(vim.wait(500, function() return not api.nvim_tabpage_is_valid(source) end), layout)
  assert(api.nvim_get_current_tabpage() == tab and api.nvim_get_current_win() == editor)
  local wins = api.nvim_tabpage_list_wins(tab)
  assert(#wins == 3)
  local row, col = unpack(api.nvim_win_get_position(editor))
  for _, win in ipairs(wins) do
    if win ~= editor then
      local r, c = unpack(api.nvim_win_get_position(win))
      assert(layout == "vertical" and c > col or layout == "horizontal" and r > row)
    end
  end
  term.toggle()
  assert(#api.nvim_list_wins() == 1)
end
print("last split passed")
