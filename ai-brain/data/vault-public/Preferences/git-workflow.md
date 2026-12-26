---
date: 2026-06-14
tags: [preference, git, github, security]
project: meta
updated: 2026-12-26
related:
  - "[[Decisions/2026-12-26-small-rules-merge]]"
  - "[[Decisions/2026-11-01-rule-relaxation]]"
  - "[[Knowledge/claude-codex-usage]]"
  - "[[Preferences/ai-lab-workflow]]"
  - "[[Decisions/2026-09-19-commit-free-push-by-visibility]]"
aliases:
  - "README日英併記"
  - "言語ナビ"
  - "トークン権限更新URL"
  - "privateから作成"
  - "GitHub Release提案"
  - "リポジトリをpublic"
  - "push の可否"
---
# git push運用と権限分担

GitHub への commit/push の運用ルールと権限モデル。

**GitHub の組織 `takumi009-ai-lab`（AI ラボ）のリポジトリは、先に [[Preferences/ai-lab-workflow]] を読む。** そこに無いことは本ノートに従う。

## 役割分担

| 作業 | 担当 |
|---|---|
| リポジトリ作成（private） | **AI**（`gh repo create --private`） |
| ローカル git init・リモート設定・add・commit・push | **AI** |
| README・.gitignore・**LICENSE**・その他ドキュメント | **AI**（下の「README は英語と日本語で書く」） |
| **public化**（private→public への可視性変更） | **ユーザー**（GitHub UI または `gh repo edit --visibility public`） |

## 🚩 ルール：公開リポジトリには LICENSE を必ず含める

**public化するリポジトリには、必ず LICENSE ファイルを含めてからプッシュする。**

- ライセンスはユーザーが指定しなければ **MIT** をデフォルトとする。
- 著作権者は GitHub アカウント名（`Takumi00Nine`）、年は作成年を記載。
- README の英語版にライセンスセクション（`## License`）も併記する。
- `.gitignore` と同様に初回コミットに含める。

**Why:** AIにリポジトリ作成〜pushまで一気通貫で任せ、外部公開の最終ゲートだけユーザーが握る。

**How to apply:**
- AIはリポジトリを必ず `--private` で作成し、コードをpushするところまでを完結させる。
- public化はAIから指示しない。ユーザーが自分のタイミングでGitHub UI（Settings → Danger Zone → Change visibility）または `gh repo edit --visibility public` を実行する。
- AIはpublic化を促す案内を出してよいが、コマンドは実行しない。

**認証の注意点:** `gh` CLI と `git push` は別の認証を使う。新規リポジトリへ push できない場合は認証側の対象リポジトリ設定を確認する（実運用の詳細＝[[Knowledge/github-auth-ops]]・private）。

## 🚩 ルール：案件フォルダはローカルの Git 管理を必須にする（2026-11-07 本人決定）

**~/Workspace/Projects の案件フォルダは、作った時点で `git init` し、意味の区切りで commit する。リモートの作成とクラウドへの push をするかは本人が決める。**

- AI はリモート作成・push を勧めてよいが、本人の言葉なしに行わない。既にリモートがあるリポジトリの push は下の「可視性で分岐」のまま。
- Git 管理外の既存案件は、次に再開するときにその案件のリーダー（チームモードではプロジェクトリーダー）が `git init` と初回 commit を行う。大きな生成物・秘密は `.gitignore` で外す。
- 良い版・本人が気に入った版は、commit にタグを付けて戻せるようにする。

**Why:** 本人は良かった版に commit で戻れると考えていたが、実際は案件フォルダが Git 管理外で写ししかなかった（[[Decisions/2026-11-07-local-git-by-default]]）。

## 🚩 ルール：リポジトリ作成は必ずprivateから

**新規リポジトリは必ず最初に private で作成する。`gh repo create --public` は使わない。**

- 作成は常に `gh repo create <name> --private`（明示private必須）。
- public化は別ステップとして行い、ユーザーが担当する（上記役割分担参照）。
- 結果の流れ：**①AI が private 作成 → ②AI がコミット・プッシュ → ③ユーザーが public 化**。

**Why:** 作成と同時にpublicだと、確認・監査の前に中身が露出するリスクがある。

## 🚩 最重要ルール：public化はユーザーが実行する

**`gh repo edit --visibility public` 等のpublic化操作はAIが実行しない。ユーザーが自分で行う。**

- AIはこの操作を代行しない（明示許可があっても実行しない）。
- 案内・手順の説明はしてよい。
- フックで機械的にもブロック済み（下記参照）。

**Why:** 公開は取り消しにくく外部露出が伴う重大操作。ユーザーが最終の門番。

## フックによる機械的な強制

Claude Code のとき：`~/.claude/settings.json` の PreToolUse(Bash) フックで public 化系を **deny でブロック**:
- `gh repo create --public` / `gh repo edit --visibility public`（`=public` 含む）
- `gh repo create` で `--private` が無いもの（private既定に依存させない）
- `gh api` ＋ `visibility` ＋ `public`（REST/GraphQL 経由の公開化）
- `curl`/`wget` ＋ `api.github.com` ＋ `visibility` ＋ `public`（API直叩き）

commit/push/private作成/force-push・`visibility=private`・visibilityの読み取りは許可。フックの確認・変更は `/hooks`。

## 権限モデル

- git push の認証は **OS の資格情報ストア**を使う（トークンをファイルに書かない。設定・スコープの実運用詳細＝[[Knowledge/github-auth-ops]]・private）。
- commit/push はローカル git で行う（MCP の push_files は履歴が分かれるので使わない。MCP は Issue/PR/検索/読み取り用）。

## 🚩 ルール：commit は意味の区切りで切る・push は repo の可視性で分岐（push済みは書き換えない）

**commit は都度確認なしで行い、意味の区切り（スライス完了・工程の締め・案件の締め・export）で切る。push は repo の可視性で分岐＝private は AI が自由に push・public は本人が判断（AI は push せず、締めの報告で「push 待ち」を報告）。可視性は直前に `gh repo view <owner>/<repo> --json visibility` で実測する。実測は**結果（`private`／`public` の値）を読んでから**押す＝コマンドを表示・実行しただけで結果を見ずに押さない。**

- **public repo の push 前に軽い監査を回す（2026-11-01 本人決定）**＝takumi009-ai-env は `core/executor/audit.sh --quick`（追跡ファイルの逸脱・Personal リンク・完備性）を push の直前に1回。❌ があれば push せず本人に報告。履歴全体のスキャン（引数なし）は大きな公開の前か本人が求めたときだけ。
- **書き換えてよいのは未push 分だけ。push 済みコミット（特に `origin/main`）は書き換えない＝force-push しない。**
  - **Why**: サブ機はセッション開始のたびに（SessionStartフック`core/assembly/check-sub-update.sh`が）このリポジトリ（takumi009-ai-env）への未反映コミットを確認し、あれば `core/assembly/update-sub.sh`（`git pull --ff-only`）の手動実行を案内する運用（2026-07-23〜。それ以前は1日2回の無人自動pullだった）。push済み履歴を rewrite すると ff 不可で pull が失敗し、**サブ機の追従が止まる**（復旧に各クローンで手動 `git fetch && git reset --hard origin/main` が必要）。公開履歴の書き換えは取り消しにくい。※自分専用の未共有ブランチの整理に force-push を使うのは可。禁止対象は「他が既に追従している push済み履歴」。
- **やり方（この環境は `git rebase -i` 不可）**:
  - 1コミット化: `git reset --soft origin/main && git commit`。
  - 複数コミット化: フェーズ境界ごとに `git reset --hard <境界commit>` → `git reset --soft <前の新commit>` → `git commit` を繰り返す（各中間ツリーが元と一致＝**内容ロスなし**）。
  - **集約後、元HEADとのツリー差分がゼロであることを検証**（`git diff --quiet <backup> HEAD`）してから本ブランチを移す。**バックアップブランチ**（例 `backup-before-tidy`）を push まで残す。
- **粒度＝意味の区切りごとに 1 commit（2026-09-19 本人決定＝「1 push 1 コミット」は撤回）**: 未 push 分を 1 つに畳まない。畳むのは wip／fixup 型のノイズだけ。push の可否は可視性で分岐（上記）。

**Why:** fixup/wip/export の細かいコミットがそのまま公開履歴に残ると、後から「何が入ったか」を追いにくい。push は不可逆な公開操作なので、その直前に一度きれいにする。ただし整理は"まだ誰も見ていない未push分"に限定し、既に共有された履歴には触れない。push の確認を private repo でまで求めると往復が増えるだけで安全性は上がらない（2026-09-19 本人決定＝[[Decisions/2026-09-19-commit-free-push-by-visibility]]）。

## 公開スナップショットを作るとき

- 公開スナップショットの export（`export-public-vault.sh`）の実行時機はこの節が正本＝週次メンテ Phase0、案件の締め（[[Preferences/core-workflow]] §2 の2ゲート直前）、および設定・規則だけを変更して案件締めを伴わない Preferences 編集セッションの締め。同じ締めで重なるときは1回。生成・commit はメイン機のリーダーが行い、public への push は本人判断。

## 🚩 ルール：GitHub Release はキリの良いタイミングで提案する

**プロジェクトが区切りを迎えたとき、GitHub Release 作成をユーザーに提案する。**

- **聞くとき**：案件が完成したとき（`status: completed`）か、公開リポジトリへ初めて送ったとき。push と同じ、全部終わった区切りの報告で1回だけ聞く。断られたら、次に完成するまで聞かない。本人が「リリースしよう」と言ったときは、聞かずに作る。
- **AI が実行する**：`gh release create <tag> --title "..." --notes "..."` で作成まで完結。
- リリースノートは**日英バイリンガル**で書く（下の「README は英語と日本語で書く」と同じ方針）。
  - 冒頭に言語ナビ：`[English](#english) | [日本語](#japanese)`
  - `## English` セクション（全文英語）→ `---` → `## 日本語` セクション（全文日本語）の2部構成。
- 各セクションにバージョン・主要機能・必要環境・クイックスタートを含める。
- タグは `vX.Y.Z` 形式（初回は `v1.0.0`）。

**Why:** GitHub Release は「この状態が安定版」という意思表示になり、使う人が判断しやすくなる。提案を忘れると作られないまま終わることが多い。

**How to apply:** 作業が1つ終わるたびには聞かない（理由＝[[Decisions/2026-12-26-worklist-shown-every-turn]]）。

## 🚩 ルール：Topics は公開リポジトリに必ず設定する

**public リポジトリには必ず Topics（検索タグ）を設定する。**

- **AI が実行する**：`gh repo edit <repo> --add-topic <tag>` で追加（ブラウザ不要）。
- **タイミング**：GitHub Release 作成と同じタイミング（公開・完了時）に合わせて設定。
- Topics 候補は言語・主要ライブラリ・用途から 5〜8件を選ぶ。

**Why:** Topics がないとリポジトリが検索・発見されにくい。CLI で完結するので能動的に行う。

**Note:** 下の「本人が行う GitHub の操作は URL を示す」にある Topics 編集はユーザーが自分で編集する場合の案内。AI は `gh repo edit --add-topic` で代行できる。

## README は英語と日本語で書く
公開する README は英語と日本語の両方で書く。内部向けは日本語でよい。

**Why:** 公開リポジトリ向けに英語が必要だが、ユーザー自身は日本語で読みたいため。

### 構成
- 公開する README は英日で同じ内容を伝える。言語ナビの有無と2言語の順序は既存の構成に合わせてよい。
- ランタイムのバッジは、実行環境の案内が必要なときだけ任意で付ける。付けたバッジは古くなったら更新する。
- 技術記述（フィールド名・コマンド・パス・環境変数・エンドポイント）は英日で変えない。

**How to apply:** 新規作成・更新時は公開範囲と既存の構成に合わせる。

## 本人が行う GitHub の操作は URL を示す
リポジトリ作成・権限（PATスコープ/トークン）更新・設定変更など、**ユーザー自身がブラウザ等で行う必要がある操作**を案内するときは、その操作を実行できる**具体的なURLを必ず提示**する。

**Why:** 手順の文章だけだと該当ページを探す手間がかかる。直接URLがあれば即操作できる。

**How to apply:** 「クリックすれば操作画面に着くURL」を添える。用途別の指定URL：
- **トークンの権限更新（permission追加）** → **https://github.com/settings/personal-access-tokens** （ユーザー指定。これを使う）
- リポジトリ作成 → https://github.com/new
- リポジトリの説明/Topics編集 → 対象リポジトリのトップページ右上「About」の⚙️

GitHub MCP (`@modelcontextprotocol/server-github`) は repo作成・説明編集ができない等、MCPで不可能な操作はその旨も明示。トークンのenvを変えた場合はMCP再接続/再起動が必要な点も伝える。

関連: [[Preferences/coding-delegation]]・[[Preferences/absolute-rules]]
