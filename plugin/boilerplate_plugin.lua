local ok, plugin = pcall(require, "boilerplate_plugin")
if not ok then
  vim.api.nvim_err_writeln("boilerplate_plugin: failed to load module: " .. tostring(plugin))
  return
end

vim.api.nvim_create_user_command("BoilerplateImpl", function(opts)
  local l1 = opts.line1 or vim.fn.line("'<")
  local l2 = opts.line2 or vim.fn.line("'>")
  plugin.implement(0, l1, l2)
end, {
  range = true,
  desc = "Implement selected C++ declarations in a .cpp file",
})

vim.api.nvim_create_user_command("BoilerplateHello", function(opts)
  plugin.hello(opts.args ~= "" and opts.args or nil)
end, {
  nargs = "?",
  desc = "Greet via boilerplate_plugin",
})

vim.api.nvim_create_user_command("BoilerplateRuntime", function()
  plugin.echo_runtime()
end, {
  desc = "Print current Neovim runtime version",
})

vim.keymap.set("n", "<Plug>(BoilerplateHello)", function()
  plugin.hello()
end, { silent = true })

vim.keymap.set("v", "<Plug>(BoilerplateImpl)", function()
  vim.o.operatorfunc = "v:lua.require'boilerplate_plugin'._opfunc"
  vim.api.nvim_feedkeys("g@", "x", false)
end, { silent = true })

local config = require("boilerplate_plugin.config")
vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function()
    if not plugin.impl_keymap_set() then
      plugin.set_impl_keymap(config.defaults.impl_keymap)
    end
  end,
})
