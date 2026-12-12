local api = vim.api
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.o.shell = "/bin/sh"
vim.o.number, vim.o.relativenumber = true, true
local term = require("termode")

for _, layout in ipairs({ "vertical", "horizontal", "tab", "float" }) do
  term.setup({ layouts = { layout } })
  for _, id in ipairs({ 1, 2 }) do
    term.focus(id)
    vim.cmd.stopinsert()
    local input = api.nvim_get_current_win()
    for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
      if win == input or vim.bo[api.nvim_win_get_buf(win)].buftype == "terminal" then
        api.nvim_set_current_win(win)
        assert(not vim.wo.number and not vim.wo.relativenumber, layout .. " panel shows numbers")
        vim.cmd("vert new")
        assert(vim.wo.number and vim.wo.relativenumber, layout .. " split lost numbers")
        vim.cmd.close()
      end
    end
  end
  term.toggle()
end
print("split line numbers passed")
