local api = vim.api
vim.opt.runtimepath:prepend(vim.fn.getcwd())
local term = require("termode")
local dir = vim.fn.tempname()
vim.fn.mkdir(dir)
dir = vim.uv.fs_realpath(dir)
local file = dir .. "/some % # | 文件.txt"
vim.fn.writefile({ "opened", "middle", "last" }, file)

for index, opts in ipairs({ { shell = "/bin/bash" }, { shell = "/bin/zsh", open_command = "e", layouts = { "tab" } },
  { shell = "/bin/zsh", open_command = "ffg", layouts = { "float" } } }) do
  term.setup(opts)
  local editor = api.nvim_get_current_win()
  local original = api.nvim_get_current_buf()
  api.nvim_buf_set_lines(original, 0, -1, false, { "unsaved" })
  term.focus(index)
  local draft = api.nvim_get_current_buf()
  local panel = api.nvim_get_current_tabpage()
  local windows = api.nvim_tabpage_list_wins(panel)
  local count = #api.nvim_list_tabpages()
  local existing = vim.fn.bufadd(file)
  local command = "cd " .. vim.fn.shellescape(dir) .. " && " .. (opts.open_command or "e") .. " 'some % # | 文件.txt'"
  if opts.shell == "/bin/bash" then
    api.nvim_buf_set_lines(draft, 0, -1, false, { "alias e=false" })
    vim.cmd.write()
  end
  if (opts.open_command or "e") == "e" then command = command:gsub("&& e ", [[&& \e ]]) end
  local function open(suffix, target, row, col)
    api.nvim_buf_set_lines(draft, 0, -1, false, { command .. suffix })
    vim.cmd.write()
    assert(vim.wait(5000, function() return api.nvim_buf_get_name(0) == target end), "open failed: " .. command .. suffix)
    assert(vim.fn.line(".") == row, "wrong line: " .. command .. suffix)
    if col then assert(vim.fn.col(".") == col, "wrong column: " .. command .. suffix) end
  end
  open(":2", file, 2)
  assert(#api.nvim_list_tabpages() == count + 1 and api.nvim_get_current_tabpage() ~= panel)
  assert(vim.fn.getline(1) == "opened" and api.nvim_win_get_buf(editor) == original)
  assert(api.nvim_get_current_buf() == existing and vim.bo[existing].buflisted)
  assert(vim.bo[original].modified)
  local file_tab = api.nvim_get_current_tabpage()
  if opts.layouts and opts.layouts[1] == "tab" then
    term.toggle()
    assert(api.nvim_get_current_tabpage() == panel and #api.nvim_list_tabpages() == count + 1)
    term.toggle()
    assert(api.nvim_get_current_tabpage() == file_tab and api.nvim_get_current_buf() == existing)
    vim.cmd.tabclose()
    term.focus(index)
  elseif opts.layouts and opts.layouts[1] == "float" then
    assert(#api.nvim_tabpage_list_wins(file_tab) == 1 and #api.nvim_tabpage_list_wins(panel) == 1)
    vim.cmd.tabclose()
    assert(api.nvim_get_current_win() == editor)
    term.focus(index)
    assert(api.nvim_get_current_buf() == draft)
  else
    assert(#api.nvim_tabpage_list_wins(file_tab) == 3)
    vim.cmd.tabclose()
    assert(api.nvim_get_current_tabpage() == panel and vim.deep_equal(api.nvim_tabpage_list_wins(panel), windows))
    assert(api.nvim_get_current_buf() == draft)
    -- Reopening without a valid line should preserve the previous position.
    for _, suffix in ipairs({ "", ":0", ":-1", ":abc", ":1.5", ":" }) do
      open(suffix, file, 2)
      vim.cmd.tabclose()
    end
    open(":99999", file, 3)
    vim.cmd.tabclose()
    open(":2:4", file, 2, 4)
    vim.cmd.tabclose()
    vim.fn.writefile({ "literal" }, file .. ":42")
    open(":42", file .. ":42", 1)
    vim.cmd.tabclose()
  end
  vim.cmd.TermodeClose()
  vim.cmd.enew()
end
print("open file passed")
