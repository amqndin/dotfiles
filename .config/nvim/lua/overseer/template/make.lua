-- Makefile projects.
--
-- Tags: 'build', 'build_all', 'run'

local shared = require 'overseer.shared'

---@type overseer.TemplateFileProvider
return {
  -- The generated tasks embed the current buffer's stem, so the buffer has to
  -- be part of the cache key. Keying on the Makefile alone would reuse the
  -- first file's tasks for every other file in the project.
  cache_key = function(opts)
    local makefile = shared.find('Makefile', opts.dir) or shared.find('makefile', opts.dir)
    if not makefile then
      return nil
    end
    return table.concat({ makefile, vim.fn.expand '%:p' }, ':')
  end,

  generator = function(opts)
    local makefile = shared.find('Makefile', opts.dir) or shared.find('makefile', opts.dir)
    if not makefile then
      return 'No Makefile found'
    end
    if vim.fn.executable 'make' == 0 then
      return 'Command "make" not found'
    end

    -- Absolute because the run step executes ./<stem>: jobstart() resolves a
    -- relative cmd[1] against nvim's cwd, not the task's cwd, and refuses to
    -- start when that is not the project root.
    local root = vim.fn.fnamemodify(vim.fs.dirname(makefile), ':p')
    local stem = shared.stem()

    local function task(name, tags, cmd, components)
      return {
        name = name,
        tags = tags,
        builder = function()
          return { cmd = cmd, cwd = root, components = components }
        end,
      }
    end

    return {
      task('Make: build current target', { 'build' }, { 'make', stem }, shared.build_components),
      task('Make: build all targets', { 'build_all' }, { 'make' }, shared.build_components),
      {
        name = 'Make: build and run current target',
        tags = { 'run' },
        builder = function()
          return {
            cmd = { 'make', stem },
            cwd = root,
            components = shared.chain_run(shared.build_components, {
              name = 'run ' .. stem,
              cmd = { vim.fs.joinpath(root, stem) },
              cwd = root,
              components = shared.run_components,
            }),
          }
        end,
      },
    }
  end,
}