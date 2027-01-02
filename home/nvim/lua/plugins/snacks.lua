return {
  {
    "folke/snacks.nvim",
    opts = {
      -- Enable inline image, PDF, LaTeX & Typst math rendering in Kitty
      image = {
        enabled = true,
      },
      -- Point SQLite3 FFI directly to NixOS's libsqlite3.so (exported by Home Manager)
      picker = {
        db = {
          sqlite3_path = vim.env.SNACKS_SQLITE3_PATH,
        },
      },
    },
  },
}
