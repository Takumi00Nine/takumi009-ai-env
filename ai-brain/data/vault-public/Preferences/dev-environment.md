---
date: 2026-12-26
updated: 2026-12-26
tags: [preference, environment, python, runtime, mcp, dotfiles]
project: meta
related:
  - "[[Decisions/2026-12-26-small-rules-merge]]"
  - "[[Knowledge/venv-breaks-on-folder-rename]]"
  - "[[Decisions/2026-11-01-rule-relaxation]]"
  - "[[Knowledge/codex-mcp]]"
  - "[[Knowledge/dotfiles]]"
  - "[[Preferences/file-placement]]"
aliases:
  - "jenv"
  - "rbenv"
  - "goenv"
  - "anyenv経由"
  - "venv未有効ブロック"
  - "グローバルpip禁止"
  - "Python"
  - "npx禁止"
  - "node直接起動"
  - "MCPサーバー"
  - "dotfilesに追加"
  - "dotfilesへ追加"
---
# 開発環境の入れ方

言語・仮想環境・MCP サーバー・設定ファイルを入れるときの決まり。

## 言語ランタイムは anyenv で管理する
**新しい言語ランタイム（Java など）を入れるときは、必ず anyenv 経由でその言語のバージョン管理ツール（*env）を入れてから、それを使ってランタイムを導入する。システムや brew でランタイムを直接入れない。**

- 現状の管理：anyenv 配下に **pyenv（Python）** と **nodenv（Node）** がある（`~/.anyenv/envs/`）。Python/Node はこの仕組みで管理済み。
- 新言語を追加する手順（例）：
  1. `anyenv install <言語env>` で管理ツールを入れる
     - Java → `jenv`、Ruby → `rbenv`、Go → `goenv`、PHP → `phpenv` など
  2. シェルを再読み込み（`exec $SHELL -l` 等）
  3. その *env を使ってバージョンを入れる（例：`jenv add ...` / `rbenv install <ver>` / `goenv install <ver>`）
  4. プロジェクト/グローバルで使うバージョンを `*env local|global <ver>` で設定
- **やらないこと：** `brew install openjdk` や `brew install go` 等で**ランタイム本体を直接**入れる、システムにグローバル導入する、といった anyenv を経由しない入れ方。

**Why:** バージョン切り替え・プロジェクトごとの固定・再現性を anyenv に一元化したい。直接入れると管理が分散し、バージョン衝突や環境破壊の原因になる。Python の venv 方針と同じ「隔離して再現性を保つ」思想。

**How to apply:** 言語ランタイムを足す要望が来たら、まず「anyenv にその言語の *env はあるか」を確認 → 無ければ `anyenv install <env>` → その *env でバージョン導入、の順で進める。anyenv 自体や *env のインストール手順は実施前にユーザーへ確認してもよい。

## Python の仮想環境
標準ライブラリだけで行う一回の読み取り・集計は venv 不要。パッケージを導入するときや外部依存がある作業は venv を使う。グローバル環境へ直接 `pip install` しない。

- venv が必要な作業では、まず `python -m venv .venv` で作成し、`source .venv/bin/activate` してから作業する。
- **`uv venv` は pip を含まない**（2026-10-10 実測・uv 0.13.0）＝pip が要るときは `uv venv --seed` で作るか、`uv pip install --python <venv>/bin/python <pkg>` で venv を直接指定して入れる。
- 依存パッケージは **venv を有効化した状態で** `pip install`（または `pip install -r requirements.txt`）する。**システム/グローバルの pip に直接入れない。**
- venv が必要なスクリプトは、その venv の Python（`.venv/bin/python` など）で実行する。
- `.venv/` は `.gitignore` に入れてコミットしない。

**Why:** グローバルに直接入れると、プロジェクト間で依存が衝突したり、システムPythonを汚染して壊す原因になる。仮想環境ごとに隔離すれば再現性・安全性が保てる。

**How to apply:** 標準ライブラリだけの一回の読み取り・集計かを先に見る。それ以外は venv を用意して実行する。requirements.txt があるものは venv 内で `pip install -r`。フォルダ名変更で venv が壊れる点は [[Knowledge/venv-breaks-on-folder-rename]] を参照する。

**既知の環境課題（2026-07-21 実測）:** この環境の pyenv 管理 Python 3.12 は **`_lzma` モジュール欠落**でビルドされており、`librosa` が import 失敗する（pooch 経由）。システム Python の改変はしない方針＝**音声解析は scipy/soundfile/numpy 構成で代替可**（BPM 既知ならテンポ推定不要・BGM ループ抽出はこの構成で実用十分だった）。根本解決するなら xz 導入後に pyenv で Python を再ビルド。

## MCP サーバーはグローバル導入する
今後、MCPサーバーを導入するときは **必ずグローバル導入する**（`npx -y <pkg>` の都度解決方式は使わない）。

- npm パッケージなら `npm install -g <pkg>` する。Claude Code のとき：`~/.claude.json` の MCP 定義は **node を実体スクリプトに直接向ける**：
  - 例: `"command": ".../bin/node"`, `"args": [".../lib/node_modules/<pkg>/build/main.js", <その他引数>]`
- Python なら専用 venv を作り、その `python` を直接指定する。

**Why:**
- Claude Code のとき：`npx`/`npm exec` は「ラッパー → 実体」の二段構造になり、Claude Code の急終了（強制終了/窓を閉じる等）で実体プロセスが切り離されて**オーファン化・多重起動**する。グローバル導入＋直接起動なら MCP サーバーが Claude Code の直接の子になり終了シグナルが届く。
- 都度ダウンロード/解決が消えて**起動も速くなる**。

**How to apply:** 新しい MCP サーバーを追加する依頼が来たら、`npx` 起動で済ませず、まずグローバル（またはvenv）に導入し、設定では実体バイナリ/スクリプトを直接起動する形にする。既存の `npx` 起動の MCP も同方式へ移行（または不要なら削除）する。MCP を削除するときは、認証情報が設定ファイルに残置されていないか必ず確認する（残っていればプロバイダ側で失効も行う）。

## 設定ファイルを作ったら、dotfiles へ入れるか最初に確認する
新しく設定ファイル（dotfile / アプリ設定）を作成・導入する場面では、**作業の最初に「[[Knowledge/dotfiles]] リポジトリに加えますか？」とユーザーに確認する**。

**Why:** AI 作業まわりの設定を公開 dotfiles リポジトリ（[[Knowledge/dotfiles]]）で一元管理し、新しい設定が散逸せず repo に集約されるようにするため。

**How to apply:**
- 設定ファイルを新規作成/変更する流れが出たら、実装前に dotfiles への追加可否を尋ねる。
- 追加する場合は「実体を repo に置き `install.sh` でシンボリックリンク」方式に揃え、秘密ファイル（トークン/認証情報）は除外する。
- 既存の必須でない設定を後追いで足すかは無理に勧めず本人判断に委ねる。
