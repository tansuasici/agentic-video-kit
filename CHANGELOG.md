# Changelog

## [0.2.0](https://github.com/tansuasici/agentic-video-kit/compare/v0.1.0...v0.2.0) (2026-12-29)


### ⚠ BREAKING CHANGES

* Claude Video Kit is now Agentic Video Kit. The npm package is `@tansuasici/agentic-video-kit` and the command is `agentic-video-kit`. The short command `cvk` and the plugin `video-kit@tansuasici` stay the same. ([#8](https://github.com/tansuasici/agentic-video-kit/issues/8)) ([df45de7](https://github.com/tansuasici/agentic-video-kit/commit/df45de7706d32c6bc90ff36ba100972104606ce0))

### Features

* rename the kit to Agentic Video Kit, with a new logo and site; projects installed from 0.1.0 upgrade and uninstall as before ([#8](https://github.com/tansuasici/agentic-video-kit/issues/8)) ([df45de7](https://github.com/tansuasici/agentic-video-kit/commit/df45de7706d32c6bc90ff36ba100972104606ce0))

### Bug Fixes

* **install:** `--upgrade` and `--force` never touch your own CLAUDE.md, and back up any other file that differs to `.kit-backup/` ([#6](https://github.com/tansuasici/agentic-video-kit/issues/6)) ([72d1652](https://github.com/tansuasici/agentic-video-kit/commit/72d1652644a431c0ae89d0237073111984011544))
* **uninstall:** remove only files that still match the kit's copy, and keep CLAUDE.project.md, EDIT_MAP.md and linear.md unless you pass `--remove-project` ([#6](https://github.com/tansuasici/agentic-video-kit/issues/6)) ([72d1652](https://github.com/tansuasici/agentic-video-kit/commit/72d1652644a431c0ae89d0237073111984011544))
* **plugin:** fix the load error caused by a skills path that doesn't exist ([#6](https://github.com/tansuasici/agentic-video-kit/issues/6)) ([72d1652](https://github.com/tansuasici/agentic-video-kit/commit/72d1652644a431c0ae89d0237073111984011544))
* **hooks:** the project's own rules and task tracker win over the kit's when it runs as a plugin ([#6](https://github.com/tansuasici/agentic-video-kit/issues/6)) ([72d1652](https://github.com/tansuasici/agentic-video-kit/commit/72d1652644a431c0ae89d0237073111984011544))
* **hooks:** block dangerous commands however long the command is, and when no temp file can be written ([#7](https://github.com/tansuasici/agentic-video-kit/issues/7)) ([51819ed](https://github.com/tansuasici/agentic-video-kit/commit/51819ed61f40b9312a02b00e47d2e7bd934ff92d))
* **hooks:** catch a recursive delete of the root, home or current directory with quotes, a redirect or another path next to it ([#7](https://github.com/tansuasici/agentic-video-kit/issues/7)) ([51819ed](https://github.com/tansuasici/agentic-video-kit/commit/51819ed61f40b9312a02b00e47d2e7bd934ff92d))
* **hooks:** keep branch-protect fast on commands with thousands of lines ([#7](https://github.com/tansuasici/agentic-video-kit/issues/7)) ([51819ed](https://github.com/tansuasici/agentic-video-kit/commit/51819ed61f40b9312a02b00e47d2e7bd934ff92d))

## 0.1.0 (2026-11-11)


### Bug Fixes

* **hooks:** judge only the git push segment in branch-protect ([#1](https://github.com/tansuasici/claude-video-kit/issues/1)) ([5a8d203](https://github.com/tansuasici/claude-video-kit/commit/5a8d203a8bc47ec17d4c8dbc241b97714cbd91e5))
* **hooks:** stay silent in projects without EDIT_MAP.md ([#2](https://github.com/tansuasici/claude-video-kit/issues/2)) ([f7dce4c](https://github.com/tansuasici/claude-video-kit/commit/f7dce4c213561e387e219af16ffd36a87eb71496))
