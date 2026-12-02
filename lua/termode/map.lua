-- Each action accepts one key, several aliases, or false.
return function(mode, keys, action, buffer)
  if not keys then return end
  for _, key in ipairs(type(keys) == "table" and keys or { keys }) do
    vim.keymap.set(mode, key, action, { buffer = buffer })
  end
end
