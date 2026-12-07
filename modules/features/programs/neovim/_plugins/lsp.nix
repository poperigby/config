{ pkgs, ... }:

{
    programs.neovim.plugins = with pkgs.vimPlugins; [
        {
            plugin = nvim-lspconfig;
            type = "lua";
            config = # lua
                ''
                    vim.lsp.set_log_level("off")

                    vim.diagnostic.config({
                        -- Change diagnostic symbols in the sign column (gutter)
                        signs = {
                            text = {
                                [vim.diagnostic.severity.ERROR] = " ",
                                [vim.diagnostic.severity.WARN] = " ",
                                [vim.diagnostic.severity.INFO] = "󰋼 ",
                                [vim.diagnostic.severity.HINT] = "󰌵 ",
                            },
                        },
                        jump = { float = true }
                    })

                    -- Format on save function
                    local augroup = vim.api.nvim_create_augroup("LspFormatting", {})
                    local format = function(client, bufnr)
                        if client:supports_method("textDocument/formatting") then
                            vim.api.nvim_clear_autocmds({ group = augroup, buffer = bufnr })
                            vim.api.nvim_create_autocmd("BufWritePre", {
                                group = augroup,
                                buffer = bufnr,
                                callback = function()
                                    vim.lsp.buf.format({ bufnr = bufnr })
                                end,
                            })
                        end
                    end

                    local language_servers = {
                        csharp_ls = {},
                        bashls = {},
                        clangd = {
                            cmd = {
                                "clangd",
                                "--background-index",
                                "-j=12",
                                "--clang-tidy",
                                "--clang-tidy-checks=*",
                                "--all-scopes-completion",
                                "--cross-file-rename",
                                "--completion-style=detailed",
                                "--header-insertion-decorators",
                                "--header-insertion=iwyu",
                                "--pch-storage=memory",
                            },
                        },
                        gopls = {},
                        harper_ls = {
                            -- Prose only; in code it mostly produces false positives
                            filetypes = {
                                "asciidoc",
                                "gitcommit",
                                "markdown",
                                "text",
                                "typst",
                            },
                            settings = {
                                ["harper-ls"] = {
                                    linters = {
                                        -- Misjudges pronunciation (acronyms, uncommon words)
                                        AnA = false,
                                        -- Fuck you
                                        AvoidCurses = false,
                                        -- People know what these mean
                                        ExpandMemoryShorthands = false,
                                        -- https://www.etymonline.com/word/OK
                                        OkToOkay = false,
                                    }
                                },
                            },
                        },
                        jsonls = {},
                        lua_ls = {
                            settings = {
                                Lua = {
                                    diagnostics = {
                                        globals = {
                                            "vim",
                                            "minetest",
                                        },
                                    },
                                },
                            },
                        },
                        nixd = {
                            -- WTF why is this nested like this?
                            settings = {
                                nixd = {
                                    formatting = {
                                        command = { "nixfmt", "--indent=4" }
                                    },
                                    home_manager = {
                                         expr = '(builtins.getFlake ("git+file://" + toString ./.)).nixosConfigurations.snowy.options.home-manager.users.type.getSubOptions []',
                                    },
                                }
                            }
                        },
                        rust_analyzer = {
                            settings = {
                                ["rust-analyzer"] = {
                                    check = {
                                        command = "clippy",
                                    },
                                    cargo = {
                                        -- Make rust-analyzer use the system target directory
                                        targetDir = true,
                                    },
                                    semanticHighlighting = {
                                        strings = {
                                            -- Make our SQL highlighting work
                                            enable = false,
                                        },
                                    },
                                },
                            },
                        },
                        slint_lsp = {},
                        teal_ls = {},
                        tinymist = {},
                        ty = {},
                        yamlls = {
                            settings = {
                                yaml = {
                                    format = {
                                        enable = false,
                                    },
                                    schemaStore = {
                                        -- Must disable built-in schemaStore support to use SchemaStore.nvim
                                        -- and its advanced options like `ignore`.
                                        enable = false,
                                        -- Avoid TypeError: Cannot read properties of undefined (reading 'length')
                                        url = "",
                                    },
                                    schemas = require('schemastore').yaml.schemas(),
                                },
                            },
                        },
                    }

                    for server, config in pairs(language_servers) do
                        -- Setup format function
                        config.on_attach = format
                        -- Setup LSP servers
                        vim.lsp.enable(server)
                        vim.lsp.config(server, config)
                    end
                '';
        }
        SchemaStore-nvim
    ];
}
