local M = {}

M.defaults = {
  greeting = "Hello",
  greeting_target = "world",
  greet_on_setup = false,
  header_exts = { "h", "hpp", "hh", "hxx", "h++" },
  impl_indent = "  ",
  impl_open_target = false,
  impl_src_dir = "src",
  impl_keymap = "<leader>gi",
  cmake_update = true,
  cmake_var_prefix = "source_",
  cmake_code_var = "source_code",
  cmake_code_wrap = "${%s}",
  cmake_lists_name = "CMakeLists.txt",
}

function M.merge(opts)
  opts = opts or {}
  return vim.tbl_deep_extend("force", {}, M.defaults, opts)
end

return M
