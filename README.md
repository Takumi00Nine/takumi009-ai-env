[English](#english) | [日本語](#日本語)

# takumi009-ai-env

![License](https://img.shields.io/badge/license-MIT-green)
![macOS](https://img.shields.io/badge/macOS-Apple%20Silicon-black)

## English

This repository is the "base package" that makes an AI working environment centered on Claude Code / Codex **reproducible on any Mac**. The overall architecture is as follows:

```
Sub environment  = Base package (this repo, public)
Main environment = Base package (this repo, public) + Private patch (separate repo, private)
```

- **Base package (this repository)**: All of the AI's own code and rules (Claude/Codex configuration, hooks, agents, the export/backup mechanisms). Self-contained and works standalone as the sub environment.
- **Private patch (separate repository, private)**: The diff layered on top of the base package — the actual Vault data (personal notes) and settings that cannot be made public. Exists only on the personal Mac (main).

### Permission Model: Main / Sub

| Role | Machine | Permissions |
|---|---|---|
| **Main** | Personal Mac (always 1) | Has edit permission. Rule/config changes and additions happen only here. The only place that can push to either the public or the private repository |
| **Sub** | 2nd Mac and beyond | No edit permission (reference only). Just clone and pull this repository |

If a case arises on a sub machine where a rule needs fixing, don't fix it there — bring it back to the main machine, apply it, and distribute it on the next pull.

### Structure

v1.1 component split:

The repository is split into 6 **functions** (what a human would choose to take or leave), each with up to 5 **layers** inside it (`data` / `rules` / `executor` / `connect` / `assembly`; `connect` has one subfolder per external provider — Claude Code, Codex, macOS, cmux, CODE27). The **ledger** (`core/data/ledger.tsv`) is the single place that can look up every component's function/layer/provider, every suite's function, and every "calling the human" site; the **move map** (`core/data/moves.tsv`) is the single old-path → new-path record. Both are checked against the real tree on every test run by `core/assembly/ledger-tool.sh check` (see "Component ledger" below).

```
takumi009-ai-env/
├── ai-brain/                   # Vault bootstrap, recall, backup, weekly maintenance, public export
│   ├── connect/                # Installed leader-hook configuration and trust observation
│   │   └── leader-hooks/
│   ├── executor/               # vault-recall.sh, bootstrap-vault.sh (SessionStart contribution), backup-vault.sh,
│   │                           # must_read.py (hands over the full must-read notes in parts),
│   │                           # maintenance.sh / maintenance-kick.sh, export-public-vault.sh, health_judge.py,
│   │                           # the Vault detectors (maintenance_run_step.py, vault_inventory.py, vault_lib.py)
│   ├── assembly/                # install-backup.sh, install-maintenance.sh, the 2 LaunchAgent plists (backup-vault / maintenance)
│   └── data/
│       ├── templates/           # README templates for the private skeleton folders
│       └── vault-public/        # Snapshot of the Vault's public folders (see below)
├── team/                        # Worker launch, role definitions, cast/model resolution, delegation gates, the Codex connection
│   ├── rules/
│   │   ├── agents/               # Claude worker role references (one .md per role)
│   │   └── codex-agents/         # Codex worker role references (one .toml per role)
│   ├── data/                     # profile.md.sample, models.conf.sample
│   ├── executor/                 # profile_resolve.py (cast/model resolver)
│   └── connect/
│       ├── claude-code/          # claude-exec.sh, delegation-gate-v2.sh, inprocess-gate.sh,
│       │                         # role_candidates.py, guard_common.sh
│       └── codex/                # codex-exec.sh, project-leader.py, AGENTS.md, hooks.json, config.toml template (generated)
├── usage/                        # Usage fetch, cache, injection into prompts
│   ├── executor/                 # usage-fetch.sh, usage-source.sh, usage-inject.sh, usage-block.sh, usage_snapshot.py,
│   │                             # usage-notify.sh (threshold judgement and notification state; sending goes through the mouth)
│   ├── connect/
│   │   ├── claude-code/          # fetch.sh + usage.env (provider declaration)
│   │   └── codex/                # fetch.sh + usage.env (provider declaration)
│   └── assembly/                  # install-usage-fetch.sh, the usage-fetch LaunchAgent plist
├── notify/                        # Calling the human (display is out of scope — see Dock below)
│   ├── executor/                  # notify.sh (the mouth: takes every call/answer and hands it to the senders the ledger routes it to)
│   └── connect/                   # one sender (deliver.sh) per destination; which notices it takes = the ledger's "notices" column
│       ├── macos/                 # deliver.sh (macOS notification)
│       └── code27/                # deliver.sh (clears the CODE27 call — answers only)
├── dock/                          # Supply side for the cmux Dock (drawing lives in the separate dotfiles repo)
│   └── executor/                   # cmux-next-model.sh, cmux-task-model.sh, cmux-task-declare.sh, dock-pane-resolve.sh, shared libs
├── core/                           # Full install, ledger, drift check, sub-machine update, and provider-independent generic parts
│   ├── executor/                   # pid-lock.sh, status-file.sh, vault-paths.sh, audit.sh, notice.sh (shared lib every notice goes through),
│   │                                # ngwords-path.sh (resolves the NG-word file default for audit.sh / export-public-vault.sh)
│   ├── connect/
│   │   └── claude-code/            # session-start-compose.sh (the SessionStart composer; this is the hook registered as `bootstrap-vault.sh`),
│   │                                # bash-danger-gate.sh, bash-policy-gate.sh, context-size-warn.sh,
│   │                                # prompt-answer.sh (detects the human's input and sends the answer; registered as `code27-call-clear.sh`)
│   ├── assembly/                    # install-main.sh, install-sub.sh, update-sub.sh, check-drift.sh, check-sub-update.sh,
│   │                                # managed-symlink.sh, settings.json template (generated), ledger-tool.sh
│   └── data/
│       ├── ledger.tsv                # Component ledger (function/layer/provider/key for every part and suite — see below)
│       ├── moves.tsv                 # Old path → new path map (v1.1 component split)
│       └── ngwords.txt               # NG-word list (private, git-ignored; linked in by the private patch)
├── Brewfile                          # `brew bundle` dependencies
└── tests/                            # Unit tests
```

Note: the pre-v1.1 folders `claude/`, `codex/`, `scripts/`, `cmux/`, `config/`, `launchagents/` are gone. The compatibility forwarding symlinks v1.1 kept at some old paths were removed in v1.2; `core/data/moves.tsv` still lists each removed old path with the mark `撤去` (retired), and `core/assembly/check-drift.sh --forward-refs` confirms nothing still names one (see "Drift Detection").

### Roles: Orchestrator / Worker / Codex

`team/rules/agents/` and this environment's workflow are built around three role words:

- **Orchestrator (leader)**: The main session, using either Claude or Codex. It makes decisions, talks with the user, and directs the overall workflow — it delegates implementation/investigation/testing to workers rather than doing them itself.
- **Worker**: A subagent launched from one of the role definitions under `team/rules/agents/` (one `.md` per role; the set is whatever the directory holds — currently requirements-analyst, system-designer, test-writer, implementer, verifier, test-runner, researcher, operator, adoption-critic). For native project workers, keep a reference-only TOML with the same role name under `team/rules/codex-agents/`. Adding or removing a role = editing the role references and the local profile (contract and steps: see 日本語 §「職種定義の契約と設定変更の手順」).
- **Codex**: Can serve as the leader or a worker. When cast as the verifier, it is invoked via `team/connect/codex/codex-exec.sh` (a Bash wrapper around `codex exec`; continuation of a review thread uses the wrapper's `--resume` flag). Workers don't invoke it themselves — the orchestrator starts verification once a stage's deliverable is complete, and workers only apply the resulting findings.

How a worker is launched (`resolve-candidate`, in-process `Agent` rejection, `claude-exec.sh`) — details = the comment at the top of `team/connect/claude-code/claude-exec.sh`.

### About the public Vault snapshot (`ai-brain/data/vault-public/`)

This repository's `ai-brain/data/vault-public/` is a full-copy snapshot of only the folders in the external brain (Obsidian Vault) that have been designated as "containing no personal information" (currently `Preferences/`). The remaining folders that may contain personal information (`Personal/` `Knowledge/` `Decisions/` `Projects/` `Fragments/` `Explorations/` `Blogs/`) are reproduced as **empty folders with just a README.md, no content** (so that a sub machine trying to write to them doesn't fail with "folder not found"). The export is triggered from two places: the weekly `maintenance.sh` Phase 0 and the close of each task on the main machine (`check-drift.sh` only reports a stale snapshot as informational).

Generation/updating is done by `ai-brain/executor/export-public-vault.sh` (details = the comment at the top of the script).

### Component ledger (`core/data/ledger.tsv`)

Every tracked component (file or folder), every test suite, and every "calling the human" site is looked up through this one TSV file (columns: kind, path, function, layer, provider, key, note, notices, placement). `core/assembly/ledger-tool.sh check` re-derives the real tree (via `git ls-files`), the old→new move map (`core/data/moves.tsv`), and this README's own Structure section, and reports any mismatch as a single line each. The move map records the v1.1 split: parts and suites that existed at v1.1 have a row there, while parts and suites added after v1.1 (e.g. `tests/test-notify.sh`) need only their ledger row and are not added to the move map. The same tool's `lookup <key>` is how one component calls into another function without naming it directly (e.g. "the AI Brain health judge", "the Dock declaration CLI") — a missing key is a planned no-op, a broken ledger or a missing/non-executable target is reported with a fixed `LEDGER: …` line. The 8th column, **notices**, is filled only on Notify's senders (`call.alert`, `call.usage`, `call.ask`, `answer`, comma-separated; a bare `call` takes every call), and `route <notice>` returns the senders for one notice (`<destination><TAB><path>`, in ledger order) — that is how the mouth finds where to deliver without naming any destination. Adding a part or a suite always means adding one row here (FR-14).

The 9th column, **placement**, says where the installer puts the part: `-` (not placed) or `<how>:<where>` (multiple entries may be separated by whitespace) — how = `link` (a symlink to the part; a folder row links each file under it), `gen` (a generated file with `$HOME` filled in), `run` (run the part, a setup script, which places its own files); where = a live location starting with `$HOME/`. `ledger-tool.sh placement [--all]` lists the placement of the selected functions (`<how><TAB><where><TAB><part><TAB><function>`, in ledger order; `--all` = every function). Machine-role exclusions also apply with `--all`: Codex worker definitions appear only when the existing resolver confirms `main`. The installer, hook registration, the cleanup of unselected functions, and `check-drift.sh` use this same filtered list.

**Selecting functions**: `core/assembly/install-main.sh --select ai-brain,core` places only the named functions (comma-separated, from `ai-brain`, `team`, `usage`, `notify`, `dock`, `core`; Core is always included) and saves the choice to `~/.config/takumi009-ai-env/components.env` as `AIENV_COMPONENTS=ai-brain,core` (path overridable with `AIENV_COMPONENTS_FILE`). No file = everything; `--select all` goes back to everything by deleting the file. Without `--select` the installer keeps the saved selection; `install-sub.sh --select …` passes it on, and `update-sub.sh` (no arguments) always uses the saved one. Lookups (`lookup`, `route`, `placement`) treat unselected functions' rows as absent. To undo, run the installer again with the previous selection spelled out. The installer never runs `launchctl`: the end of its output lists the LaunchAgent install commands for the selected functions and the unload commands for the unselected ones (each marked if already done).

### Setup

#### 0. Install dependencies (common)

```sh
brew bundle          # Reads the Brewfile and installs ripgrep, gitleaks, jq, gh, macmon
```

Claude Code / Codex themselves are outside brew's management, so install them separately from their official sites. `install-main.sh` requires Python 3.11+ (`python3` with `tomllib`); normal and dry-run execution check this before changing any settings.

`core/data/ngwords.txt` (NG-word definitions used by `export-public-vault.sh` and `audit.sh`) is **not included in this repository** because it's private data. If the file is still only at the old default `scripts/ngwords.txt`, both tools stop and print the one command that moves it. To run `export-public-vault.sh`/`audit.sh` as-is, either set `NGWORDS_FILE=/path/to/your/ngwords.txt` to point at your own file, or write your own NG-word list.

#### Main environment

```sh
git clone <URL of this repository> ~/Workspace/Tools/takumi009-ai-env
cd ~/Workspace/Tools/takumi009-ai-env
mkdir -p ~/.config/takumi009-ai-env
cp team/data/profile.md.sample ~/.config/takumi009-ai-env/profile.md    # Local role-cast profile (real main-machine values)
cp team/data/models.conf.sample ~/.config/takumi009-ai-env/models.conf  # Model definitions (real main-machine values)
core/assembly/install-main.sh          # Symlinks the Claude Code / Codex connect parts into ~/.claude and ~/.codex
ai-brain/assembly/install-backup.sh    # Installs the Vault-backup LaunchAgent
ai-brain/assembly/install-maintenance.sh   # Installs the weekly maintenance-runner LaunchAgent (main only)
usage/assembly/install-usage-fetch.sh --dry-run  # Preview the usage-fetch install (prints the current state only)
usage/assembly/install-usage-fetch.sh            # Installs the usage-fetch LaunchAgent
```

Details = the comments at the top of `core/assembly/install-main.sh` (`*.sample`, generated files), `core/assembly/managed-symlink.sh` (backups), `team/connect/claude-code/role_candidates.py`, `ai-brain/assembly/install-backup.sh`/`install-maintenance.sh` (no kickstart), `team/connect/codex/codex-exec.sh --help`, and `team/connect/claude-code/claude-exec.sh`.

On the main environment, a **private patch (a separate private repository)** is layered on top of this base package. The private patch contains the Vault's substance (`~/Data/obsidian`) and settings that cannot be made public. See that repository's own documentation for its setup steps.

##### Taking in v1.1 on an existing main machine

If this machine already has a pre-v1.1 checkout, bring it up to date in **one place**:

```sh
cd ~/Workspace/Tools/takumi009-ai-env
git pull --ff-only
core/assembly/install-main.sh --with-dotfiles   # re-run the full installer (re-links every hook, regenerates settings.json)
ai-brain/assembly/install-backup.sh             # re-register the Vault-backup LaunchAgent at its new target path
ai-brain/assembly/install-maintenance.sh        # re-register the weekly maintenance LaunchAgent at its new target path
usage/assembly/install-usage-fetch.sh           # re-register the usage-fetch LaunchAgent at its new target path
core/assembly/check-drift.sh                    # confirm 0 drift: every registered hook command and every LaunchAgent target must exist
```

##### Taking in v1.2 (bundle B: the notification mouth) on an existing main machine

```sh
cd ~/Workspace/Tools/takumi009-ai-env
git pull --ff-only
core/assembly/install-main.sh --with-dotfiles   # re-run the full installer (the `code27-call-clear.sh` hook now points at core/connect/claude-code/prompt-answer.sh)
core/executor/audit.sh --quick                  # if the NG-word file is still at the old scripts/ngwords.txt, this fails and prints one command — run it, then re-run this line
core/assembly/check-drift.sh                    # confirm 0 drift
```

##### Taking in v1.2 (bundle C: ledger-driven install, forwarding symlinks removed) on an existing main machine

Bundle C removes the old-path forwarding symlinks. First update dotfiles and restart the Dock's Project and Task panes — they read the supply path only once, when they start — then take in this repository:

```sh
git -C ~/Workspace/Tools/dotfiles pull --ff-only          # dotfiles first (its v1.2 commit points the Dock supply at the new paths)
# restart the Dock's Project and Task panes now (quit cmux with Cmd+Q and open it again)
cd ~/Workspace/Tools/takumi009-ai-env
git pull --ff-only
core/assembly/install-main.sh --with-dotfiles   # keeps the saved selection (none saved = everything)
# read the end of the output: run the LaunchAgent install/unload commands it lists as needed
core/assembly/check-drift.sh --managed-symlinks-only   # placement health: exit 0 = every placed item and registered hook exists
core/assembly/check-drift.sh --forward-refs            # retirement precheck: no output and exit 0 = nothing names a removed old path
```

##### Taking in S4 on an existing main machine

After running `core/assembly/install-main.sh`, restart any running leader sessions.

#### Sub environment

```sh
git clone <URL of this repository> ~/Workspace/Tools/takumi009-ai-env
cd ~/Workspace/Tools/takumi009-ai-env
mkdir -p ~/.config/takumi009-ai-env
cp team/data/profile.md.sample ~/.config/takumi009-ai-env/profile.md    # then edit machine_role (and role.leader if needed)
cp team/data/models.conf.sample ~/.config/takumi009-ai-env/models.conf  # then trim/enable the model defs this machine actually uses
core/assembly/install-sub.sh
```

Details = the comments at the top of `core/assembly/install-sub.sh`, `core/assembly/check-sub-update.sh`, and `core/assembly/update-sub.sh`.

##### Updating an existing sub machine (when a new schema/config lands)

1. `git pull --ff-only` (a plain pull, not `update-sub.sh` — with the old profile still in place, `update-sub.sh` itself would refuse to run).
2. Only if the schema changed: copy the samples over the real files (`cp team/data/profile.md.sample ~/.config/takumi009-ai-env/profile.md`, `cp team/data/models.conf.sample ~/.config/takumi009-ai-env/models.conf`; back up the existing real file first, permission `0600`) and edit the profile for this sub machine — at least `machine_role: configured value=sub` (the samples carry the main machine's values), plus `role.leader`, `no_read_paths`, `team_mode` as needed. `core/assembly/install-sub.sh --check-profile` prints the resolve result as one line with no side effects.
3. `core/assembly/update-sub.sh` — pull → `install-sub.sh` → `ai-brain/data/vault-public/Preferences/` re-sync, every run (no flags; the old re-sync flag is gone). Confirm it ends with `done.`; a new session's mode line should then show the current version. If it prints `AGENTS: dangling`, delete the file(s) it names.

Taking in v1.2 bundle C on a sub machine: (only if this machine uses dotfiles) `git -C ~/Workspace/Tools/dotfiles pull --ff-only` and restart the Dock's Project and Task panes → `core/assembly/update-sub.sh` once → `core/assembly/check-drift.sh --forward-refs` (add `--dotfiles none` on a machine without dotfiles) exits 0 with no hit lines — with `--dotfiles none` its only output is one "対象なし" (not applicable) line on stderr.

⚠️ `update-sub.sh`'s failure message attributes the cause to "the role-cast profile's `machine_role` isn't `sub`", but the exact same message also appears when the real cause is an old-schema profile whose fixed keys read as `unknown` (the resolver's own `stderr` is discarded). Run `profile_resolve.py resolve` directly first to see what it's actually reading before assuming which cause applies.

#### Also install dotfiles (a separate component)

```sh
core/assembly/install-main.sh --with-dotfiles   # or install-sub.sh --with-dotfiles
cd ~/Workspace/Tools/dotfiles && git pull --ff-only && ./install.sh   # refresh an existing dotfiles checkout
```

cmux Dock's "Project"/"Task" panes — details = `Decisions/2026-09-15-cmux-dock-two-repo-split` in the Vault.

#### Declaring the project for a cmux workspace (`dock/executor/cmux-task-declare.sh`)

The "Task" pane shows the Tasks section of the project declared for the **focused cmux workspace**. Declare once per workspace with `~/Workspace/Tools/takumi009-ai-env/dock/executor/cmux-task-declare.sh set <slug>` (you run it when you want it; AI work does not use it). The declaration is keyed by the workspace UUID, which cmux keeps across restarts: after a cmux restart the declaration is still alive in the same (restored) workspace, so nothing needs to be re-declared there. A new workspace (freshly opened, or not restored) starts undeclared; declare once when you want its tasks shown. `list` / `unset` / `prune` are the other subcommands (the weekly maintenance runs `prune`).

### Must-read notes and modes

At the start of a conversation and after compaction, the leader receives the full text of the five common must-read notes plus the note of the current mode (`Preferences/mode-solo.md`, `mode-lean.md` or `mode-team.md`). One hook output is cut at 10,000 characters, so `settings.json` registers `bootstrap-vault.sh --part K 8` eight times and each call returns one part. Unused slots print nothing; a missing note or a shortage of slots is reported in the text. Resuming a conversation hands over nothing, because the text is still there.

Project leaders and workers get the full text for their own role in the same way: the project leader its ten notes, a worker `absolute-rules`, `core-worker` and its own `worker-role-<role>`. The lists live only in `ai-brain/executor/must_read.py`. Claude workers get the hook through the per-run settings built by `claude-exec.sh`; Codex uses `session-start-read.sh` (`SessionStart`, and `SubagentStart` for workers created inside a conversation). Launch prompts and role definitions keep one line telling the AI to check that the text is complete and to read whatever is missing. New or changed Codex hook entries do not run until you approve them in Codex. Each entry in `hooks.json` has a distinct `statusMessage`, which is the name shown in the `/hooks` list. According to the Codex documentation, only root sessions run the hook again after compaction, so workers created inside a conversation re-read the notes themselves.

To change the mode of the current conversation, run `python3 team/executor/session_mode.py switch <solo|lean|team>`. It records the mode for that conversation only (`~/.claude/logs/session-mode/`) and prints the rules of the new mode. A new conversation starts with `team_mode` from the local profile.

On every message in Claude Code, `team/connect/claude-code/worklist-remind.sh` also hands the AI what is left on the conversation's work list (`~/.claude/logs/worklist/<session>.md`), so it does not mistake one finished task for the end of the work. Items under `## 全部終わってから` (such as a push) are raised only after everything above them is done. Once everything is done, the next message moves the list to `done/`, so the next task starts a fresh list; lists older than `AIENV_WORKLIST_KEEP_DAYS` (30 days by default) are deleted.

Because this repository and `dotfiles` are linked straight into the live setup, `install-main.sh` also installs a `pre-commit` hook (`core/connect/git/live-commit-guard.sh`) in both: an AI cannot commit in the original checkout and has to work in a separate `git worktree`, then merge. Your own commits are not affected.

### Detached project leaders (stage 1, main machine)

`team/connect/codex/project-leader.py` manages one project and one saved parent conversation through the existing `codex-exec.sh --project-leader`. The SessionStart hook hands over the full text of the ten parent must-read notes, and every start/resume lists them so that missing ones are read; role bodies stay in Preferences. Worker calls retain `--role`, their three notes and `AIENV_CODEX_WORKER=1`. Parent SessionStart does not run the Mac leader's bootstrap.

First agree on the goal, prepare the project's `docs/work/output` and initial Projects note (Tasks heading only). No cmux screen or declaration is needed. Register the parent only after that preparation. All paths below come from the caller. `$STATE` must be a **private directory in project output, outside every git repository**, including the program's repository. Do not put real project names, conversations or reports in this repository.

```bash
LEADER="$PWD/team/connect/codex/project-leader.py"
# Optional, in any terminal:
python3 "$LEADER" view --state-dir "$STATE" --watch
```

The viewer shows “preparing” before registration. The standard parent policy requires explicitly passing `--sandbox danger-full-access`, so the parent can write private state and the Projects note outside its cwd. Keep its assigned scope in the request and its cwd limited to the target worktree. From the Mac leader's terminal:

```bash
python3 "$LEADER" init --state-dir "$STATE" --project "$SLUG" \
  --project-dir "$PROJECT" --cwd "$WORKTREE" --note "$NOTE" \
  --goal "Approved goal" --source "$GOAL_REFERENCE" \
  --candidate "$CANDIDATE" --model "$MODEL" --effort "$EFFORT" \
  --selection-ref "$SELECTION_REFERENCE" --sandbox danger-full-access
python3 "$LEADER" start --state-dir "$STATE" --prompt-file "$REQUEST" --usage-ref "$USAGE_CHECK"
python3 "$LEADER" status --state-dir "$STATE"
python3 "$LEADER" collect --state-dir "$STATE"
# Relay the user's approval, or an already-approved next stage, to the same parent:
python3 "$LEADER" resume --state-dir "$STATE" --prompt-file "$REPLY" --usage-ref "$NEW_USAGE_CHECK"
```

`start` launches through `nohup` in a separate session and returns immediately. Its first request stops at the work-list proposal. `resume` keeps the saved conversation, cwd, model, effort and sandbox, and refuses a running parent. Save additional requests in project work and relay them at the next report boundary. Before **every** launch/resume/recovery, the Mac leader checks the existing usage source against the applicable stop point. `--usage-ref` requires a nonempty local record of that check; it does not interpret quota numbers or reselect a model. Human approval, child stop confirmation and read receipts remain the leaders' responsibilities.

At the start of each turn, use `overview` to find pending decisions, finished parents and unconfirmed states, then inspect the necessary project's `status` or `collect`. `collect` requires no live parent process, `EXIT:0`, a nonempty final response and a saved report checkpoint. Nonzero exit, or missing exit with no live runner/wrapper/Codex, means `unconfirmed`; old child records stay last records, never inferred from the parent's log. Before ending its report, the parent executes `report`, which saves the summary and calls the existing `notify.send` with a 📣 title regardless of presence. This command is the parent's notification action: do not call the mouth separately for the same report. Repeated saves in the same run retain the first notification attempt; the exit handler only records the outcome. Delivery failure remains `unknown`; the saved report can still be collected next turn. Notification does not start a Mac-leader turn or prove a human saw the report.

`recover --state-dir "$STATE" --prompt-file "$RECOVERY_REQUEST" --usage-ref "$NEW_USAGE_CHECK"` permits **one** recovery attempt, in the saved conversation, after the old processes end. It asks only to inspect every assignee's execution, stopping point, differences and unfinished work, and restore records without new production. Normal resume stays blocked until the parent records `recovery-complete` and exits successfully with a report. A failed attempt stays unconfirmed and returns to the Mac leader; there is no restart daemon.

The parent has no screen and never calls cmux; closing a viewer does not affect it. `view` only reads the records and never starts/resumes Codex. It shows recent execution events, wrapper results and the latest report; `--lines` and `--interval` control the display (interval defaults to `AIENV_LEADER_VIEW_INTERVAL`, otherwise 5 seconds).

#### All-project overview (stage 4)

```bash
python3 "$LEADER" overview
python3 "$LEADER" overview --watch --interval 1
python3 "$LEADER" overview --all --details
python3 "$LEADER" overview --projects-dir "$PROJECTS_DIR" --declarations "$DECLARATIONS" --format json
```

`overview` takes no `--state-dir`. It reads the union of direct `Projects/*.md` project notes and version-1 workspace declarations, including paused/completed/closed projects and notes without a screen declaration. Notes need a nonempty existing frontmatter `project`; `README.md` (case insensitive) and notes without `project` are excluded. A declaration still retains an unconnected project when its note is absent or excluded. A note that cannot be read or parsed remains unconfirmed rather than being treated as a memo. Defaults are `$CMUX_NEXT_VAULT/Projects` (otherwise `$HOME/Data/obsidian/Projects`) and `$CMUX_TASK_STATE` (otherwise `$HOME/.config/cmux-task-watch/workspaces.json`), matching the existing Dock sources. Duplicate workspace declarations produce one project row. Under the existing `## 正本の所在` heading, put **exactly one** of these reference lines, alongside the other canonical links:

```markdown
- 状態記録: 準備中 [state](<../../output/example-state/>)
- 状態記録: 三段 [state](<../../output/example-state/>)
- 状態記録: 従来経路
```

Choose one line; the relative path is illustrative. Local absolute paths, paths relative to the note's directory and `~/` are accepted without command or variable expansion. The Mac leader writes the planned location with `準備中` when creating the project. After registration, the parent verifies the actual location and changes the line to `三段`; it also verifies references after moves and at closing, reporting changes to the Mac leader. Only explicit preparing references to absent/empty directories mean not-started and zero workers. Valid registered records override a stale preparing label. Missing, malformed or ambiguous references are unconnected; damaged/mismatched/shared state is unconfirmed; an explicit legacy route has unknown native-worker counts. The reader never repairs notes or records.

Text is the default. Its table has one row per connected, preparing or unconfirmed project, with parent observation time, current/running/cumulative counts, current worker states, active consultation pairs and child record times. Unconnected and legacy projects each occupy one grouped line with counts and slugs. Notes whose frontmatter project differs from the note name, leaving `state_dir:null` and a note-backed `reference-mismatch`, share another line labelled `未確認（参照の不一致など）`; they do not also appear as individual rows or diagnostics. Failures after connecting to a state directory remain individual. Truncation shows the omitted count and directs the reader to `--all`. `--all` shows every project individually; `--details` adds readable worker, consultation, stop, permission, review, saved report and evidence details after the table. `--details` alone also expands the note-mismatch group; use `--all --details` for unconnected and legacy details. Normal output adds only one short diagnostic/check-location line per project needing attention. Totals separate confirmed native-worker counts from the number of projects with uncertain counts; legacy workers are not counted and uncertain totals are not presented as exact. Rows fit the terminal width, counting Japanese wide characters as two columns. Long values use an explicit `…`; counts and uncertainty remain visible. Same-day times use the date and UTC zone in the header, while other dates remain explicit. Full values and timestamps stay available with `--details` or JSON. These flags affect text only. `--format json` returns one version-1 JSON object per display, including in watch mode (NDJSON). `--watch` displays immediately, rereads records and observes each parent's PID/start time, exit and report on every frame, then waits the interval. A positive finite `--interval` overrides `overview_interval_seconds` in `team/data/workflow.json` (default 2, resolved through `team.workflow-settings`; tests can use `AIENV_TEAM_WORKFLOW_CONFIG`). Missing/invalid interval settings fail only when watch needs that default. The existing `view` interval is unchanged. Non-TTY text has no screen-control escapes; Ctrl-C exits 130 and affects only the reader.

A stop-confirmation wait requires recorded coordination, phase `stopping` and nonempty `pending_targets`. Partial and full resumption appear in details as `再開途中` and `再開済み`; uncertain coordination is labelled unconfirmed. `confirmed` contains currently valid stop confirmations, invalidated by later running/unknown execution. `pending_targets` means no currently valid stop confirmation and can include resumed workers; details label it `有効な停止確認なし`. Finishing a consultation does not restore a stop confirmation; an explicit `stop-confirm` is required. JSON semantics remain unchanged.

Each project exposes parent observations/report, all assignment rows, last worker events, latest consultations by topic, stop/permission/review records, evidence and issues. Display time and parent observation time use UTC `Z`; child record times remain unchanged. Parent thread matching for assignments, coordination and Claude returns resolves first-run `thread.started`, then the saved run and project IDs through one resolver. Process start recording and observation call `ps` with `LC_ALL=C`; older Japanese start strings are compared by their date/time components. Unrecognized mismatches stay unconfirmed, and a reused PID with a different start time never proves liveness. Parent uncertainty makes child current states unconfirmed while preserving their last records; a finished parent does not imply finished children. Counts distinguish registered current children, running children and cumulative children (deduplicated by parent conversation and actual address). Each has `known` and `exact`; uncertain totals have null `exact`, with `unknown_projects`, and declaration corruption also sets `discovery_complete:false`. Individual record failures retain other readable information. Missing or corrupt `project.json` leaves readable consultation, stop and review history available as unconfirmed last records. An unreadable Projects directory or required interval setting exits 1 with `overview-source-error` or `overview-settings-error`; invalid arguments exit 2.

Use pending decisions, consultation outcomes/next actions and review states to choose which existing `collect` to run. Overview performs no model calls, conversation reads, cmux queries, starts/resumes/recovery, notifications, prune or state/Projects/Tasks/declaration writes. It creates no service or separate state registry and does not replace approval or report collection. Real acceptance and rollout remain the project leader's work.

#### Local record contract, version 1

`assign`, `event`, and `report` take `--state-dir "$STATE" --file "$JSON_FILE"`. The parent writes records; workers read them. The CLI checks required fields on entry and adds version/time to events and reports; it does not implement a permissions service.

| File | Contents and writes |
|---|---|
| `project.json` | Project folder/note, agreed goal/source, saved selection/conversation, latest run and recovery attempt flag. `init` creates it; lifecycle commands update it. Records made before 2026-12-25 may also hold unused `workspace`/`surface` values. |
| `assignments.tsv` | Append-only table with header `version id stage scope artifact role worker address parent_thread candidate model effort selection_ref replaces handoff_ref state_ref`. `assign` requires `id` through `selection_ref`; a replacement uses a new id plus `replaces` and `handoff_ref`. Earlier authors/addresses remain; `state_ref` is filled automatically. |
| `events.jsonl` / `latest.json` | Explicit state history and latest event per worker. `event` requires `actor:"parent"`, `event`, `worker`, `execution`, `work`, `ref`. Execution is `running/ended/unknown`; work is `working/consulting/consultation-wait/slot-wait/stop-requested/stopped/parent-wait/user-wait/done/replaced/unrecoverable/unconfirmed`. `consult` adds `peer`; `stop-request/stop-confirm/resume-permitted` add `targets`. Record decision, approval and recheck references alongside the evidence. |
| `runs/<n>/` | Per-invocation prompt, runner/wrapper/Codex process information, wrapper result, Codex events/errors and final report. `run.json` retains the thread and delivery outcome. The parent saves `report.json` with `report`: `summary`, `pending` (array), `reason`, `read_notes` (array), `written_notes` (array). Empty arrays mean none. The command adds `notification_attempted` and `notification`, then makes one delivery attempt per run after saving. |

Example event input: `{"actor":"parent","event":"stop-confirm","worker":"worker-a","execution":"ended","work":"stopped","targets":["worker-a"],"ref":"stop-report-reference"}`. Recovery completion uses `worker:"parent"`, `event:"recovery-complete"` and its verification reference. Events record the parent's judgement; this CLI does not stop or inspect children. The parent must establish that all targets stopped and required approvals/rechecks exist before recording resume permission.

Keep assignment/history/final snapshot and report/result records after closing, linked from the Projects note. Raw prompts, Codex event/error streams and runner diagnostic logs need not be permanent; the saved thread in `run.json` permits reading records after those raw files are retired. At closing, move the key points of each artifact's final “next-stage staffing” section into the project note: scope / next stage / required people and the consultation conclusion. These estimates stay separate from actual assignees. This tooling never writes the Vault. Live cmux delivery, real usage, parent-failure effects on children and human approvals still require the project leader's real-environment acceptance check.

### Native project workers (stage 2, main machine)

`install-main.sh` uses the ledger to link the whole `$HOME/.codex/agents` folder to `team/rules/codex-agents` when the resolved machine role is `main` and `team` is selected. The folder is linked, not each `.toml`: Codex 0.166 re-reads a custom role when spawning it and refuses a role file that is itself a symlink (`agent type is currently not available`), while files inside a linked folder are read normally. An existing real `$HOME/.codex/agents` folder must be moved aside once before installing. Sub installation does not deploy them. Each of the nine files contains only `name`, `description` and required-note references in `developer_instructions`; role bodies stay in Preferences, and models/effort stay in local candidate settings. This uses the [official custom-agent format](https://learn.chatgpt.com/docs/agent-configuration/subagents#custom-agents). Existing personal files use the normal managed-link backup; new placements and dangling managed links are reported as `CODEX AGENTS`. Dangling links are retained and cause nonzero exit. `--dry-run` only shows the plan. Definition updates do not establish that a running conversation has adopted them.

The parent chooses an initial candidate using suitability, usage and plan size. JSON adds resolved values to the existing candidate lookup; omitting `--format` keeps the TSV contract and exit behavior:

```bash
python3 team/connect/claude-code/role_candidates.py --role "$ROLE" --format json
python3 "$LEADER" worker-prepare --state-dir "$STATE" --file "$PREPARE_REQUEST" > "$PREPARED"
```

Candidate JSON is `{version:1,candidates:[...],unresolved:[...]}`. Entries contain `role/candidate/route/model/effort/ok/h5/d7/not_applicable_windows`; unresolved values and unavailable usage are `null`. Inapplicable windows also have `null` percentages and are named in `not_applicable_windows` (`five_hour` / `seven_day`). Missing, failed or stale usage is never marked inapplicable. TSV keeps `-` for both cases. Empty roles keep their existing reason codes in `unresolved`. Lookup remains presentation-only and exits 0 even on resolution errors; inspect the JSON and stderr. `AIENV_LOCAL_PROFILE_PATH`, `AIENV_MODEL_DEFS_FILE`, `AIENV_USAGE_CACHE_DIR`, `--profile` and `--agents-dir` retain their meanings.

`worker-prepare` reads the existing private version 1 state, checks the selected candidate and current usage, and returns preparation JSON without changing state or operating a worker. Put its request/result files in project work. Supply these request fields:

For new/replacement workers, it looks for `.codex/agents/<role>.toml` under the `cwd` saved in `project.json`, then falls back to `~/.codex/agents/<role>.toml` only when that file is absent. The same reference-only validation applies to either source; an invalid project definition is rejected. Ready results record the chosen file in `role_definition_source` (`null` on resume, which does not reload the role file). Candidate lookup's `--agents-dir` still refers to Claude definitions and does not control this search.

| Mode | Required fields in addition to `mode` |
|---|---|
| All | `request_ref`, `stop_remaining_percent`, `stop_ref`. References must name nonempty files. The stop point comes from approved Tasks; the CLI adds no default. Optional `confirm_reading` is boolean, default false. |
| `new` | Unused `id`, `role`, `candidate`, `stage`, `scope`, `artifact`. |
| `resume` | Current `assignment` id; role/selection/scope fields cannot be overridden. The last explicit execution must be `ended`. |
| `replace` | Current `assignment`, unused `id`, new `candidate`, `reason` (`quota-exhausted/resume-unavailable`), `old_execution_ref`, lasting `handoff_ref`. Inherits the old role, stage, scope and artifact; requires the old execution to have ended. |

Long conversations continue with the same worker using built-in compaction. New `replace` requests and `worker-unavailable` events reject `context-limit`; historical records with that reason remain readable and allow resuming the same worker.

The request reference supplies background, purpose, direction, scope, acceptance, artifact/report destinations and prohibitions. A ready result contains `assignment`, fresh `usage` (`checked_at/h5/d7/stop_remaining_percent/stop_ref/candidate`), `selection_sources` (profile/model-definition paths), `operation`, `target`, `agent_type`, `model`, `reasoning_effort`, `fork_turns:"none"`, `phase` and `message`. New/replacement preparation requires a reference-only installed role and an explicit Codex model and effort; it never executes resolver shell arguments or falls back to a default role/model. Resume uses the saved candidate, role, values and address, checks that definition still resolves identically, and refreshes usage. Absence from the native list does not erase an address.

The parent performs native `spawn_agent` with the returned explicit role/selection and no inherited conversation, then appends the actual worker/address to `assign`. Resume uses `followup_task` on the same target and keeps the same table row; `send_message` alone does not restart an ended worker. Native calls are session tools, not new shell commands. The first `read-confirmation` message requests only the three full reads, role and prohibitions, with no production. Save its response and record `worker-ready`, then prepare `resume` and deliver its `task` message. Missing or explicitly requested reading confirmation repeats that phase on the same address. The parent checks actual reading; matching names alone cannot prove it. Wait for native notifications while children run, and confirm their execution has ended before ending the parent's run.

Preparation exits 0 for `ready`, 3 for `deferred` with `reason` and `usage` (or null), 1 for input/reference/record errors (`project-leader: CODE: reason`), and 2 for CLI syntax errors. Deferred reasons are `already-running/execution-unconfirmed/resume-unavailable/quota-exhausted/usage-unavailable/stop-point`. Usage is checked for exhaustion, unavailable usage, then the 5h stop point. The preparation result’s `usage.not_applicable_windows` records windows omitted from a valid, fresh usage snapshot; these windows are excluded from quota and stop-point checks. With 5h inapplicable, available weekly quota permits preparation, while weekly remaining 0 still means `quota-exhausted`. Missing, failed or stale usage remains `usage-unavailable`; no synthetic percentage is supplied. Deferral does not authorize replacement. If the subscription is exhausted, a new worker also waits.

Keep the same record filenames, version and table columns. For stage 2, `selection_ref` points to the state's `events.jsonl`; the first `worker-started` for that assignment stores its initial selection. The parent adds `assignment` to these events, along with the existing `actor/event/worker/execution/work/ref`:

| Event | Execution / work and extra fields |
|---|---|
| `worker-started` | `running / parent-wait` or `working`; `prepare_ref`, native-result `ref`, `selection:{candidate,model,effort,usage,selection_sources}` copied from preparation. Usage (including `checked_at`) and setting references must also equal the preparation result. Each resume retains its fresh usage check. |
| `worker-ready` | `ended / parent-wait`; matching `role`, all three note names in `read_notes`, nonempty `prohibitions`; `ref` is the original confirmation. |
| `worker-finished` | `ended / parent-wait`; `report_ref`, `artifact_refs` (empty if none), `prepare_ref`. Save the full native response in the designated report file, check actual artifacts against the assignment, then record it. Existing files pointing to another result must get a new destination, never an overwrite. |
| `worker-done` | `ended / done`; `handoff_ref` for verification, required checks and parent acceptance. |
| `worker-slot-wait` | `ended` or `unknown / slot-wait`; `queue_class:consultation/production`, positive `queue_order`, `blocked_by` assignment ids. Before an address exists, use `worker:"parent",assignment:null,execution:"running",work:"slot-wait"` plus unused `planned_id` and `request_ref`; create no fictitious assignment. |
| `worker-unavailable` | `ended` or `unknown / parent-wait`, `unrecoverable` or `unconfirmed`; `reason` is a replacement reason or `stop-point/usage-unavailable/operation-failed`, supported by `ref`. Unknown execution cannot be replaced. |

The parent records consultation ahead of production in the wait queue without raising product limits or treating a queue record as a reservation. Check usage again before retrying. Replacement creates a distinct worker/address and row with `replaces/handoff_ref`, retaining the old author. Confirm the reason and old execution against evidence; hand over artifacts, assignments, effective decisions and reasons, conclusions, unresolved items, stopping point and next action. An operation that succeeded but failed to record must be recovered at its known address, not spawned again.

`status/collect` retain event additions and optional report `worker_refs` (assignment ids). The parent's `pending` must include missing results, incomplete reads and pending judgements. Execution completion does not approve artifacts; the parent's collection rules remain unchanged. Run `bash tests/test-project-workers-acceptance.sh` for the isolated acceptance suite. Actual value delivery/retention, reading/prohibition compliance, return after parent resume, slot release and failure recovery still require the project leader's small real-environment trial in project work.

### Consultation, stops and additional review (stage 3)

Use the existing `event/report/status/collect/worker-prepare` commands. The parent alone writes records; workers use native `send_message` for live peers and prepared `followup_task` for ended peers. Send stop signals immediately, then record the results. Delivery does not establish receipt, stopped execution or permission. Receivers decide whether a question belongs to their scope; the CLI checks assignment/worker membership in the same parent, without filtering by the meaning of scope.

`team/data/workflow.json`, resolved by ledger key `team.workflow-settings`, owns `consultation_round_limit`. `AIENV_TEAM_WORKFLOW_CONFIG` replaces its path for isolated tests. Change the limit only after the requirements decision. Missing/invalid settings give `coordination.status:"unconfirmed"`, reason `settings-unreadable`, and a null limit; no fallback value is inserted. Stop signals and reports can still be saved. Data-layer ledger keys require readable files; executable keys retain their execution checks.

Keep version 1, assignment columns and existing event fields (`actor:"parent",event,worker,execution,work,ref`). Structured child events add `assignment`; parent events use `worker:"parent",assignment:null`. Targets and participants are assignment ids. References identify saved evidence; new references must exist. Old unstructured events remain readable but do not prove structured consultation or stops.

| Event | Additional fields |
|---|---|
| `consult` | `assignment,peer,topic,subject,scope_ref,participants,phase,exchanges,receipt,dependencies,outcome,next_action`. `peer` is a worker; `phase` is `open/waiting/parent-wait/user-wait/concluded`. |
| `decision` | `topic` or `change`, `classification,disposition,reason,decider,decision_ref,diff_refs,next_action`. Classifications: `detail/requirements-scope/purpose-policy/unresolved`; dispositions: `effective/withdrawn/held`. |
| `stop-request` | `assignment,change,topic,owner,targets,scope_ref,reason,sent_refs:[{assignment,ref}]`. Preserve the full target list on additions. |
| `stop-received` | `assignment,change,targets:[self],received_ref`; receipt evidence is separate from sending. |
| `stop-confirm` | `assignment,change,targets:[self],position,touched_refs,incomplete,execution_ref`. Only `ended/stopped`, no incomplete work and execution evidence establish a stop. |
| `resume-permitted` | `change,targets,premises_ref,scope_ref,decision_ref,recheck_ref`. Requires all targets initially stopped; later permissions can cover remaining stopped targets after others have resumed. Each permission has a distinct `ref`. |
| `work-resumed` | `assignment,change,targets:[self],permission_ref,position`, with `running/working`; the permission must match that change and target. |
| `quality-review` | Review requirement and result fields described below; parent work is `parent-wait/user-wait`. |

Each `consult` stores the whole topic at that point. Use stable `topic` ids through renaming, redirection and replacement. `exchanges` is an ordered array of `{proposal_id,reply_id,proposal_summary,reply_summary}`. Preserve earlier pairs and count each substantive reply once; a counterproposal reply can be the next proposal. Receipt, redirection, resend and dependency-wait notices are not rounds. `receipt` is null or `{assignment,kind,ref}`, with `answering/redirect/dependency-wait`; `dependencies` names topics. `outcome` is null or `{classification,conclusion,reason,disposition,decision_ref,diff_refs,next_action}`; a detail can have null `decision_ref`. Summaries retain content and reasons after raw messages are retired. At the limit, unresolved topics go to the parent before another round. The CLI records explicit facts rather than judging message meaning; an actual excess remains visible as `over_limit:true`.

`status/collect` add `coordination:{status,reason,settings,topics,changes,reviews}`. Topics include `rounds/limit/over_limit/recorded_at`. Changes retain separate `sent/received/confirmed/pending_targets`, `permissions`, `resumed`, `all_stopped` and phase `stopping/stopped/resuming/resumed`. Permissions contain `targets/ref/premises_ref/scope_ref`. Full history preserves unresolved topics and stops when a worker's latest event changes. Parent failure makes coordination unconfirmed and leaves values as last recorded evidence. Corrupt history reports `record-error`. The existing `view` prints topic rounds and decision/stop waits; reads never write state.

Add optional `purpose:"work"` (default) or `"consultation"` to preparation. Its `coordination` contains `status`, related topic/change ids and `waiting_for_permission`. Work on an unpermitted target returns exit 3 / `resume-not-permitted`; an unconfirmed coordination dependency returns `coordination-unconfirmed` (usage is null if not checked yet). Owners also wait for all target stops before making the spreading change. Consultation keeps the same address/model/effort and refreshes usage. After reading confirmation, its phase is `consultation`; `worker-started` then permits `running/consulting`. A stopped worker's message explicitly allows only checking, discussion and stop reporting while awaiting the parent's permission. Reading confirmation remains first when needed. Consultation completion does not release a stop. Agreement and all-stopped do not grant permission; another unpermitted change still blocks work. Changes to the target list or scope after permission require a new change id.

For additional Claude review, the parent includes `claude_review:{review,required,triggers,scope_ref,basis_ref,request_ref,reason}` in its report and records the same data in `quality-review`. Triggers are `irreversible-design/release/uncertain`: hard-to-reverse design or technology choices, readiness to publish/deploy/seek final user approval, or doubt about either condition. Keep required, uncollected reviews in `pending`. `required:false` allows null `request_ref` with an explanation. States are `not-required/requested/received/adopted/rejected/held`; received means collected, not adopted. Adoption/rejection requires a verified `received` record for the same result fields and `decision_ref`; held retains a reason and next action. State the separate Codex worker's same-family verification in both the artifact and parent report.

The Mac leader uses the existing verifier candidate/usage lookup and these existing entry points:

```text
team/connect/claude-code/claude-exec.sh --role verifier --prompt-file REQUEST --out WRAPPER_JSON --task-id REVIEW_ID --model-def CANDIDATE
python3 team/connect/codex/project-leader.py resume --state-dir STATE --prompt-file RETURN --usage-ref USAGE
```

REQUEST asks for read-only findings, no artifact edits or test execution, and names a findings file distinct from unused WRAPPER_JSON. Wrapper stdout is `SESSION_ID/OUT/REASON/EXIT`; the final response is WRAPPER_JSON's `result`. Collect the full findings file, not just a returned location. RETURN is project-work JSON with `version:1,review,parent_thread,scope_ref,basis_ref,wrapper_exit,wrapper_reason,wrapper_out_ref,verifier_report_ref`; a missing report uses null and remains held. Pass the wrapper REASON value directly as `wrapper_reason`, including `"-"`. An omitted, null or empty reason is also accepted: the event validator normalizes it to `"-"` for storage and for comparing RETURN and prior receipts. Callers do not need to convert it. Successful receipt still requires exit 0 and both result files. The parent checks the same conversation/review/basis and records returned fields in `quality-review`, then decides adoption. Nonzero exit or missing response/findings cannot become received or approved. This CLI never launches Claude. Existing cost approval, review/test separation, closing gates and final user approval remain in force. Native delivery, receipt versus editing order and actual Claude collection still need a private project-work trial.

### Vault Backup Operations

`ai-brain/executor/backup-vault.sh` targets `$HOME/Data/obsidian`: if there are changes, it runs `git add -A && git commit` (message: `backup: YYYY-MM-DD HH:MM`), and pushes only if the `origin` remote is already configured (if not, it stops with a warning after committing). Details = the comment at the top of the script.

### Recurrence review

For version retrospectives, run `python3 ai-brain/executor/vault_inventory.py --recurrence --start 2026-11-01 --end 2026-11-30 --timezone Asia/Tokyo` (add `--json` for structured output). Dates include both endpoints; omit `--timezone` to use this machine's local dates. `VAULT` selects the Vault, and `--recall-log` overrides the log path resolved from the shared recall settings. This mode only reads files and writes its result to stdout. It excludes each lesson's first occurrence before filtering by date and checks whether a completed recall presented that lesson on the same day. The output includes the available recording period; missing records do not establish normal operation. Regular inventory reports lesson and decision format issues and never runs recurrence aggregation automatically. Format issues appear only in report §12 and the JSON `recall_format` field; they do not count toward health findings requiring attention. At the end of the S5 backfill, confirm that §12 reports zero format issues.

### Weekly Maintenance Runner (main only)

`ai-brain/executor/maintenance.sh` is the single weekly runner (Monday 06:00, installed by `ai-brain/assembly/install-maintenance.sh`). Details = the comment at the top of the script.

**State record contract (schema 2)** — `~/.claude/logs/maintenance/last-run.json` is the single source of truth for the weekly runner's result, read by the health judge (`ai-brain/executor/health_judge.py`, via the SessionStart hook and the Dock). The runner also writes `started_at`, `last_success_at`, `last_result` and `last_result_summary`. It no longer counts promotion candidates; historical logs and state keys are left in place and ignored by current displays.

- `run` — the most recent **start** and how it ended. Written unconditionally at start (`status: running`, together with `started_at`), and rewritten **as a whole with the runner's own content** on every one of the 6 endings: completed (finish / Phase 0 snapshot failure / Vault write-lock failure / run-dir creation failure) → `status: completed`; busy-skip (Phase 0 backup busy → `skipped` + `skip_reason: busy:backup0`; Vault write-lock busy → `skipped` + `busy:lock`). Fields = `run_id` (`<date>/<HHMMSS-pid>`), `run_dir`, `started_at`, `trigger` (`scheduled` / `manual`), `status`, `stale_after_seconds` (a copy of `MAINTENANCE_STALE_LOCK_SECONDS`; the reader uses it to tell "still running" from "interrupted"), `skip_reason`, `finished_at`. A record left at `running` past `stale_after_seconds` means the runner died without a completion record.
- `completed` — the most recent **completion record** (only the 4 completed endings write it; busy-skips leave the previous one). `fully_ok` is true only for a fully clean run. `steps[]` holds **one entry per abnormal step** (clean steps are not listed): `id` (`phase0-dir` / `phase0-lock` / `phase0-backup` / `phase0-export` / `phase1-drift` / `phase1-inventory` / `phase3-summary` / `phase3-backup` / `phase3-record`), `name`, `result` (`fail` / `warn` — a child's failure the runner continued past is still `fail`; `warn` is only a drift finding), `reason` (verbatim, never truncated; control characters normalized to spaces), `actor` (`AI` / `本人` from the runner's fixed table — drift findings are `本人`, everything else `AI`, unknown ids fall to `本人`), `log_ref` (that step's log under `run_dir`). `info[]` = informational notes that are not steps (unknown `config.toml` keys, declaration prune not performed).
- `success_streak` — number of consecutive fully-clean completions (reset to 0 on any abnormal completion).
- `ack` — the leader AI's "handled, judge on the next run" note (see *Acknowledging a finding*). The runner deletes it on the next fully-clean completion and keeps it on a re-failure (the judge then reports "re-failed after ack" because `ack.run_id != completed.run_id`).

**Manual kick (`ai-brain/executor/maintenance-kick.sh`)** — runs the weekly runner through launchd (`launchctl kickstart` without `-k`), so it uses the same executable, environment (plist `HOME` / `PATH` / `USER`) and record as the scheduled run; it leaves a marker so the record says `trigger: manual` (a raw `launchctl kickstart` is recorded as `scheduled`). It refuses to start when the LaunchAgent is not loaded (`KICK_REFUSED:not_loaded`, exit 2), when the Vault write-lock is held or `run.status` is `running` within `stale_after_seconds` (`KICK_REFUSED:busy`, exit 3), or when the marker cannot be written (exit 4); `KICK_FAILED` (5) if kickstart fails, `KICK_TIMEOUT` (6) if no new `run.run_id` appears within 30 s (this also removes the marker — a run that starts late past this point is recorded as `scheduled`, not `manual`). On success it prints `RUN_ID:<id>` and `STATE_FILE:<path>`; with `--wait` it also waits until `run.status != running` and prints `STATUS:<completed|skipped>` plus `FULLY_OK:<true|false>` (or `SKIP_REASON:<busy:…>` — a busy-skip is not a failure; re-run a few minutes later). `KICK_WAIT_TIMEOUT` (7) if the completion record never appears.


**Acknowledging a finding (`health_judge.py ack`)** — the leader AI records "handled; judge on the next production run" in `last-run.json`'s `ack`:

```
python3 ~/Workspace/Tools/takumi009-ai-env/ai-brain/executor/health_judge.py ack \
  --last-run <path> --note "<what was done, one line>" \
  [--session-id <sid>] [--observation <session-observation.json>]
```

`--session-id` is optional; when omitted the current leader session id is read from the observation record (`${HEALTH_OBSERVATION_FILE:-$HOME/.claude/logs/health/session-observation.json}`, written by the SessionStart hook — there is no `CLAUDE_CODE_SESSION_ID` environment variable). If that cannot be read either, `session_id: null` is written (the ack still counts; the sid is for audit). It writes `{"at", "note", "session_id", "run_id"}` (`run_id` = the current `completed.run_id`) atomically. **Accepted only when** the record parses, `completed` exists, `completed.fully_ok == false` with at least one step, the runner is not running (`run.status == running` within `stale_after_seconds`) and the write-lock is not held; only `completed.steps` items can be acked (not-started / interrupted / broken / legacy / inventory / load / recall items have no ack — their OK condition is judged automatically on the next run or next session). Otherwise it prints one fixed line `ACK_REFUSED:<running|locked|broken|no_completed|nothing_to_ack>` and exits non-zero without touching the file. An ack never changes the health stage; only a production run does (expiry = deleted on the next fully-clean completion, kept on a re-failure).

### Usage Monitoring (usage_snapshot.py)

**Manual check**: `python3 usage/executor/usage_snapshot.py` prints the same 3 lines on demand (add `--json` for a single-line machine-readable snapshot). Details (the `UserPromptSubmit` block, prerequisite fetcher, Codex "tickets") = the docstring of `usage/executor/usage_snapshot.py`. While a Claude window has not started, the line shows `残100%（未開始）`; once a window's reset time has passed without a newer value it shows `残100%（リセット済・推定）` (an estimate shown only in the human-readable line — `--json` keeps the cached facts).

To show this machine's monthly plan beside each pool name, create `~/.config/takumi009-ai-env/usage-plans.json` (override the path with `AIENV_USAGE_PLANS_FILE`):

```json
{"claude-subscription": "", "codex-subscription": ""}
```

Replace each empty string with the monthly price label for that machine's account. Use the pool's `pool_ref` as the key. Labels appear as `Claude枠（monthly price label）:` in human output and prompt blocks; `--json` stays unchanged. Missing/unreadable files, malformed JSON and invalid labels are ignored. Whitespace-only labels are invalid. Labels must be a single line without newlines, control characters or full-width spaces. After trimming surrounding whitespace, labels must be at most 80 characters. Keep real values outside the repository; sub machines may use different accounts. `install-main.sh` does not create it or fill in plan values.

### Usage fetcher (usage/executor/usage-fetch.sh / usage/assembly/install-usage-fetch.sh)

Install it with `usage/assembly/install-usage-fetch.sh` (a plain bootstrap+enable installer, same shape as `install-backup.sh`; `--dry-run` only prints the current state). Details = the comments at the top of `usage/executor/usage-fetch.sh` and `usage/assembly/install-usage-fetch.sh`.

### Drift Detection (check-drift.sh)

```sh
core/assembly/check-drift.sh
```

Checks the following 5 points and lists them (**it does not exit 1 even if drift is detected** = a report tool for manual checking): ① managed symlinks and the generated `~/.claude/settings.json`, ② the generated `~/.codex/config.toml`, ③ uncommitted changes in this repository, ④ `ai-brain/data/vault-public/Preferences` vs. the real Vault (informational only), ⑤ the Vault-backup / private-patch remote is still **private** on GitHub. ① and ② use the ledger's placement list for the selected functions (② only when the list has the Codex config). Details = the comment at the top of the script.

On the main machine, also checks that each role under `team/rules/codex-agents/*.toml` has an `external-cli` candidate in the local profile, reporting only the role name when missing; unresolved profiles and unknown roles follow the existing profile checks.

Two modes do return an exit code:

- `core/assembly/check-drift.sh --managed-symlinks-only` — placement health check: every item of the placement list (`ledger-tool.sh placement`) is in place and every hook command registered in `~/.claude/settings.json` exists and is executable. 0 = healthy, 1 = something missing or wrong (`update-sub.sh` uses it too).
- `core/assembly/check-drift.sh --forward-refs [--dotfiles <path|none>]` — retirement precheck (read-only): looks for the old paths marked `撤去` in `core/data/moves.tsv` in 5 places (link targets of symlinks under `~/.claude` and `~/.codex`, `~/.claude/settings.json`, `~/Library/LaunchAgents/*.plist`, the tracked files of the dotfiles checkout, the Vault's `Preferences`) and prints one `<kind><TAB><location><TAB><old path>` line per hit; 0 = none, 1 = some. The dotfiles checkout is `--dotfiles` (wins), else `DOTFILES_DIR` (default `~/Workspace/Tools/dotfiles`); `--dotfiles none` = this machine doesn't use dotfiles (dotfiles is skipped with one "対象なし" line on stderr; with no hits the exit is still 0); a missing or unreadable checkout or Vault (`VAULT`) exits 2. A running process that read a path when it started (the Dock panes) can't be seen — hence the restart in the procedure above.

### Restore Runbook (Disaster Recovery / Main Migration)

> An actual recovery drill has been performed in an isolated environment, confirming this procedure works (verified 2026-07-08).

#### When the main Mac breaks (disaster recovery)

On the new Mac, run the following in order:

```sh
# 1. Prerequisite tools (after installing Homebrew)
brew install gh && gh auth login          # GitHub auth (needed for the subsequent private clones)

# 2. Restore the Vault (external brain = memory)
git clone <URL of the Vault backup repo (private)> ~/Data/obsidian

# 3. Base package + private patch
git clone <URL of this repository> ~/Workspace/Tools/takumi009-ai-env
git clone <URL of the private-patch repo (private)> ~/Workspace/Tools/takumi009-ai-env-private
cd ~/Workspace/Tools/takumi009-ai-env && brew bundle
~/Workspace/Tools/takumi009-ai-env-private/install-private.sh   # Restores docs/ and ngwords

# 4. Rebuild the environment
mkdir -p ~/.config/takumi009-ai-env
cp team/data/profile.md.sample ~/.config/takumi009-ai-env/profile.md    # local config isn't part of any backup — recreate it
cp team/data/models.conf.sample ~/.config/takumi009-ai-env/models.conf  # (edit machine_role/model defs back to what this machine had)
core/assembly/install-main.sh --with-dotfiles   # symlinks + dotfiles
ai-brain/assembly/install-backup.sh             # Resume periodic backups
ai-brain/assembly/install-maintenance.sh        # Resume the weekly maintenance runner
usage/assembly/install-usage-fetch.sh --dry-run  # Resume usage tracking: print the current state first
usage/assembly/install-usage-fetch.sh            # Resume usage tracking

# 5. Log in to each app (manual): Claude Code / Codex / others
```

- Scope of what's restored = **everything up to the pushed state** (uncommitted work is lost)
- The maximum backup delay depends on the Mac's sleep state

#### Main migration (planned move to a new Mac)

1. On the old main, do a final sync: `ai-brain/executor/backup-vault.sh` → `ai-brain/executor/export-public-vault.sh` → confirm there's nothing unpushed with `core/assembly/check-drift.sh`
2. Run the "disaster recovery" procedure above on the new Mac
3. Stop the old main's LaunchAgents (`launchctl bootout gui/$(id -u)/com.takumi009.<label>`) — **there is always exactly one main** (this preserves the uniqueness of edit permission / push location)

### Continue in the same conversation

Claude Code and Codex use built-in automatic compaction and continue in the same window. The starting value depends on the role: 700k tokens for the Mac leader (`CLAUDE_CODE_AUTO_COMPACT_WINDOW`) and 500k for project leaders and workers (`AIENV_WORKER_COMPACT_WINDOW`), both in `core/assembly/settings.json`. `claude-exec.sh` passes the worker value to each Claude worker, and Codex always uses the worker value. Built-in subagents created inside a Claude conversation inherit that conversation's value; roles in the roster are always started through `claude-exec.sh`. Codex starts at the smaller of this value and 90% of the model's context window. The existing warning uses the Mac leader's value minus `CTX_REWARN_STEP` (initially 50k) to prompt recording at 650k. Update the project note at stage boundaries and before large operations when information remains unrecorded; the warning cannot guarantee it arrives before compaction. Keep progress, next work, cautions, and links to decision reasoning in the project note and project files. Leaders do not open a new session because of length, a stage ending, or a break; idle compaction uses tool defaults. Only the user starts a new session, after checking that the previous leader and child work have stopped.

To change a starting value, edit it there and run the existing `core/assembly/install-main.sh` yourself. It validates the integer and warning interval, generates Claude's environment and Codex's `model_auto_compact_token_limit`, and preserves this machine's Codex hook enablement and trust state. Invalid or unreadable settings fail without replacing the affected configuration; changed hooks require Codex's normal trust check. Run `core/assembly/check-drift.sh` to compare against these values. Verify both generated settings and effective behavior in a test window you open: generation alone does not prove the value is active, since model windows and higher-priority settings may constrain it. Restore the immediately preceding settings if application is incomplete. After compaction, confirm the startup rules were injected in full and read any missing text before continuing from the project note.

### Tests

```sh
bash tests/run-all.sh
```

This runs every `tests/test-*.sh` suite one after another and exits non-zero at the end if any of them failed. None of them depend on the real Vault, real GitHub, the real `~/.claude`, or the real `~/.codex` — they run entirely against disposable fixture directories (`rg` and `gitleaks` are required; both are already available once `brew bundle` has been run). This run also includes the component-ledger check (`tests/test-ledger.sh`, driven by `core/assembly/ledger-tool.sh check`): every part and suite has exactly one ledger row, there are no cross-function references outside the key-lookup mechanism, no forwarding mark is left in the move map, no retired old path is tracked, and no tracked symlink points inside the repo, and every hook/LaunchAgent target that `install-main.sh` registers actually exists.

### License

[MIT](LICENSE)

---

## 日本語

このリポジトリは、Claude Code / Codex を中心とした AI 作業環境を**どの Mac でも再現できる形**にした「基本パッケージ」です。全体のアーキテクチャは次のとおりです。

```
サブ環境   ＝ 基本パッケージ（このリポジトリ・public）
メイン環境 ＝ 基本パッケージ（このリポジトリ・public）＋ 私的パッチ（別リポジトリ・private）
```

- **基本パッケージ（このリポジトリ）**: AI本体のコード・ルールすべて（Claude/Codexの設定・hooks・agents・エクスポート/バックアップの仕組み）。単体でサブ環境として完結して動きます。
- **私的パッチ（別リポジトリ・private）**: 基本パッケージに被せる差分＝Vault実体（私的ノート群）や公開できない設定。個人Mac（メイン）にのみ存在します。

### 権限モデル: メイン／サブ

| 権限 | マシン | 権限 |
|---|---|---|
| **メイン** | 個人Mac（常に1台） | 編集権限あり。ルール・設定の変更/追加はここだけ。public/privateどちらのリポジトリへも push できる唯一の地点 |
| **サブ** | 2台目以降のMac | 編集権限なし（参照専用）。このリポジトリを clone して pull するだけ |

サブでルールを直したい事案が出た場合は、その場では直さずメインへ持ち帰って反映し、次回 pull で配布します。

### 構成

v1.1 機能の部品化:

repo は人が取る単位＝**機能** 6 つに分かれ、各機能の内側は**層**（`data`／`rules`／`executor`／`connect`／`assembly`。`connect` は提供元（Claude Code・Codex・macOS・cmux・CODE27）ごとに 1 フォルダ）で分かれています。**台帳**（`core/data/ledger.tsv`）が、全部品の機能・層・提供元、全スイートの機能、本人を呼ぶ箇所を引ける唯一の場所で、**移動表**（`core/data/moves.tsv`）が旧パス→新パスの唯一の記録です。両方とも `core/assembly/ledger-tool.sh check` がテスト実行のたびに実フォルダ・この README の構成節と突合します（詳細＝後述「台帳」節）。

```
takumi009-ai-env/
├── ai-brain/                   # Vault の読込・想起・バックアップ・週次メンテ・公開出力
│   ├── connect/                # 配置済みリーダーフックの構成・信頼状態の観測
│   │   └── leader-hooks/
│   ├── executor/               # vault-recall.sh・bootstrap-vault.sh（SessionStart 合成器への寄与）・
│   │                           # must_read.py（必読ノートの全文を分けて渡す）・
│   │                           # backup-vault.sh・maintenance.sh／maintenance-kick.sh・export-public-vault.sh・
│   │                           # health_judge.py・Vault の検出器群
│   │                           # （maintenance_run_step.py・vault_inventory.py・vault_lib.py）
│   ├── assembly/                # install-backup.sh・install-maintenance.sh・LaunchAgent plist 2 本（backup-vault／maintenance）
│   └── data/
│       ├── templates/           # private 骨格フォルダの README 雛形
│       └── vault-public/        # Vault の公開フォルダのスナップショット（後述）
├── team/                        # ワーカー起動・職種定義・配役表とモデル定義の解決・委任の柵・Codex 接続
│   ├── rules/
│   │   ├── agents/               # Claudeワーカーの職種参照（1職種＝1 .md）
│   │   └── codex-agents/         # Codexワーカーの職種参照（1職種＝1 .toml）
│   ├── data/                     # profile.md.sample・models.conf.sample
│   ├── executor/                 # profile_resolve.py（配役表・モデル定義の解決器）
│   └── connect/
│       ├── claude-code/          # claude-exec.sh・delegation-gate-v2.sh・inprocess-gate.sh・
│       │                         # role_candidates.py・guard_common.sh
│       └── codex/                # codex-exec.sh・project-leader.py・AGENTS.md・hooks.json・config.toml テンプレ（生成）
├── usage/                        # 使用率の取得・保存・発言への注入
│   ├── executor/                 # usage-fetch.sh・usage-source.sh・usage-inject.sh・usage-block.sh・usage_snapshot.py・
│   │                             # usage-notify.sh（閾値の判定と通知状態の記録。送る段は口へ）
│   ├── connect/
│   │   ├── claude-code/          # fetch.sh＋usage.env（提供元の宣言）
│   │   └── codex/                # fetch.sh＋usage.env（提供元の宣言）
│   └── assembly/                  # install-usage-fetch.sh・使用率取得 LaunchAgent plist
├── notify/                        # 本人を呼ぶ（表示＝Dock は含まない）
│   ├── executor/                  # notify.sh（口＝呼出・応答を受け、台帳が引く送り手へ渡す）
│   └── connect/                   # 届け先ごとの送り手（deliver.sh）。受ける知らせ＝台帳の「知らせ」列
│       ├── macos/                 # deliver.sh（macOS 通知）
│       └── code27/                # deliver.sh（CODE27 の呼出の消去＝応答だけ）
├── dock/                          # cmux Dock への供給側（描画は別リポジトリ dotfiles）
│   └── executor/                   # cmux-next-model.sh・cmux-task-model.sh・cmux-task-declare.sh・dock-pane-resolve.sh・共有 lib
├── core/                           # 全部入りの組立・台帳・ズレ検知・サブ機更新・特定機能に属さない汎用部品
│   ├── executor/                   # pid-lock.sh・status-file.sh・vault-paths.sh・audit.sh・notice.sh（知らせの共通部品）・
│   │                                # ngwords-path.sh（audit.sh・export-public-vault.sh の NG 語ファイルの既定の解決）
│   ├── connect/
│   │   └── claude-code/            # session-start-compose.sh（SessionStart 合成器。`bootstrap-vault.sh` の登録名で動く）・
│   │                                # bash-danger-gate.sh・bash-policy-gate.sh・context-size-warn.sh・
│   │                                # prompt-answer.sh（本人の入力の検知→応答。`code27-call-clear.sh` の登録名で動く）
│   ├── assembly/                    # install-main.sh・install-sub.sh・update-sub.sh・check-drift.sh・check-sub-update.sh・
│   │                                # managed-symlink.sh・settings.json テンプレ（生成）・ledger-tool.sh
│   └── data/
│       ├── ledger.tsv                # 台帳（全部品・全スイートの機能・層・提供元・鍵。後述）
│       ├── moves.tsv                 # 旧パス→新パスの対応表（v1.1 機能の部品化）
│       └── ngwords.txt               # NG 語定義（私的・git 管理外。私的パッチが張る）
├── Brewfile                          # `brew bundle` の依存
└── tests/                            # ユニットテスト
```

注: v1.1 以前の `claude/`・`codex/`・`scripts/`・`cmux/`・`config/`・`launchagents/` は、もうありません。v1.1 が一部の旧パスに残した転送 symlink は v1.2 で撤去しました。撤去した旧パスは `core/data/moves.tsv` に印 `撤去` で残り、`core/assembly/check-drift.sh --forward-refs` がそれを名指す先が残っていないことを確かめます（「ズレの検知」節）。

### 役割: リーダー／ワーカー／Codex

`team/rules/agents/` およびこの環境のワークフローは、次の3つの役割語を軸に組み立てられています。

- **リーダー（orchestrator）**: Claude・Codex のどちらでも担えるメインセッション。意思決定・ユーザー対話・工程全体の采配を行い、実装/調査/テストは自分でやらずワーカーへ委任します。
- **ワーカー（worker）**: `team/rules/agents/` 配下の役割定義（1 ファイル＝1 職種。集合はディレクトリの中身そのもの＝現在は要件定義・設計・実装・検証・調査・運用・採用判定）で起動されるサブエージェントです。
- **Codex**: リーダーにもワーカーにもなれます。検証役として起動する場合は `team/connect/codex/codex-exec.sh`（`codex exec` の Bash ラッパー）を使い、レビュースレッドの継続はラッパーの `--resume` で行います。ワーカー自身は起動せず、工程の成果物が完成したらリーダーが検証を開始し、ワーカーは指摘を修正します。

ワーカーの起動の仕組みの詳細＝`team/connect/claude-code/claude-exec.sh` 冒頭のコメント。

#### 職種定義の契約と設定変更の手順

**職種定義の契約**（`team/rules/agents/<職種>.md` 1 本の中で全部満たせる。検査＝`bash tests/test-agent-definitions.sh`）
(a) 職種名（ファイル名＝`name`）は `^[a-z][a-z-]*$`（英小文字とハイフンのみ・先頭は英字・数字と `:` は不可。⚠️ 配役表 resolver の禁止キー部分一致語＝`auth`・`token`・`secret`・`password`・`credential`・`cookie`・`passphrase`・`access_key`・`api_key`・`private_key` を含む名前は `role.<職種>` 行が MINIMAL で拒否される＝例 `test-author` は不可） (b) frontmatter `name:` がファイル名（拡張子除く）と一致 (c) 組込み種別名（Explore・Plan・general-purpose・claude・statusline-setup・claude-code-guide）と衝突しない (d) `description:`・`tools:` が非空・本文が非空 (e) frontmatter に `model:`・`effort:` を書かない (f) 本文に `## 権限` 見出しがちょうど 1 件・`worker-role-prompts` への参照 0 件。

Vault への記録はすべてリーダー自身が行う。

**設定変更の手順**（追加・削除・改名とも）: ① `team/rules/agents/<職種>.md` を書く／消す。案件内のCodex職種は同名の参照だけの `team/rules/codex-agents/<職種>.toml` も揃える ② `~/.config/takumi009-ai-env/profile.md` の `role.<職種>: …` 行を足す／消す（`team/data/profile.md.sample` が当該職種を参照していればそちらも） ③ `bash tests/test-agent-definitions.sh` が exit 0（数秒） ④ 追加は `bash core/assembly/install-main.sh` を再実行して `~/.claude/agents/<職種>.md` を配置・削除は `rm ~/.claude/agents/<職種>.md`（dangling symlink の除去）。メイン機のCodex職種も同じ再配置・リンク切れ報告の扱いで、詳しくは「案件内の内蔵ワーカー」節。Agent 経路は次に起動するセッションから有効（起動中のセッションは追随しない）。ラッパー経路は即時。改名＝削除＋追加。コア規範が名指す職種（工程 9 職）の削除・改名は規範改訂を伴う通常の変更。

### 公開 Vault スナップショット（`ai-brain/data/vault-public/`）について

このリポジトリの `ai-brain/data/vault-public/` は、外部脳（Obsidian Vault）のうち「個人情報を含まない」と決めたフォルダ（現状 `Preferences/`）だけを丸ごとコピーしたスナップショットです。個人情報を含みうる残りのフォルダ（`Personal/` `Knowledge/` `Decisions/` `Projects/` `Fragments/` `Explorations/` `Blogs/`）は、**中身を含めず空フォルダ＋README.mdだけ**を再現しています（サブ機で書き込もうとした際に「フォルダが無い」で失敗しないようにするため）。export の起点は 2 つ＝週次 `maintenance.sh` の Phase 0 と、メイン機での案件の締め（`check-drift.sh` はスナップショットの遅れを informational として表示するだけ）。

生成・更新は `ai-brain/executor/export-public-vault.sh` が行います（詳細＝スクリプト冒頭のコメント）。

### 台帳（`core/data/ledger.tsv`）

全部品（ファイル・フォルダ）・全スイート・本人を呼ぶ全箇所は、この TSV 1 本（列＝種類・パス・機能・層・提供元・鍵・備考・知らせ・配置）から引けます。`core/assembly/ledger-tool.sh check` が、実フォルダ（`git ls-files` から導出）・移動表（`core/data/moves.tsv`）・この README の構成節それぞれと突合し、食い違いを 1 件 1 行で報告します。移動表は v1.1 の分割の記録で、v1.1 時点の部品・スイートには行がありますが、v1.1 より後に足した部品・スイート（例＝`tests/test-notify.sh`）は台帳の行だけで、移動表には足しません。同じツールの `lookup <鍵>` が、他機能の部品名を書かずに呼ぶ経路です（例＝「AI Brain のヘルス判定機」「Dock の宣言 CLI」）。鍵が無ければ予定された省略、台帳異常・実体異常は固定文 `LEDGER: …` で報告します。8 列目「知らせ」は Notify の送り手の行だけが持ち（`call.alert`・`call.usage`・`call.ask`・`answer` のカンマ区切り。`call` だけなら全ての呼出）、`route <知らせ>` がその知らせの送り手を台帳の行順に返します（`<届け先><TAB><パス>`）＝口は届け先の名前を持たずにこれで引きます。部品・スイートを足すときは、この台帳に 1 行を足します（FR-14）。

9 列目「配置」は、組立がその部品をどこへ置くか＝`-`（置かない）か `<仕方>:<置き場>`（空白区切りで複数可）。仕方＝`link`（部品への symlink。フォルダの行は配下の各ファイルを同名で）・`gen`（`$HOME` を埋めた生成物）・`run`（部品＝配置手順を実行し、手順が自分で置く）。置き場は `$HOME/` で始まるライブ位置。`ledger-tool.sh placement [--all]` が選択の機能の配置一覧を台帳の行順に返します（`<仕方><TAB><置き場><TAB><実体><TAB><機能>`。`--all`＝全機能）。機役割による除外は `--all` にも適用し、Codex職種定義は既存resolverでmainと確認できたときだけ含めます。組立・フックの登録・選択外の機能の掃除・`check-drift.sh` は同じ絞り込み済み一覧を使います。

**機能の選択**: `core/assembly/install-main.sh --select ai-brain,core` は名指した機能だけを置き（カンマ区切り。`ai-brain`・`team`・`usage`・`notify`・`dock`・`core` から。Core は常に含む）、選択を `~/.config/takumi009-ai-env/components.env` に `AIENV_COMPONENTS=ai-brain,core` として保存します（パスは `AIENV_COMPONENTS_FILE` で上書き可）。ファイルが無い＝全部入り。`--select all` はファイルを消して全部入りへ戻します。`--select` なしは保存済みの選択のまま。`install-sub.sh --select …` は同じ引数を渡し、`update-sub.sh`（引数なし）は常に保存済みの選択で組み立てます。照会（`lookup`・`route`・`placement`）は選択外の機能の行を無いものとして扱います。戻すときは前の選択を明示して組立を再実行します。組立は `launchctl` を実行しません＝出力の末尾に、選択の機能の常駐の登録コマンドと選択外の機能の常駐の解除コマンドを毎回示します（済みならその旨を添える）。

### 導入手順

#### 0. 依存ツールの導入（共通）

```sh
brew bundle          # Brewfile を見て ripgrep・gitleaks・jq・gh・macmon を導入
```

Claude Code / Codex 本体アプリは brew 管理外のため、各公式サイトから別途インストールしてください。`install-main.sh` は Python 3.11 以上（`tomllib` が使える `python3`）を必要とし、通常実行・dry-run とも設定変更前に検査します。

`core/data/ngwords.txt`（`export-public-vault.sh`・`audit.sh` が使うNGワード定義）は私的データのため**このリポジトリには含まれません**。旧既定 `scripts/ngwords.txt` にだけある場合、両ツールは止まって移す 1 コマンドを表示します。`export-public-vault.sh`/`audit.sh` をそのまま実行するには、`NGWORDS_FILE=/path/to/your/ngwords.txt` で自分のファイルを指定するか、自分のNGワード定義を作成してください。

#### メイン環境

```sh
git clone <このリポジトリのURL> ~/Workspace/Tools/takumi009-ai-env
cd ~/Workspace/Tools/takumi009-ai-env
mkdir -p ~/.config/takumi009-ai-env
cp team/data/profile.md.sample ~/.config/takumi009-ai-env/profile.md    # 配役表（メイン機の実値）
cp team/data/models.conf.sample ~/.config/takumi009-ai-env/models.conf  # モデル定義（メイン機の実値）
core/assembly/install-main.sh          # Claude Code／Codex の接続部品を ~/.claude・~/.codex へ symlink 化
ai-brain/assembly/install-backup.sh    # Vaultバックアップ用LaunchAgentを配置
ai-brain/assembly/install-maintenance.sh   # 週次メンテナンスランナー用LaunchAgentを配置（メイン専用機能）
usage/assembly/install-usage-fetch.sh --dry-run  # 使用率取得器: まず状態だけ確認（何もしない）
usage/assembly/install-usage-fetch.sh            # 使用率取得器のLaunchAgentを導入
```

詳細＝`core/assembly/install-main.sh`（`*.sample`・生成物）・`core/assembly/managed-symlink.sh`（退避規則）・`team/connect/claude-code/role_candidates.py`・`ai-brain/assembly/install-backup.sh`／`install-maintenance.sh`・`team/connect/codex/codex-exec.sh --help`・`team/connect/claude-code/claude-exec.sh` の冒頭コメント。

メイン環境では、この基本パッケージの上に**私的パッチ（別のprivateリポジトリ）**を重ねます。私的パッチには Vault の実体（`~/Data/obsidian`）や、公開できない設定が含まれます。私的パッチの導入手順は当該リポジトリ側のドキュメントを参照してください。

##### 既存メイン機の v1.1 取込み手順

この機にすでに v1.1 より前の checkout がある場合、以下を**この 1 か所**の手順でまとめて反映します:

```sh
cd ~/Workspace/Tools/takumi009-ai-env
git pull --ff-only
core/assembly/install-main.sh --with-dotfiles   # 全部入りインストーラを再実行（全フックの再link・settings.json再生成）
ai-brain/assembly/install-backup.sh             # Vaultバックアップ LaunchAgent を新しい起動対象で再導入
ai-brain/assembly/install-maintenance.sh        # 週次メンテナンス LaunchAgent を新しい起動対象で再導入
usage/assembly/install-usage-fetch.sh           # 使用率取得器 LaunchAgent を新しい起動対象で再導入
core/assembly/check-drift.sh                    # drift 0 件を確認（登録フックの全コマンド・LaunchAgent の起動対象が実在すること）
```

##### 既存メイン機の v1.2 取込み手順（束 B＝通知の口）

```sh
cd ~/Workspace/Tools/takumi009-ai-env
git pull --ff-only
core/assembly/install-main.sh --with-dotfiles   # 全部入りインストーラを再実行（登録フック code27-call-clear.sh の実体が core/connect/claude-code/prompt-answer.sh へ）
core/executor/audit.sh --quick                  # NG 語ファイルが旧 scripts/ngwords.txt のままなら失敗して 1 コマンドを表示する＝それを実行してから、この行をもう一度
core/assembly/check-drift.sh                    # drift 0 件を確認
```

##### 既存メイン機の v1.2 取込み手順（束 C＝台帳駆動の組立・転送の撤去）

束 C は旧パスの転送 symlink を撤去します。先に dotfiles を更新して Dock の Project・Task の 2 枠を再起動し（供給のパスを起動時に 1 回だけ読むため）、それからこの repo を取り込みます:

```sh
git -C ~/Workspace/Tools/dotfiles pull --ff-only          # 先に dotfiles（v1.2 の commit で Dock の供給を新パスへ）
# ここで Dock の Project・Task の 2 枠を再起動する（cmux を Cmd+Q で終了して開き直す）
cd ~/Workspace/Tools/takumi009-ai-env
git pull --ff-only
core/assembly/install-main.sh --with-dotfiles   # 保存済みの選択のまま（保存なし＝全部入り）
# 出力の末尾を読む＝示された常駐の登録・解除のコマンドを要るぶん実行する
core/assembly/check-drift.sh --managed-symlinks-only   # 配置の健全性検査＝exit 0 で全配置・全登録フックの実体が揃っている
core/assembly/check-drift.sh --forward-refs            # 撤去の前提検査＝出力なし・exit 0 で撤去した旧パスを名指す先が無い
```

##### 既存メイン機の S4 反映手順

`core/assembly/install-main.sh` の実行後、起動中のリーダーセッションを再起動します。

#### サブ環境

```sh
git clone <このリポジトリのURL> ~/Workspace/Tools/takumi009-ai-env
cd ~/Workspace/Tools/takumi009-ai-env
mkdir -p ~/.config/takumi009-ai-env
cp team/data/profile.md.sample ~/.config/takumi009-ai-env/profile.md    # コピー後にmachine_role（必要ならrole.leaderも）を書き換える
cp team/data/models.conf.sample ~/.config/takumi009-ai-env/models.conf  # コピー後にこの機で使う定義だけ残す／有効化する
core/assembly/install-sub.sh
```

詳細＝`core/assembly/install-sub.sh`・`core/assembly/check-sub-update.sh`・`core/assembly/update-sub.sh` 冒頭のコメント。

##### 既存サブ機の更新（新しい schema・設定が届いたとき）

1. `git pull --ff-only`（`update-sub.sh` ではなく素の pull。旧プロファイルのままでは `update-sub.sh` 自体が拒否するため）。
2. schema が変わったときだけ: sample を実体へコピーし（`cp team/data/profile.md.sample ~/.config/takumi009-ai-env/profile.md`・`cp team/data/models.conf.sample ~/.config/takumi009-ai-env/models.conf`。既存の実体は先に退避・権限 `0600`）、プロファイルをサブ機用に編集する——最低限 `machine_role: configured value=sub`（sample はメイン機の値のため）、必要に応じて `role.leader`・`no_read_paths`・`team_mode` も。`core/assembly/install-sub.sh --check-profile` が resolve 結果を1行で返す（副作用ゼロ）。
3. `core/assembly/update-sub.sh` — pull → `install-sub.sh` → `ai-brain/data/vault-public/Preferences/` 再同期を毎回行う（引数なし・旧・再同期フラグは廃止）。`done.` で終わることを確認し、新しいセッションの開幕1行で版を確認する。`AGENTS: dangling` が出た場合は、表示されたファイルを削除する。

サブ機の v1.2 束 C の取込み: （dotfiles を使う機だけ）`git -C ~/Workspace/Tools/dotfiles pull --ff-only` と Dock の Project・Task の 2 枠の再起動 → `core/assembly/update-sub.sh` を 1 回 → `core/assembly/check-drift.sh --forward-refs`（dotfiles を使わない機は `--dotfiles none` を足す）が該当行なし・exit 0（`--dotfiles none` のときの出力は stderr の「対象なし」1 行だけ）。

⚠️ `update-sub.sh` の失敗文面は原因を「配役表の `machine_role` が `sub` でない」と示しますが、実際の起点が「プロファイルが旧 schema で固定キーが `unknown` 扱いになっている」場合でも同じ文面になります（resolver 自身の `stderr` は捨てられます）。まず `profile_resolve.py resolve` を直接叩いて何が読めているかを確認してから、原因を判断してください。

#### dotfiles（部品）も一緒に導入する

```sh
core/assembly/install-main.sh --with-dotfiles   # または install-sub.sh --with-dotfiles
cd ~/Workspace/Tools/dotfiles && git pull --ff-only && ./install.sh   # 既存の dotfiles を更新
```

cmux Dock の「Project」／「Task」枠の詳細＝Vault の `Decisions/2026-09-15-cmux-dock-two-repo-split`。

#### 案件宣言の使い方（`dock/executor/cmux-task-declare.sh`）

「Task」枠は、**フォーカス中の cmux ワークスペース**に宣言された案件の Tasks 節を出す。宣言はワークスペースごとに 1 回＝`~/Workspace/Tools/takumi009-ai-env/dock/executor/cmux-task-declare.sh set <slug>`（使いたいときに本人が実行する。AI の作業では使わない）。宣言の鍵はワークスペースの UUID で、cmux は再起動を越えて UUID を保持する＝**cmux の再起動後も同じワークスペースでは宣言が生きている**ので、そこでは宣言し直さなくてよい。新しいワークスペース（新規に開いた・復元されなかった）は未宣言から始まるので、表示したいときに 1 回宣言する。他のサブコマンド＝`list`／`unset`／`prune`（週次メンテが `prune` を実行する）。

### 必読ノートとモード

会話の始まりと要約の後に、共通の必読5ノートと今のモードのノート（`Preferences/mode-solo.md`・`mode-lean.md`・`mode-team.md` のどれか1つ）の全文がリーダーへ渡ります。フックの出力は1つ1万字で切れるため、`settings.json` に `bootstrap-vault.sh --part K 8` を8回登録し、1回ごとに1つ分を返します。余った枠は何も出さず、ノートの不足や枠の不足は本文で知らせます。会話の再開では本文が残っているので渡しません。

プロジェクトリーダーとワーカーにも、同じように自分の役の分の全文が渡ります。プロジェクトリーダーは10ノート、ワーカーは `absolute-rules`・`core-worker`・自分の `worker-role-<職種>` です。一覧は `ai-brain/executor/must_read.py` の1か所だけに置きます。Claude のワーカーには `claude-exec.sh` が作るその回だけの設定でフックを入れ、Codex は `session-start-read.sh` を使います（`SessionStart`。会話の中で作るワーカーは `SubagentStart`）。起動の依頼文と職種定義には「全文がそろっているかを確かめ、欠けていれば読む」の1行を残します。Codex のフックの登録を足す・変えると、Codex で本人が承認するまでその登録は動きません。`hooks.json` の登録には1つずつ違う `statusMessage` を付け、これが `/hooks` の一覧に名前として出ます。Codex の公式の説明では、要約の後にフックがもう一度動くのはおおもとの会話だけなので、会話の中で作ったワーカーは自分で読み直します。

今の会話のモードを変えるときは `python3 team/executor/session_mode.py switch <solo|lean|team>` を実行します。その会話の分だけを記録し（`~/.claude/logs/session-mode/`）、切り替え先の決まりを表示します。新しい会話は、配役表の `team_mode` で始まります。

Claude Code では、発言のたびに `team/connect/claude-code/worklist-remind.sh` が、その会話の作業一覧（`~/.claude/logs/worklist/<会話の番号>.md`）の残りも AI に渡します。作業を1つ終えただけで全体の区切りと取り違えないようにするためです。`## 全部終わってから` の下に書いたこと（push など）は、上が全部終わってから本人に頼みます。全部終わった一覧は、次の発言のときに `done/` へ移り、次の作業は新しい一覧で始まります。`AIENV_WORKLIST_KEEP_DAYS`（既定30日）より古い一覧は消えます。

このリポジトリと `dotfiles` は実環境へ直接つながっているので、`install-main.sh` は両方に `pre-commit` フック（`core/connect/git/live-commit-guard.sh`）も入れます。AI は元のフォルダでは直接コミットできず、別の `git worktree` で直してから取り込みます。人のコミットには影響しません。

### 切り離したプロジェクトリーダー（段階1・メイン機）

`team/connect/codex/project-leader.py` が、既存の `codex-exec.sh --project-leader` を通じて案件ごとに一つの親を管理します。親には開始時のフックが必読10文書の全文を渡し、新規・再開とも欠けていれば読むための一覧を付け、職種本文は Preferences に残します。既存ワーカーの `--role`・3文書・ワーカー扱いは維持します。親の SessionStart は親向け参照を使い、窓口の起動時処理は走らせません。

目的・ゴールの決定→案件の `docs/work/output` と初期Projectsノート（Tasksは見出しだけ）、の後に親を登録します。cmuxの画面と案件宣言は要りません。具体的なコマンドと版1の列・キーは上の英語節「Detached project leaders」の例・表を参照してください。`--state-dir` は案件outputの非公開ディレクトリで受け、プログラムの保管庫を含む **すべてのgit保管庫の外** に置きます。実案件名・会話・報告はこの公開repoへ置きません。

- `init` は案件フォルダ・ノートを確認し、目的と発言参照、候補名・モデル・思考量・選択根拠を保存します。親の既定方針どおり `--sandbox danger-full-access` を明示し、作業場所外の状態記録とProjectsノートへ保存できるようにします。担当範囲は依頼文で指定し、cwdは対象worktreeに絞ります。`start` は `nohup` と別セッションで切り離して返り、初回依頼には一覧案の報告までという境界を付けます。
- `resume` は同じ会話・作業場所・モデル・思考量・sandboxを維持します。本人の承認と理由は依頼ファイルで同じ親へ渡します。実行中の親には追加投入せず、追加依頼を案件workへ保存して次の報告区切りで渡します。起動・再開・復旧のたび、マックリーダーが既存の使用率を照会して停止点と照合し、確認記録を `--usage-ref` で渡します。CLIはその記録の存在を確認し、枠の数値判定やモデルの選び直しは行いません。
- ターン冒頭に `overview` で全案件の判断待ち・終了・状態未確認を拾い、必要な案件の `status`・`collect` で詳しく確認します。`collect` は親のプロセス不在・`EXIT:0`・空でない最終報告・保存済みの要約を確認して回収します。通知だけでは回収せず、親の終了から子の停止を推測しません。
- 親は報告終了前に在席・離席を問わず `report` を実行します。要約を保存してから既存の口 `notify.send` へ📣を渡す処理を、このコマンドにまとめています。同じ報告で口を別途呼ばず、同じ実行での再保存も最初の通知試行を引き継ぎます。終了側は結果の記録だけを行います。通知失敗は `unknown` のまま残り、次のターンに判断待ちと報告を回収できます。口の成功は本人の閲覧確認ではなく、マックリーダーのターンも起動しません。
- 非0終了、またはプロセス不在で終了値が欠けた場合は状態未確認です。旧実行が止まり、枠を再確認した後だけ `recover` で同じ親を **一度だけ** 再開できます。新規制作を始めず、全担当の実行有無・停止位置・差分・書きかけを確認して記録を直す依頼を付けます。親の `recovery-complete` 明示記録と正常終了・報告が揃うまで通常再開はできません。復旧失敗は未確認を保って返し、再試行や常駐再起動は行いません。
- 任意の端末で `view --watch` を起動すると、登録前は準備中、起動後は最近の実行イベント・終了結果・最新報告を表示します。入力欄は作りません。画面を閉じても親は継続します。親は画面を持たず、cmuxを呼びません。表示間隔は `--interval` または `AIENV_LEADER_VIEW_INTERVAL`（既定5秒）、行数は `--lines` で変えられます。

担当表は `assignments.tsv`、版付きの状態履歴は `events.jsonl`、最終形は `latest.json` です。親が `assign/event --file <JSON>` で書き、子は読みます。実際の工程・範囲・成果・職種・担当と宛先・選択根拠を対応づけ、交代は新しい行に `replaces` と引き継ぎ参照を付け、過去の担当を消しません。状態は実行と仕事を分け、相談の相手・停止対象・確認・判断待ち・再開許可を参照と時刻付きで残します。異常時の古い子の状態は現在の確定状態として表示しません。

親は報告を終える前に `report --file <JSON>` で `summary/pending/reason/read_notes/written_notes`（要約・判断待ち配列・終了理由・読了文書配列・書いたノート配列）を保存します。記録は親の判断を残す口で、子を検査・停止する仕組みや新しい権限サービスではありません。全対象の停止と必要な承認・再検証、本人承認、必読の実際の読了はリーダーが根拠と照合します。

締め後も担当表・状態履歴と最終形・要約と終了結果を残し、案件ノートから参照します。生の依頼文・Codexイベントとエラーログ・診断ログを永久保存する意味ではありません。生ログを整理しても、`run.json` の保存会話から記録を読めます。成果末尾の「次の工程の体制」は対象範囲／次の工程／必要人数を表し、実担当とは分けます。締めで親が人数と相談の結論の要点を案件ノートへ移します。このCLIはVaultを書きません。実cmuxへの通知到達、実際の利用枠、親の異常終了時の子の実態、本人承認を含む受入確認はプロジェクトリーダーの実環境確認として残ります。

#### 全案件の一覧（段階4）

```bash
python3 "$LEADER" overview
python3 "$LEADER" overview --watch --interval 1
python3 "$LEADER" overview --all --details
python3 "$LEADER" overview --projects-dir "$PROJECTS_DIR" --declarations "$DECLARATIONS" --format json
```

`overview` に `--state-dir` は不要です。Projects直下の `*.md` のうち既存frontmatterに空でない `project` を持つ案件ノートと、版1の案件宣言の和集合を読み、paused/completed/closedや宣言解除後の案件も残します。`README.md`（大文字・小文字を問わず）と `project` のないメモは除外しますが、宣言があれば未接続の案件として残します。ノートの読取・解析に失敗した場合はメモと断定せず未確認として残します。同じ案件の複数画面は一行にまとめます。既定の読取先は既存Dockと同じ `$CMUX_NEXT_VAULT/Projects`（未指定は `$HOME/Data/obsidian/Projects`）と `$CMUX_TASK_STATE`（未指定は `$HOME/.config/cmux-task-watch/workspaces.json`）。案件ノートの既存 `## 正本の所在` に、他の正本リンクと併せて次の**いずれか一行だけ**を書きます。

```markdown
- 状態記録: 準備中 [state](<../../output/example-state/>)
- 状態記録: 三段 [state](<../../output/example-state/>)
- 状態記録: 従来経路
```

相対パスは例です。ローカル絶対パス・ノートのあるディレクトリからの相対パス・`~/` を使え、変数やコマンドは展開しません。立ち上げ時にマックリーダーが予定先と「準備中」を記し、登録後は親が実際の保存先を確かめ「三段」へ更新します。移動・締めの参照確認も親が行い、対応の変更をマックリーダーへ報告します。明示された準備中で保存先が未作成・空の場合だけ親未起動・0人です。有効な登録記録は古い準備中表記に優先します。参照なし・不正・複数は未接続、記録の欠落・案件不一致・別案件との保存先共用は未確認、明示の従来経路は内蔵ワーカー人数不明として区別します。一覧はノートや記録を修復しません。

既定のtextは1案件1行の表で、親と観測時点、現担当／実行中／累計、各人の状態、相談中の組、子の最終記録時点を示します。未接続・従来経路はそれぞれ件数とslug一覧の1行にまとめます。ノートのprojectとノート名が不一致で、`state_dir:null` かつノートを根拠とする `reference-mismatch` がある案件も「未確認（参照の不一致など）」の1行にまとめ、個別行・確認行に重ねません。状態記録へ接続後の破損・不一致や親の生存不明は個別に残します。省略時は省略件数と `--all` の案内を残します。`--all` で全案件を個別行にし、`--details` で各人・相談・停止・許可・Claude確認・親の保存報告・根拠を表の後に展開します。ノートの参照不一致は `--details` 単独でも個別行と詳細へ展開し、未接続・従来経路の詳細は `--all --details` で確認できます。通常は異常や判断待ちの案件に短い理由と確認先を1行だけ添えます。合計は「三段の確認済み人数」と「未確定の案件数」を分け、従来経路の人数を含めず、未確定の総数を確定値にしません。案件行は日本語を2桁として端末幅に収め、長い値は `…` で省略します。人数・未確認は省略しません。同日の時刻はヘッダーの日付・UTCを基準に短縮し、別日は日付も残します。省略前の値と日時は `--details`・JSONで確認できます。この2引数はtextの表示量だけを変えます。`--format json` は単発・継続とも一回につき版1のJSONオブジェクト一行（継続はNDJSON）です。`--watch` は即時表示し、各回で記録を読み直し、親のPIDと開始時刻・終了値・報告を観測してから指定秒待ちます。正の有限値の `--interval` を省略した継続表示だけ、台帳キー `team.workflow-settings` の `team/data/workflow.json` にある `overview_interval_seconds`（既定2）を使います。隔離試験では `AIENV_TEAM_WORKFLOW_CONFIG` を指定できます。必要な既定設定が不正なら終了1で、黙って補いません。単発・明示間隔ではその項目は不要です。案件別 `view` の間隔は従来どおりです。非TTYのtextに画面制御文字は出さず、Ctrl-Cは読取だけを終了130で終えます。

停止確認待ちは、連携が `recorded`、変更のphaseが `stopping`、`pending_targets` が空でない場合だけです。一部・全員の再開は詳細で「再開途中」「再開済み」とし、連携自体が未確認なら「状態未確認」とします。`confirmed` は現在有効な停止確認で、後のrunning・unknownの実行記録で失効します。`pending_targets` は再開済みの人も含むため、詳細では「有効な停止確認なし」と表示します。相談の終了だけでは停止確認は復活せず、明示の `stop-confirm` が必要です。JSONの意味は変えません。

親の観測と保存報告、交代済みを含む担当表、子の最終記録、論点ごとの最新相談と受領・結論・依存待ち、停止・許可・Claude確認、根拠と診断を返します。表示時点と親の観測時点はUTCの `Z`、子の記録時点は元の日時を保ちます。担当表・相談・停止・Claude返却の親会話の照合は、初回実行中の `thread.started`、保存済みrun、projectの順に一か所で解決します。開始時刻の保存・観測は `LC_ALL=C` で `ps` を呼び、旧日本語形式も日時の各成分で比較します。解釈できず一致しない記録は未確認とし、同じPIDでも開始時刻が違えば生存扱いにしません。親が未確認なら子の現在も未確認とし、元の記録は残します。親の正常終了から子の終了を推測しません。人数は現担当の起動済み・実行中・累計（同じ親会話と実宛先を重複除外）を区別し、`known` は確認済み分、`exact:null` は不明分ありです。合計の `unknown_projects` と、宣言破損時の `discovery_complete:false` も確認します。一案件の破損で他の読めた情報を捨てません。`project.json` が欠落・破損しても、読める相談・停止・確認履歴を現在未確認の最終記録として残します。Projects入口の失敗は `overview-source-error`、必要な間隔設定の失敗は `overview-settings-error` で終了1、引数不正は終了2です。

マックリーダーは判断待ち・相談の結論と次の一手・確認状態から必要な案件を選び、従来の `collect` で終了値と最終報告を回収します。一覧は承認・回収の代わりにはならず、モデル・全会話・cmuxへの問い合わせ、親子の起動・再開・復旧、通知・prune、state・宣言・Projects/Tasksへの書き込みを行いません。新しい常駐収集や別台帳は作りません。実受入と本番導入は親の確認として残ります。

### 案件内の内蔵ワーカー（段階2・メイン機）

`install-main.sh` は台帳から、機役割が `main`・team選択時だけ `$HOME/.codex/agents` フォルダごとを `team/rules/codex-agents` へのリンクにします。各 `.toml` を個別にリンクしないのは、Codex 0.166 が職種の起動時に定義を読み直し、職種ファイル自体がリンクだと拒否する（`agent type is currently not available`）ためです。リンクしたフォルダの中の実体ファイルは通常どおり読まれます。既存の実フォルダ `$HOME/.codex/agents` はインストール前に一度退避してください。サブ機への追加配布は行いません。9職種の定義は `name/description/developer_instructions` の3キーで、本文は必読の参照だけです。職務本文はPreferences、モデル・思考量は既存のローカル候補設定に残します。[公式の職種形式](https://learn.chatgpt.com/docs/agent-configuration/subagents#custom-agents)を使い、通常ファイルの退避は既存の管理リンクと共通です。新規配置・管理下のリンク切れは `CODEX AGENTS` と報告し、リンク切れは削除せず非0終了します。`--dry-run` は計画表示だけです。更新が実行中の会話へ即時反映したとは扱いません。

初回候補は親が向き・使用率・プランの枠の大きさから選びます。候補照会の `--format json` と、既存親CLIの `worker-prepare --state-dir "$STATE" --file "$PREPARE_REQUEST"` を使います（コマンド例・全項目表は上の英語節「Native project workers」）。候補JSONは `version:1,candidates,unresolved` を持ち、各候補は `role/candidate/route/model/effort/ok/h5/d7`、解決不能値・照会不能枠はnullです。候補なしの既存理由も保持します。省略時のTSV・設定の指定口は維持し、JSONも提示専用で終了0なので `unresolved` とstderrを確認します。

準備口は状態を書かず、子の起動・呼び戻しも実行しません。依頼と準備結果は案件workへ保存します。全モードで `request_ref/stop_remaining_percent/stop_ref` が必須です。参照は存在する非空ファイルを渡し、停止点は承認済みTasksから供給します。CLIには別の既定値を置きません。依頼本文には背景・目的・向き・範囲・受入条件・成果と報告の保存先・禁止事項を含めます。

- `new` は未使用の `id` と `role/candidate/stage/scope/artifact` を指定します。配置済みの参照だけの職種定義と、具体的なCodexモデル・思考量が必要です。起動引数の文字列を実行したり、既定の職種・モデルで代用したりしません。
- `resume` は現担当の `assignment` だけを指定し、保存した職種・候補・モデル・思考量・宛先を使います。現在の定義で同じ指定を確認できなければ保留です。実行中は重ねて再開せず、最新の明示記録がendedの場合だけ準備します。一覧に不在でも宛先は捨てません。
- `replace` は現担当の `assignment`、未使用の `id`、新しい `candidate`、理由 `quota-exhausted/resume-unavailable`、`old_execution_ref/handoff_ref` を渡します。旧職種・工程・範囲・成果を継承し、旧実行終了が必須です。親が理由と終了の根拠を確認し、締め後も残る引き継ぎに成果・担当表・有効な判断と理由・結論・未決・停止位置・次の一手を含めます。

会話が長くなっても内蔵の要約で同じワーカーを継続します。新しい `replace` 依頼・`worker-unavailable` 記録では `context-limit` を拒否しますが、その理由が残る過去の記録は読み取れ、同じワーカーを再開できます。

初回・交代の職種定義は、`project.json` に保存された `cwd` 配下の `.codex/agents/<role>.toml` を先に探し、そのファイルがなければ `~/.codex/agents/<role>.toml` を使います。どちらにも同じ参照だけの検証を適用し、案件側の定義が不正なら拒否します。採用したファイルをreadyの `role_definition_source` に記録します（職種ファイルを再読込しないresumeではnull）。候補照会の `--agents-dir` は従来どおりClaudeの定義用で、この探索には使いません。

readyの結果は担当表用の `assignment`、今回照会した `usage`、設定の参照 `selection_sources`、内蔵操作用の `operation/target/agent_type/model/reasoning_effort/fork_turns/phase/message` を返します。初回・交代は `spawn`・会話非継承、再開は同じtargetへの `followup` です。親は内蔵の `spawn_agent` へ職種・選択値・非継承を明示し、実際に返ったworker/addressを `assign` で追記します。呼び戻しは `followup_task` で、行を増やしません。単なる `send_message` で終了済みの相手が再開したとは扱いません。これらはセッション内の道具であり、子用のシェルラッパーは増やしません。

最初の `read-confirmation` は必読3本の全文がそろったこと・職種・やらないことの受け取り確認だけを求め、制作を始めさせません。親が原文を保存して `worker-ready` を記録した後、resumeの準備を経て同じ宛先へ `task` を渡します。確認不足は実行終了を記録して同じ子へ不足を返します。履歴に読了確認がない再開、または `confirm_reading:true` は確認だけを繰り返します。停止中・親の再開許可待ちも引き継ぎます。実読了は親が照合し、文書名だけで証明済みにはしません。子の稼働中は内蔵通知を待ち、親だけ終了する前に対象の実行終了を確認します。

準備の終了値はready＝0、保留＝3（`reason/usage`、未取得ならusageはnull）、入力・参照・記録の不正＝1（stderrに `project-leader: CODE: 理由`）、引数の誤り＝2です。保留理由は `already-running/execution-unconfirmed/resume-unavailable/quota-exhausted/usage-unavailable/stop-point`。利用枠は枠切れ→照会不能→5h停止点以下の順に判定します。正常かつ新鮮な使用率JSONで省略された窓は適用外として、候補JSONの各候補と準備結果の `usage` に `not_applicable_windows`（`five_hour` / `seven_day`）を記録し、枠切れ・停止点の判定から除きます。適用外の残量はnullのままで、仮の100%は入れません。5hが適用外でも週次に残量があれば準備でき、週次0なら `quota-exhausted` です。未取得・取得失敗・古いデータは適用外とせず、従来どおり `usage-unavailable` にします。候補のTSV表示はどちらも従来の `-` を維持します。停止点到達だけで交代せず、契約全体の枠切れなら新個体も待ちます。

記録の版・ファイル名・担当表の列は維持します。段階2の `selection_ref` は状態ディレクトリのeventsを指し、その担当の最初の `worker-started` に初回選択を残します。既存のイベント必須項目に `assignment` を加え、次を記録します。

| イベント | 実行／仕事・追加項目 |
|---|---|
| `worker-started` | running／parent-wait または working。`prepare_ref`・操作結果のref・準備結果から写す `selection:{candidate,model,effort,usage,selection_sources}`。usage（checked_atを含む）と設定参照も準備結果との一致を検査。再開ごとの枠確認を履歴へ残す |
| `worker-ready` | ended／parent-wait。職種一致・必読3本の文書名 `read_notes`・非空の `prohibitions`。refは確認の原文 |
| `worker-finished` | ended／parent-wait。`report_ref/artifact_refs/prepare_ref`。親が内蔵の最終応答を指定先へ全文保存し、担当表と実成果を突合して記録。成果なしは空配列。既存の別結果を上書きせず新しい保存先を指定 |
| `worker-done` | ended／done。検証・必要な確認・親の了承の `handoff_ref` |
| `worker-slot-wait` | endedまたはunknown／slot-wait。`queue_class:consultation/production`・正の整数 `queue_order`・待ち先id配列 `blocked_by`。宛先未取得なら `worker:parent,assignment:null,execution:running,work:slot-wait` と未使用の `planned_id/request_ref`。架空の担当行を作らない |
| `worker-unavailable` | endedまたはunknown／parent-wait・unrecoverable・unconfirmed。交代理由2種か `stop-point/usage-unavailable/operation-failed` と根拠ref。unknownのまま交代しない |

親が相談を制作より先の待ち順に記録し、製品上限は増やしません。枠待ちは予約や起動成功ではなく、再試行前も準備口で利用枠を確認します。交代だけ新しい個体・宛先・行に `replaces/handoff_ref` を付け、旧作成者を保持します。操作に成功して記録だけ失敗した場合は、既知の宛先の記録を復旧し、新しい子を作り直しません。

`status/collect` は追加項目を保持し、親reportの任意の `worker_refs`（担当行id配列）も返します。未回収・読了不足・判断待ちは親のpendingへ残します。実行終了と成果の了承は別で、親の回収条件は段階1のままです。`bash tests/test-project-workers-acceptance.sh` が隔離した受入試験です。内蔵経路への値の到達・保持、実読了と禁止事項の遵守、親再開後の復帰、枠解放・障害復元は、親が案件workの小さな試し案件で確認する範囲として残ります。

### 直接相談・停止・追加確認（段階3）

既存の `event/report/status/collect/worker-prepare` を使います。記録を書くのは親だけです。子は実行中の相手へ内蔵 `send_message`、終了済みの同じ相手へ準備済みの `followup_task` を使います。停止合図は即座に送り、その結果を記録します。送信・受領・停止・再開許可は別です。担当範囲の意味は受信者が判断し、CLIは同じ親の担当表idとworkerの実在だけを照合します。配送サービスは増やしません。

共通上限は `team/data/workflow.json` の `consultation_round_limit` 一か所です。台帳キー `team.workflow-settings` で参照し、隔離試験は `AIENV_TEAM_WORKFLOW_CONFIG` でパスを差し替えます。値の変更は要件の変更判断を経ます。設定不明なら `coordination.status:unconfirmed`・理由 `settings-unreadable`・上限nullとし、既定値へ戻しません。緊急の停止・結果保存は妨げません。台帳のdata層の鍵は読取可能性、それ以外の実行部品の鍵は従来どおり実行可能性を確認します。

版1・担当表の列・イベントの既存必須項目 `actor:parent/event/worker/execution/work/ref` は維持します。追加形式の子イベントに `assignment`、親イベントに `worker:parent,assignment:null` を付けます。targetsとparticipantsは担当表idです。refは保存済み根拠を指し、新しい入力時に存在を確かめます。構造のない古い相談・停止も読めますが、段階3の証拠へ補完しません。

| イベント | 追加項目 |
|---|---|
| `consult` | `assignment/peer/topic/subject/scope_ref/participants/phase/exchanges/receipt/dependencies/outcome/next_action`。peerはworker、phaseは `open/waiting/parent-wait/user-wait/concluded` |
| `decision` | topicまたはchangeと `classification/disposition/reason/decider/decision_ref/diff_refs/next_action`。分類は `detail/requirements-scope/purpose-policy/unresolved`、扱いは `effective/withdrawn/held` |
| `stop-request` | `assignment/change/topic/owner/targets/scope_ref/reason/sent_refs:[{assignment,ref}]`。対象追加は全一覧を追記 |
| `stop-received` | `assignment/change/targets:[本人]/received_ref`。送信とは別の受領証拠 |
| `stop-confirm` | `assignment/change/targets:[本人]/position/touched_refs/incomplete/execution_ref`。ended・stopped・書きかけなし・実行結果が揃って停止確定 |
| `resume-permitted` | `change/targets/premises_ref/scope_ref/decision_ref/recheck_ref`。最初に全対象の停止を確認。一部の許可・再開後も残る停止対象へ許可でき、許可ごとに別のref |
| `work-resumed` | `assignment/change/targets:[本人]/permission_ref/position`、running・working。同じchangeと対象の許可に対応 |
| `quality-review` | 下記の追加確認の要否・結果。親のworkはparent-waitまたはuser-wait |

consultはその時点の論点全体を保存します。表示名・宛先訂正・交代でもtopicは変えません。exchangesは `{proposal_id,reply_id,proposal_summary,reply_summary}` の順序つき配列で、過去の組を保ち、同じ内容のある返答を二重に数えません。対案を兼ねるreplyを次のproposalにできます。受領・訂正・再送・依存先待ちだけの通知は往復へ入れません。receiptはnullまたは `{assignment,kind,ref}`（kindは `answering/redirect/dependency-wait`）、dependenciesは待ち先topic配列です。outcomeはnullまたは `{classification,conclusion,reason,disposition,decision_ref,diff_refs,next_action}`。detailのdecision_refはnullでよく、要約には原文整理後も残る内容・理由を書きます。上限で不一致なら次の往復前に親へ上げます。CLIは文章の意味を判定せず明示記録を数え、実際に上限超過が起きた事実も `over_limit:true` として残します。

status/collectは `coordination:{status,reason,settings,topics,changes,reviews}` を追加します。論点に `rounds/limit/over_limit/recorded_at`、変更に `sent/received/confirmed/pending_targets/permissions/resumed/all_stopped` と `stopping/stopped/resuming/resumed` のphaseを返します。permissionsは `targets/ref/premises_ref/scope_ref` を保持します。workerの最新イベントが変わっても、履歴から未決論点・停止を保持します。親の異常時はunconfirmedとして最終記録を示し、現在の停止や許可を推定しません。履歴不明は `record-error` です。既存viewに論点の往復・判断待ち・停止待ちを短く表示し、読み取りで状態は変えません。

準備依頼に `purpose:work`（省略時）または `consultation` を足せます。結果のcoordinationはstatus・関係するtopic/changeのid・waiting_for_permissionです。未許可の停止対象へのworkは終了3・`resume-not-permitted`、連携の根拠を確認できない依存は `coordination-unconfirmed` で保留します（枠照会前ならusageはnull）。変更側も全対象の停止確認までは波及変更を待ちます。相談は同じ宛先・モデル・思考量で毎回枠を確認し、読了済みならphase:consultation、worker-startedはrunning・consultingを認めます。停止中の依頼文には「停止中・親の再開許可待ち。確認・議論・停止位置の報告だけ。制作・修正を始めない」を明記します。読了未確認なら確認が先です。相談終了・合意・全停止は再開許可ではありません。別changeの未許可停止は残り、前提が変わる再停止は新しいchangeで扱います。

追加Claude確認は、親reportの `claude_review:{review,required,triggers,scope_ref,basis_ref,request_ref,reason}` と同内容のquality-reviewに残します。triggersは `irreversible-design/release/uncertain`。戻すのが大変な設計・技術選定、公開push・実環境導入・本人最終確認の直前、または該当するか迷う場合です。必要かつ未回収ならpendingにも残します。required:falseならrequest_refはnullでよく、不要の理由を書きます。状態は `not-required/requested/received/adopted/rejected/held`。receivedは回収済み・採否未裁定で、adopted/rejectedには同じ結果項目のreceived照合記録とdecision_refが必要です。heldには理由・次の一手を残します。成果と親報告の両方に「作成とは別のCodexワーカーによる同系統の検証」と明記します。

起動はマックリーダーが既存verifier候補・枠確認を経て、既存の入口で行います。

```text
team/connect/claude-code/claude-exec.sh --role verifier --prompt-file REQUEST --out WRAPPER_JSON --task-id REVIEW_ID --model-def CANDIDATE
python3 team/connect/codex/project-leader.py resume --state-dir STATE --prompt-file RETURN --usage-ref USAGE
```

REQUESTに通読・指摘のみ、成果物変更・テスト実行なしと指定し、指摘一覧の保存先を未使用のWRAPPER_JSONとは別にします。stdoutは `SESSION_ID/OUT/REASON/EXIT` の4行、最終応答はWRAPPER_JSONのresultです。場所だけの応答で全文を得た扱いにせず、指定一覧を回収します。RETURNは案件workのJSONで `version:1,review,parent_thread,scope_ref,basis_ref,wrapper_exit,wrapper_reason,wrapper_out_ref,verifier_report_ref` を持ちます。結果欠落ならverifier_report_refはnullで保留です。wrapper_reasonにはラッパーのREASON値（`"-"` を含む）をそのまま渡します。省略・null・空文字列も理由なしとして受け付け、イベント検証の共通処理で保存時とRETURN・受領記録の照合時に `"-"` へ揃えます。呼び出し側の変換は不要です。受領には引き続き終了0と両方の結果ファイルが必要です。親が同じ会話・確認id・対象版を突合し、返却項目をquality-reviewへ記録してから採否を裁定します。非0終了・応答や一覧の欠落を回収済み・合格にしません。CodexからClaudeは起動しません。見積りの承認、検証と実走の分離、締めの2ゲート・本人最終確認は維持します。実際の内蔵送達・受領と編集順・Claude結果回収は、案件workの試し案件での確認が残ります。

### Vault バックアップの運用

`ai-brain/executor/backup-vault.sh` は `$HOME/Data/obsidian` を対象に、変更があれば `git add -A && git commit`（メッセージ: `backup: YYYY-MM-DD HH:MM`）し、remote `origin` が設定済みの場合のみ push します（未設定なら commit までで警告を出して終了）。詳細＝スクリプト冒頭のコメント。

### 再発の振り返り

版の振り返り⑤では `python3 ai-brain/executor/vault_inventory.py --recurrence --start 2026-11-01 --end 2026-11-30 --timezone Asia/Tokyo` を実行します（機械向けは `--json`）。期間の両端を含み、`--timezone` を省くとこの機のローカル日付を使います。Vault は `VAULT`、提示記録は `--recall-log` で変更できます（既定は想起と共通の設定）。このモードは読み取り専用で結果を標準出力へ返します。教訓の全発生から初回を除いた後で期間を絞り、再発当日にその教訓を提示したかを照合します。提示記録の対象期間を併記し、記録なしを正常稼働の証拠にはしません。通常の棚卸しでは教訓・判断の形の欠けを報告し、再発集計は自動実行しません。形の欠けはレポート §12 と JSON の `recall_format` にだけ出し、ヘルスの要確認件数には含めません。S5 の埋め戻しの締めでは、§12 の「欠け0件」を確認します。

### 週次メンテナンスランナー（メイン専用機能）

`ai-brain/executor/maintenance.sh` は単一の週次ランナーです（毎週月曜06:00・`ai-brain/assembly/install-maintenance.sh` が設置。詳細＝スクリプト冒頭のコメント）。

**状態記録の契約（schema 2）** — `~/.claude/logs/maintenance/last-run.json` が週次ランナーの実行結果の正本で、判定機（`ai-brain/executor/health_judge.py`＝SessionStart フックと Dock が呼ぶ）が読みます。`started_at`／`last_success_at`／`last_result`／`last_result_summary` も記録します。昇格候補の集計は終了し、過去のログ・状態キーは残したまま現在の表示から除外します。

- `run` — **直近の開始**とその終わり方。開始時に無条件で書き（`status: running`・`started_at` と同時）、**終わり方 6 経路すべてでランナー自身の内容で丸ごと書き直します**: 完了記録に到達する 4 経路（完走／Phase 0 直前スナップショット失敗／Vault 書込ロック取得失敗／実行ディレクトリ作成失敗）→ `status: completed`、busy-skip の 2 経路（Phase 0 backup が busy → `skipped`＋`skip_reason: busy:backup0`、Vault 書込ロックが busy → `skipped`＋`busy:lock`）。フィールド＝`run_id`（`<日付>/<HHMMSS-pid>`）・`run_dir`・`started_at`・`trigger`（`scheduled`／`manual`）・`status`・`stale_after_seconds`（`MAINTENANCE_STALE_LOCK_SECONDS` の写し。読み手はこの値で「実行中」と「中断」を分ける）・`skip_reason`・`finished_at`。`running` のまま `stale_after_seconds` を過ぎた記録＝完了記録に到達せずランナーが止まった（中断）。
- `completed` — **直近の完了記録**（完了記録に到達する 4 経路だけが書く。busy-skip は前回のまま残す）。`fully_ok` は完全正常終了のときだけ true。`steps[]` は**異常工程 1 つにつき 1 要素**（正常な工程は書かない）＝`id`（`phase0-dir`／`phase0-lock`／`phase0-backup`／`phase0-export`／`phase1-drift`／`phase1-inventory`／`phase3-summary`／`phase3-backup`／`phase3-record`）・`name`・`result`（`fail`／`warn`。子の失敗をランナーが警告として継続し完走しても `fail`。`warn` は drift 検知だけ）・`reason`（逐語・切り詰めない・制御文字は空白へ正規化）・`actor`（`AI`／`本人`＝ランナーの固定表。drift 検知は `本人`、他は `AI`、表に無い id は `本人`）・`log_ref`（その工程のログ＝`run_dir` 配下）。`info[]`＝工程ではない参考情報（`config.toml` の未知キー・宣言掃除の未実施）。
- `success_streak` — 完全正常終了の連続回数（異常な完了で 0 に戻る）。
- `ack` — リーダー AI の対処済み申告（後述）。次の完全正常終了でランナーが削除し、再失敗なら残す（`ack.run_id != completed.run_id` を判定機が「申告後に再失敗」と読む）。

**手動起動（`ai-brain/executor/maintenance-kick.sh`）** — launchd 経由（`launchctl kickstart`・`-k` は付けない）で週次ランナーを起動するので、定期実行と同じ実行体・同じ環境（plist の `HOME`／`PATH`／`USER`）・同じ記録先を通ります。起動前に印ファイルを置き、記録には `trigger: manual` と載ります（`launchctl kickstart` を直接叩いた起動は `scheduled` と記録される＝監査用の既知の限界）。LaunchAgent が未ロード（`KICK_REFUSED:not_loaded`・終了 2）、Vault 書込ロック保持中または `run.status` が `running` で `stale_after_seconds` 未満（`KICK_REFUSED:busy`・終了 3）、印ファイルを作れない（終了 4）のときは起動しません。kickstart 失敗＝`KICK_FAILED`（5）、30 秒以内に新しい `run.run_id` が現れない＝`KICK_TIMEOUT`（6・この場合も印ファイルを消します＝この後に遅れて開始した run は `manual` ではなく `scheduled` として記録されうる）。成功時は `RUN_ID:<id>` と `STATE_FILE:<path>` を印字し、`--wait` を付けると `run.status != running` まで待って `STATUS:<completed|skipped>` と `FULLY_OK:<true|false>`（`skipped` なら `SKIP_REASON:<busy:…>`＝失敗ではなく再実行の対象。数分後に再実行）を印字します。完了記録が現れなければ `KICK_WAIT_TIMEOUT`（7）。


**対処済み申告（`health_judge.py ack`）** — リーダー AI が「対処した・次回の本番実行で判定する」を `last-run.json` の `ack` に残します:

```
python3 ~/Workspace/Tools/takumi009-ai-env/ai-brain/executor/health_judge.py ack \
  --last-run <path> --note "<対処内容 1 行>" \
  [--session-id <sid>] [--observation <session-observation.json>]
```

`--session-id` は任意。省略時は観測記録（`${HEALTH_OBSERVATION_FILE:-$HOME/.claude/logs/health/session-observation.json}`＝SessionStart フックが書く）の `session_id`＝今回のリーダーセッションを読みます（`CLAUDE_CODE_SESSION_ID` という環境変数は存在しません）。観測記録も読めなければ `session_id: null` で書きます（申告は成立させる・sid は監査用）。書く内容＝`{"at", "note", "session_id", "run_id"}`（`run_id`＝そのときの `completed.run_id`）を原子的に。**受理条件（すべて満たすときだけ書く）**＝記録が解析できる ∧ `completed` がある ∧ `completed.fully_ok == false` かつ `steps` が 1 件以上 ∧ 実行中でない（`run.status == running` かつ経過 < `stale_after_seconds` ではない）∧ Vault 書込ロック保持中でない。申告対象は `completed.steps` の項目だけ（未起動・中断・破損・旧形式・棚卸し・読込・想起は申告を持たない＝各源の OK 条件は次回の本番実行・次セッションで自動的に判定される）。拒否時は固定文 `ACK_REFUSED:<running|locked|broken|no_completed|nothing_to_ack>` を 1 行出して非 0 で終わり、ファイルには触れません。申告は段階を変えません（OK は本番経路の実行結果だけが作る。失効＝次の完全正常終了で削除・再失敗なら残置）。

### 使用率の見える化（usage_snapshot.py）

**手動で見る口**: `python3 usage/executor/usage_snapshot.py` を実行すると同じ3行がその場で表示されます（`--json` を付けると機械可読の1行JSONになります）。詳細＝`usage/executor/usage_snapshot.py` の docstring。Claude の枠がまだ始まっていない間は `残100%（未開始）`、リセット時刻を過ぎても新しい値が取れていない間は `残100%（リセット済・推定）` と出ます（推定は人が読む行だけ。`--json` はキャッシュの値のまま）。

各枠名にこの機の月額プランを添えるには、`~/.config/takumi009-ai-env/usage-plans.json` を手元に作ります（パスは `AIENV_USAGE_PLANS_FILE` で上書き可）。

```json
{"claude-subscription": "", "codex-subscription": ""}
```

空文字を、この機のアカウントの月額表示に置き換えてください。キーは枠の `pool_ref` です。人向け出力と発言時のブロックに `Claude枠（月額表示）:` の形で添わり、`--json` は変わりません。未設定・読めないファイル・不正なJSON・不正な表示文字列は無視します。空白だけの値は不可です。表示文字列は改行・制御文字・全角空白を含まない1行にしてください。前後の空白を削った後で80文字以内です。実値はrepoに入れず、サブ機ではその機のアカウントに合わせます。`install-main.sh` はこのファイルもプランの実値も作りません。

### 使用率取得器（usage/executor/usage-fetch.sh／usage/assembly/install-usage-fetch.sh）

導入は `usage/assembly/install-usage-fetch.sh`（`install-backup.sh` と同型の素の bootstrap+enable インストーラ。`--dry-run` は現在の状態を表示するだけ）。詳細＝`usage/executor/usage-fetch.sh`・`usage/assembly/install-usage-fetch.sh` 冒頭のコメント。

### ズレの検知（check-drift.sh）

```sh
core/assembly/check-drift.sh
```

以下5点を検査し、一覧表示します（**検知しても exit 1 にはしません**＝手動確認用のレポートツール）: ① symlink と生成物 `~/.claude/settings.json`、② 生成物 `~/.codex/config.toml`、③ 未commitの変更、④ `ai-brain/data/vault-public/Preferences` の差分（informational）、⑤ private repo の remote が **private** のままか。① と ② は台帳の配置一覧（選択の機能）を使います（② は一覧に Codex 設定があるときだけ）。詳細＝スクリプト冒頭のコメント。

メイン機では、`team/rules/codex-agents/*.toml` の各職種にローカル実体プロファイルの `external-cli` 候補があるかも点検し、欠けていれば職種名だけを報告します。プロファイル未解決・職種 unknown は既存のプロファイル点検に従います。

終了コードを持つモードが 2 つあります:

- `core/assembly/check-drift.sh --managed-symlinks-only` — 配置の健全性検査: 配置一覧（`ledger-tool.sh placement`）の全項目が置かれ、`~/.claude/settings.json` に登録された全フックの命令が実在して実行可能か。0＝健全・1＝欠け・誤り（`update-sub.sh` も使う）。
- `core/assembly/check-drift.sh --forward-refs [--dotfiles <パス|none>]` — 撤去の前提検査（読むだけ）: `core/data/moves.tsv` の印 `撤去` の旧パスを 5 か所（`~/.claude`・`~/.codex` 配下の symlink のリンク先・`~/.claude/settings.json`・`~/Library/LaunchAgents/*.plist`・dotfiles の checkout の追跡ファイル・Vault の `Preferences`）から探し、1 件 1 行 `<種類><TAB><場所><TAB><旧パス>` で出します。0＝該当なし・1＝あり。dotfiles の checkout は `--dotfiles`（優先）→ `DOTFILES_DIR`（既定 `~/Workspace/Tools/dotfiles`）。`--dotfiles none`＝この機では使わない（stderr に「対象なし」を 1 行出して飛ばす＝該当が無ければ exit 0）。checkout・Vault（`VAULT`）が無い・読めないときは exit 2。起動時にパスを読んだ実行中のプロセス（Dock の 2 枠）は見えません＝上の手順の再起動で担保します。

### 復元 Runbook（災害復旧・メインの移転）

> 実際に隔離環境で復旧ドリルを実施し、この手順で復元できることを実測済み（2026-07-08）。

#### メイン Mac が壊れたとき（災害復旧）

新しい Mac で上から順に実行する:

```sh
# 1. 前提ツール（Homebrew 導入後）
brew install gh && gh auth login          # GitHub 認証（以降の private clone に必要）

# 2. Vault（外部脳＝記憶）の復元
git clone <Vaultバックアップrepo(private)のURL> ~/Data/obsidian

# 3. 基本パッケージ＋私的パッチ
git clone <このリポジトリのURL> ~/Workspace/Tools/takumi009-ai-env
git clone <私的パッチrepo(private)のURL> ~/Workspace/Tools/takumi009-ai-env-private
cd ~/Workspace/Tools/takumi009-ai-env && brew bundle
~/Workspace/Tools/takumi009-ai-env-private/install-private.sh   # docs/・ngwords を張り戻す

# 4. 環境の再構築
mkdir -p ~/.config/takumi009-ai-env
cp team/data/profile.md.sample ~/.config/takumi009-ai-env/profile.md    # ローカル設定はバックアップ対象外のため作り直す
cp team/data/models.conf.sample ~/.config/takumi009-ai-env/models.conf  # （machine_role・モデル定義を旧機と同じ値へ戻す）
core/assembly/install-main.sh --with-dotfiles   # symlink 化＋dotfiles
ai-brain/assembly/install-backup.sh             # 定期バックアップ再開
ai-brain/assembly/install-maintenance.sh        # 週次メンテナンスランナー再開
usage/assembly/install-usage-fetch.sh --dry-run  # 使用率取得の再開: まず状態だけ確認
usage/assembly/install-usage-fetch.sh            # 使用率取得を再開

# 5. 各アプリのログイン（手動）: Claude Code / Codex / その他
```

- 復元される範囲＝**push 済みの状態まで**（未 commit の作業は失われる）
- バックアップの最大遅延は Mac のスリープに依存する

#### メインの移転（新しい Mac に計画的に乗り換えるとき）

1. 旧メインで最後の同期: `ai-brain/executor/backup-vault.sh` → `ai-brain/executor/export-public-vault.sh` → 未 push が無いことを `core/assembly/check-drift.sh` で確認
2. 新 Mac で上記「災害復旧」手順を実行
3. 旧メインの LaunchAgent を停止（`launchctl bootout gui/$(id -u)/com.takumi009.<label>`）— **メインは常に1台**（編集権限・push 地点の一意性を守る）

### 同じ画面で要約して続ける

Claude Code・Codexの内蔵の自動要約を使い、同じ画面で続けます。開始の目安は役で分け、マックリーダーは700kトークン（`CLAUDE_CODE_AUTO_COMPACT_WINDOW`）、プロジェクトリーダーとワーカーは500kトークン（`AIENV_WORKER_COMPACT_WINDOW`）です。どちらも `core/assembly/settings.json` に置きます。Claude のワーカーには `claude-exec.sh` がワーカー用の値を渡し、Codex は常にワーカー用の値を使います。Claude の会話の中で作る組み込みのサブエージェントは、その会話の値を引き継ぎます（配役表の職種は必ず `claude-exec.sh` から起動します）。Codex は、この値とモデルの窓の9割の小さい方で要約を始めます。既存の警告はマックリーダーの値から `CTX_REWARN_STEP`（初期50k）を引いた650kで記録を促します。警告が要約に先行する保証はないため、工程の節目と、未記録情報がある状態で大きな処理へ進む前にも、案件ノートへ進捗・次の作業・留意事項と検討経緯への参照を残します。リーダーは長さ・工程終了・休憩を理由に新セッションを作らず、放置時の自動要約はツールの既定に任せます。新セッションを始めるのは本人だけとし、旧リーダーと子の作業が止まったことを確認します。

開始値を変える場合は正本を変更し、本人が既存の `core/assembly/install-main.sh` を実行します。整数と再警告幅の検査後、Claudeの環境変数とCodexの `model_auto_compact_token_limit` を生成し、この機のCodexフックの有効・無効と信頼状態を保持します。不正・読み取り失敗なら該当設定を置換せず失敗し、変更フックの信頼確認はCodexの正規の確認に委ねます。`core/assembly/check-drift.sh` もこの値から比較します。本人が開く試し用の画面で両生成物と実効動作を確認してください。モデルの窓や優先設定の制約があるため、生成済みだけで値が有効とは扱いません。片方だけの反映なら、両方を整えるか変更直前の設定へ戻します。要約後は起動規則の全文注入を確かめ、不足分を読んでから案件ノートと案件のファイルから続けます。

### テスト

```sh
bash tests/run-all.sh
```

`tests/test-*.sh` の全スイートを続けて実行し、失敗があれば最後に非 0 で終わります。いずれも実 Vault・実 GitHub・実 `~/.claude`・実 `~/.codex` に依存せず、使い捨てのfixtureディレクトリ上で完結します（`rg`・`gitleaks` が必要。`brew bundle` 済みなら揃っています）。この一括実行には台帳の検査（`tests/test-ledger.sh`＝`core/assembly/ledger-tool.sh check` が行う）も含まれます＝全部品・全スイートが台帳にちょうど1行持つこと、鍵の照会以外で機能をまたぐ参照が無いこと、移動表に転送の印が残らず・撤去の印の旧パスに追跡ファイルが無く・repo 内を指す追跡 symlink が無いこと、`install-main.sh` が登録する全フック・LaunchAgent の起動対象が実在すること。

### ライセンス

[MIT](LICENSE)
