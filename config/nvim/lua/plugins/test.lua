-- Tests in the editor: LazyVim's test.core extra runs neotest and names no adapter of its own.
-- This one runs vitest (<leader>t...: the nearest test, the file, the summary, the output).
return {
  {
    "nvim-neotest/neotest",
    dependencies = { "marilari88/neotest-vitest" },
    opts = { adapters = { "neotest-vitest" } },
  },
}
