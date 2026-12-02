local job = vim.fn.jobstart({vim.v.progpath, "--clean", "--embed", "-i", "NONE"}, {rpc=true})
local function request(method, ...) return vim.rpcrequest(job, method, ...) end
local function run(code) return request("nvim_exec_lua", code, {}) end
request("nvim_ui_attach", 100, 32, {rgb=true})
run([[vim.opt.rtp:prepend(vim.fn.getcwd()); vim.o.shell="/bin/zsh"; vim.g.mapleader=" "; local t=require("termode"); t.setup(); t.focus(1)]])
assert(run([[return vim.fn.mapcheck(" ", "i") == "" and vim.fn.maparg(" t?", "n"):find("TermodeHelp") ~= nil]]))
request("nvim_input", " t?")
assert(vim.wait(1000, function() return run([[return vim.fn.mode() == "i" and vim.fn.getline(".") == " t?"]]) end))
request("nvim_input", "<C-u>")
for row=1,3 do
  request("nvim_input", row == 1 and "if true; then" or (row == 2 and "<S-CR>echo ok" or "<S-CR>fi"))
  local view
  assert(vim.wait(1000,function()
    view=run([[return {vim.api.nvim_win_get_height(0), vim.fn.line("w0"), vim.fn.line("w$"), vim.fn.line(".")} ]])
    return vim.deep_equal(view,{row,1,row,row})
  end),vim.inspect(view))
end
local lines = run([[return vim.api.nvim_buf_get_lines(0,0,-1,false)]])
assert(lines[2]:match("^%s+echo ok$") and lines[3]=="fi", vim.inspect(lines))
request("nvim_input", "<CR>")
assert(vim.wait(1000, function() return run([[return vim.api.nvim_buf_line_count(0)==1 and vim.fn.getline(1)==""]]) end))
vim.fn.jobstop(job)
print("multiline input viewport passed")
