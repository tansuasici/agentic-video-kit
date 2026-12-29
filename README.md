<p align="center">
  <img src="assets/logo.png" alt="Agentic Video Kit" width="160">
</p>

<h1 align="center">Agentic Video Kit</h1>

<p align="center">Drop-in templates that make Claude Code edit video like a careful editor: source footage stays untouched, every asset has a licence on record, every render is measured before it counts.</p>

<p align="center">
  <a href="https://github.com/tansuasici/agentic-video-kit/blob/main/CHANGELOG.md">Changelog</a>
</p>

<p align="center">
  <a href="https://www.npmjs.com/package/@tansuasici/agentic-video-kit"><img src="https://img.shields.io/npm/v/@tansuasici/agentic-video-kit?color=4d7c0f" alt="npm version"></a>
  <img src="https://img.shields.io/badge/license-MIT-4d7c0f" alt="MIT">
</p>

> **Status:** early 0.1 work. This is the skeleton: the ruleset, the edit map
> and the base hooks. Skills for the long-video-to-shorts and talk-to-reel
> flows land next.

## The Problem

Out of the box, Claude Code edits video like a script that has never been
burned. It will:
- Re-encode or overwrite the only copy of the source file
- Drop in a "royalty-free" track nobody checked
- Call a render done because ffmpeg exited 0
- Put an unchecked number in a subtitle
- Start a paid generation call without saying what it costs

## The Solution

A `CLAUDE.md` ruleset, an edit map and hooks that enforce one loop:

**Ingest → Select → Cut → Compose → Render → QC**, every time.

The cardinal rule: **source footage is read-only.** Every cut writes a new
file to `work/` or `renders/`. On top of that:
- An asset with no row in `EDIT_MAP.md → Assets` never enters a render.
- A render is done only after frame samples, ffprobe and a loudness measurement
  match its row in `EDIT_MAP.md → Delivery`.
- Paid generation shows the cost and waits for your yes.
- Numbers and claims on screen need a source.

The kit doesn't publish. It stops at `renders/`; you, or Agentic Marketing
Kit's approval gate, take it from there.

## Requirements

macOS first; no GPU needed.
- [ffmpeg](https://ffmpeg.org/) (with ffprobe) for cutting, encoding and measuring
- [Whisper](https://github.com/openai/whisper) for transcripts and subtitles
- [Remotion](https://www.remotion.dev/) for composed titles and overlays (optional)
- bash, git and python3 (Node 18+ for npx)

## Quick Start

From your project folder:

```bash
npx @tansuasici/agentic-video-kit init
```

Then start a Claude Code session and fill in `EDIT_MAP.md` (project, source
footage, style, delivery, assets) with Claude. The map is read first every
session.

### From a clone

```bash
git clone https://github.com/tansuasici/agentic-video-kit ~/agentic-video-kit
bash ~/agentic-video-kit/install.sh "$PWD"
```

### As a Claude Code plugin

Inside Claude Code:

```
/plugin marketplace add tansuasici/agentic-plugins
/plugin install video-kit@tansuasici
```

The plugin brings the hooks; skills land next. The kit's `CLAUDE.md` rules
don't load and nothing is added to your repo. The session-start and
prompt-router hooks stay silent in a project without an `EDIT_MAP.md`, so
sessions that aren't editing video get no reminders. To get the rules and the
map in your repo, use npx or the clone.

If you installed `claude-video-kit@claude-video-kit` from this repo's own
marketplace, Claude Code moves you to the new name, `agentic-video-kit`, when it
updates the marketplace. The first session after that can start without the
hooks: run `/reload-plugins` once, or start a new session.

### Installer options

| Flag | Description |
|------|-------------|
| `--upgrade` | Update kit-managed files; one that differs is backed up first |
| `--force` | Replace kit files that already exist; one that differs is backed up first |
| `--gitignore` | Keep the kit out of your repo (also ignores `work/` and `renders/`) |
| `--dry-run` | Print what would happen; change nothing |

These work with `npx @tansuasici/agentic-video-kit init` and with `install.sh`.

Your overlay (`EDIT_MAP.md`, `CLAUDE.project.md`, `linear.md`) is never
overwritten, and neither is a `CLAUDE.md` the kit didn't write. Before the
installer changes any other file that differs from the kit's copy, it saves
yours in `.kit-backup/<time>/` and lists it. `npx @tansuasici/agentic-video-kit uninstall` (or
`bash ~/agentic-video-kit/uninstall.sh "$PWD"` from a clone) asks first, then
deletes the kit's files. Your overlay stays; `--remove-project` deletes it too.
A kit file that no longer matches the kit's copy, such as your own `CLAUDE.md`,
stays and is listed.

### Next to another Agentic kit

The Code, Research, Design and Marketing kits use the same `CLAUDE.md` and the
same hook names, so two kits can't share a folder. `install.sh` and
`uninstall.sh` stop and change nothing when they find one of those kits in the
target folder.

Install this kit into a subfolder instead, and open Claude Code in that
subfolder:

```bash
bash ~/agentic-video-kit/install.sh "$PWD/video"
cd video && claude
```

Hooks only run from the folder the session opened in.

### With Agentic Marketing Kit

The two kits share one file, `video-brief.md`: Marketing Kit writes the script,
the channel and the evidence; this kit reads it before selecting and cutting.
Neither kit needs the other. Without a brief, you describe the cut in chat.

## Hooks

| Hook | Event | Does |
|---|---|---|
| `session-start.sh` | SessionStart | In a project with `EDIT_MAP.md`: reports whether `EDIT_MAP.md` is filled, shows Project and the first Delivery row, lists `linear.md → Now`. As a plugin, it also says that the project's own `AGENTS.md`/`CLAUDE.md` wins on conflict and that the project's own task tracker replaces `linear.md`. |
| `prompt-router.sh` | UserPromptSubmit | In a project with `EDIT_MAP.md`: adds reminders for the edit map, read-only source, licences, render checks, paid generation, subtitle claims and publishing. |
| `branch-protect.sh` | PreToolUse (Bash) | Blocks pushes to `main`/`master` and force-pushes. |
| `block-dangerous-commands.sh` | PreToolUse (Bash) | Blocks destructive shell commands that are hard to reverse. |

Gates for source footage, licences, render checks and paid calls are planned
for 0.1. Until they exist, those rules are `CLAUDE.md` instructions, not
enforced checks.

## What's Inside

```
CLAUDE.md                 ruleset (tiered boot, the loop, cardinal rule, approvals, verification)
EDIT_MAP.md               Project, Source footage, Style, Delivery, Assets,
                          Evidence, Learnings
CLAUDE.project.md         your project overlay (never touched by upgrades)
linear.md                 open work: Now / Next / Later (created on install)
.claude/hooks/            4 hooks + lib/
.claude/settings.json     hook wiring and permissions
```

## Contributing

PRs welcome. Open an issue first for a new skill or flow. Run `bash scripts/validate.sh` before you push; [RELEASING.md](https://github.com/tansuasici/agentic-video-kit/blob/main/RELEASING.md) has the checks and the release steps.

## License

MIT. See [LICENSE](https://github.com/tansuasici/agentic-video-kit/blob/main/LICENSE).
