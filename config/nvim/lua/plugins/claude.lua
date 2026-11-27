return {
  "coder/claudecode.nvim",
  opts = {
    terminal = {
      split_side = "right", -- "left" or "right"
      split_width_percentage = 0.50,
    },
    diff_opts = {
      layout = "horizontal", -- "vertical" or "horizontal"
      keep_terminal_focus = true, -- If true, moves focus back to terminal after diff opens
    },
  },
}
