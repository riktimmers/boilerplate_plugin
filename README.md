# boilerplate_plugin

A minimal Neovim 10.0 Lua utility plugin scaffold (runtimepath layout).

## Install

```lua
vim.pack.add({
  "https://github.com/your-user/boilerplate_plugin",
})
```

Or with a plugin manager that uses `runtimepath` (no `plugin/` entry required):

```lua
{
  "your-user/boilerplate_plugin",
  opts = { greeting = "Hi", greeting_target = "neovim" },
}
```

## Usage

```lua
require("boilerplate_plugin").setup({
  greeting = "Hi",
  greeting_target = "neovim",
  greet_on_setup = true,
})
```

Commands:

- `:BoilerplateHello [name]` — greet a target.
- `:BoilerplateRuntime` — print the current Neovim version.
- `<Plug>(BoilerplateHello)` — keymap hook ready to be mapped.

## Implement C++ declarations (`:BoilerplateImpl`)

Generates boilerplate definitions for C++ function declarations selected in a
header file, writing them into a `.cpp` file.

**Requirements**

- Neovim >= 10.0
- The tree-sitter **C++** parser (`class`/`struct` qualified names rely on it):
  ```vim
  :TSInstall cpp
  ```
  Without it, `:BoilerplateImpl` reports an error. This is a hard requirement.

**Usage**

1. Open a C++ header (`.h`/`.hpp`/...).
2. Visually select one or more function declaration lines.
3. Run:
   ```vim
   :'<,'>BoilerplateImpl
   ```
   or press the default mapping `<leader>gi` while the lines are selected.
4. When prompted, confirm (or edit) the destination `.cpp` path. The default
   maps the header's `include` directory to `src` (e.g. `include/foo.h` →
   `src/foo.cpp`); if there is no `include` segment, the `.cpp` is placed next
   to the header. Override the subdir name via `impl_src_dir`.

**Behavior**

- Free functions become `Ret name(Args) { }`; class/struct methods get the
  `Class::` qualifier (`void Widget::draw(int x) { }`).
- Default argument values are stripped from the generated parameter list.
- `#include "header.h"` is added to the target if not already present (after
  the last existing `#include`).
- Stubs are appended at the end of the target file.
- The target `.cpp` is written to disk (and, if it is already open in a buffer,
  that buffer is updated in place). You stay in the header; the plugin does not
  switch to the `.cpp`.
- Pure-virtual (`= 0`), `= default`, `= delete`, and already-defined (bodies)
  declarations are skipped.

**Known limitation**

Functions declared inside a `namespace` (not a class) are emitted without the
`ns::` qualifier, since namespace wrapping was intentionally omitted. Wrap them
yourself or move them into a class to get qualification.

**Options**

```lua
require("boilerplate_plugin").setup({
  header_exts = { "h", "hpp", "hh", "hxx", "h++" }, -- file types treated as headers
  impl_indent = "  ",        -- indentation inside generated bodies
  impl_open_target = false,  -- jump to the .cpp after implementing (default: stay in header)
  impl_src_dir = "src",      -- subdir that replaces "include" in the default target path
  impl_keymap = "<leader>gi",-- visual-mode mapping ("" to disable)
})
```

Health check:

```vim
:checkhealth boilerplate_plugin
```
