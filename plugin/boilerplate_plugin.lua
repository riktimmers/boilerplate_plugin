local ok, plugin = pcall(require, "boilerplate_plugin")
if not ok then
  vim.api.nvim_err_writeln("boilerplate_plugin: failed to load module: " .. tostring(plugin))
  return
end

plugin._autoload()
