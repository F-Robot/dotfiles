return {
  "folke/snacks.nvim",
  priority = 1000,
  lazy = false,
  ---@type snacks.Config
  opts = {
    bigfile = { enabled = true },
    dashboard = {
      enabled = true,
      preset = {
        -- Defaults to a picker that supports `fzf-lua`, `telescope.nvim` and `mini.pick`
        ---@type fun(cmd:string, opts:table)|nil
        pick = nil,
        -- Used by the `keys` section to show keymaps.
        -- Set your custom keymaps here.
        -- When using a function, the `items` argument are the default keymaps.
        ---@type snacks.dashboard.Item[]
        keys = {
          { icon = " ", key = "f", desc = "Find File", action = ":lua Snacks.dashboard.pick('files')" },
          { icon = " ", key = "n", desc = "New File", action = ":ene | startinsert" },
          { icon = " ", key = "g", desc = "Find Text", action = ":lua Snacks.dashboard.pick('live_grep')" },
          { icon = " ", key = "r", desc = "Recent Files", action = ":lua Snacks.dashboard.pick('oldfiles')" },
          {
            icon = " ",
            key = "c",
            desc = "Config",
            action = ":lua Snacks.dashboard.pick('files', {cwd = vim.fn.stdpath('config')})",
          },
          { icon = " ", key = "s", desc = "Restore Session", section = "session" },
          { icon = "󰒲 ", key = "L", desc = "Lazy", action = ":Lazy", enabled = package.loaded.lazy ~= nil },
          { icon = " ", key = "q", desc = "Quit", action = ":qa" },
        },
        -- Used by the `header` section
        header = [[
`MM'                             `MM                                              
 MM                               MM                                              
 MM         ___   ___  __     ____MM   ____     ____      ___  __ ____     ____   
 MM       6MMMMb  `MM 6MMb   6MMMMMM  6MMMMb\  6MMMMb.  6MMMMb `M6MMMMb   6MMMMb  
 MM      8M'  `Mb  MMM9 `Mb 6M'  `MM MM'    ` 6M'   Mb 8M'  `Mb MM'  `Mb 6M'  `Mb 
 MM          ,oMM  MM'   MM MM    MM YM.      MM    `'     ,oMM MM    MM MM    MM 
 MM      ,6MM9'MM  MM    MM MM    MM  YMMMMb  MM       ,6MM9'MM MM    MM MMMMMMMM 
 MM      MM'   MM  MM    MM MM    MM      `Mb MM       MM'   MM MM    MM MM       
 MM    / MM.  ,MM  MM    MM YM.  ,MM L    ,MM YM.   d9 MM.  ,MM MM.  ,M9 YM    d9 
_MMMMMMM `YMMM9'Yb_MM_  _MM_ YMMMMMM_MYMMMM9   YMMMM9  `YMMM9'YbMMYMMM9   YMMMM9  
                                                                MM                
                                                                MM                
                                                               _MM_               
]],
      },
    },
    explorer = { enabled = true },
    indent = { enabled = true },
    input = { enabled = true },
    picker = { enabled = true },
    notifier = { enabled = true },
    quickfile = { enabled = true },
    scope = { enabled = true },
    scroll = { enabled = true },
    statuscolumn = { enabled = true },
    words = { enabled = true },
  },
}
