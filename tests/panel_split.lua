local api = vim.api
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.o.shell = "/bin/sh"
local term = require("termode")
term.setup()

local editor = api.nvim_get_current_win()
term.toggle()
for _, layout in ipairs({ "vertical", "horizontal", "tab", "float" }) do
  vim.cmd("TermodeLayout " .. layout)
  local input = api.nvim_get_current_win()
  local draft = api.nvim_get_current_buf()
  api.nvim_buf_set_lines(draft, 0, -1, false, { "unfinished" })
  term.toggle(2)
  assert(api.nvim_get_current_buf() ~= draft)
  term.toggle(1)
  assert(api.nvim_win_get_buf(input) == draft)
  assert(not vim.wo[editor].winfixbuf)
  local original = api.nvim_tabpage_list_wins(0)
  for _, win in ipairs(original) do
    if win == input or vim.bo[api.nvim_win_get_buf(win)].buftype == "terminal" then
      api.nvim_set_current_win(win)
      local buf = api.nvim_get_current_buf()
      local ok, err = pcall(vim.cmd.edit, "README.md")
      assert(not ok and err:match("E1513"), layout .. " allowed :edit in a panel")
      assert(api.nvim_win_get_buf(win) == buf)
      for _, cmd in ipairs({ "sp", "vsp", "wincmd s", "wincmd v" }) do
        vim.cmd(cmd)
        assert(vim.wait(250, function()
          return api.nvim_get_current_win() == win and vim.deep_equal(api.nvim_tabpage_list_wins(0), original)
        end), layout .. " " .. cmd .. " split the panel")
        assert(vim.fn.getbufline(draft, 1)[1] == "unfinished")
      end
    end
  end
end
term.toggle()
assert(api.nvim_get_current_win() == editor)
term.toggle()
api.nvim_set_current_win(editor)
vim.cmd.vsplit()
local duplicate = api.nvim_get_current_win()
vim.wait(20)
assert(duplicate ~= editor and api.nvim_win_is_valid(duplicate))
print("panel split guard passed")
