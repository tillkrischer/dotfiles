-- oil.nvim owns directory buffers; disable the built-in dir.lua browser (0.13+)
vim.g.loaded_nvim_dir_plugin = 1

require('config.options')
require('config.statusline')
require('config.keymaps')
require('config.autocmds')
require('config.plugins')
require('config.lsp')
