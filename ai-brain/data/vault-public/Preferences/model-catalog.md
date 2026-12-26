---
date: 2026-09-09
updated: 2026-12-26
tags: [preference, model, catalog, claude, codex, routing, quota, vllm]
project: meta
related:
  - "[[Decisions/2026-12-26-small-rules-merge]]"
  - "[[Preferences/model-definitions-usage]]"
  - "[[Preferences/coding-delegation]]"
  - "[[Preferences/codex-review-protocol]]"
  - "[[Preferences/core-conduct]]"
  - "[[Preferences/core-workflow]]"
  - "[[Preferences/worker-role-prompts]]"
  - "[[Knowledge/claude-codex-strengths-and-orchestration]]"
  - "[[Knowledge/codex-rate-limit-reset-banking]]"
  - "[[Knowledge/claude-codex-usage]]"
  - "[[Knowledge/anthropic-claude-models-2026-06]]"
  - "[[Knowledge/gpt-5-6-and-gpt-live]]"
  - "[[Decisions/2026-09-08-usage-fetcher-migration]]"
  - "[[Decisions/2026-09-10-leader-free-model-choice]]"
  - "[[Decisions/2026-09-10-models-conf-comprehensive]]"
  - "[[Decisions/2026-12-26-claude-5-6-adoption]]"
  - "[[Decisions/2026-09-23-opus-5-5-adoption]]"
  - "[[Decisions/2026-10-10-sonnet-haiku-5-5-gpt-6-1-sol-adoption]]"
aliases:
  - "モデル特性カタログ"
  - "モデルの選び方"
  - "ClaudeとCodexの枠の違い"
  - "サービス別の向き不向き"
  - "サービス別の枠とリセット"
---

# モデル特性カタログ（背景知識・全マシン共通）

各マシンのローカルカタログ（配役表の隣に置くマシン固有ファイル）は経路ごとの実測メモを持つ。**本ノートはその手前にある共通の背景知識**で、Preferences に置くのは全マシンへ配布するため（本人決定 2026-09-09）。**リーダーが spawn ごとに候補（配役表 `model=` の定義名）から1つ選ぶときの判断材料は本ノート**（機構は読まない。選ぶのは人間相当のリーダーである）。**今後は使えるモデル・経路が増えるたびに本ノートへ追記していく運用**（更新の手順は末尾の「更新の掟」）。**各機での採用の有無は配役表（`role.*`／models.conf）と Projects を見る**（本ノートは性質だけを書き、どの機がどれを使っているかは書かない）。

**2軸で見る**＝①モデルの特性の違い（Claude 各モデル・Codex 側モデル・ローカル LLM）②サービス（経路）の違い（同じモデルでも「サブスクで呼ぶか」「ローカルで動かすか」で認証・枠・リセット・機能差・費用の性質が変わる）。**性能は定性の散文で書き、順位・数値スコアにしない**（数値化すると精度の要件になり、本人が求める「適切な配分」から外れるため）。

## ①モデルの特性

| モデル | 特徴 | 向く仕事・向かない仕事 | 注意点 |
|---|---|---|---|
| **Claude Fable 5.2**（`claude-fable-5-2`） | 2026-11-09 公開。Claude 系の最上位。1M コンテキスト・考える機能は常時オン・既定 effort high・入力$8・出力$40/MTok（5.1 より2割安い） | 向く＝要求の厳しい推論・長時間の自律作業。向かない＝日常の軽い実装・定型作業 | **サブスクの枠では使えず、追加の利用クレジットが要る**（2026-12-26 実測。5.1 も同じ）。models.conf の定義は残すが、使えるのは本人がクレジットを用意したときだけ |
| **Claude Opus 5.6**（`claude-opus-5-6`） | 2026-12-21 公開。公式が「ほとんどの作業はまずこれ」と勧める。1M コンテキスト・考える機能は常時オン・既定 effort medium・入力$4・出力$20/MTok（5.5 と同じ）。学習した知識は 2026-10 まで | 向く＝要件定義・設計・検証・長時間のコーディング・大きな直し・画像を見る作業。向かない＝大量の定型作業（枠を使いすぎる） | Claude Code の更新が要る（2.1.296 では「知らないモデル」と警告、2.1.358 で正常＝2026-12-26 実測）。models.conf の opus-* が指す（[[Decisions/2026-12-26-claude-5-6-adoption]]） |
| **Claude Opus 5.5・Sonnet 5.5・Fable 5.1・Opus 5** | 前の世代。提供は続いているが、定義からは参照しない | — | 旧 ID を持つ定義は起動しない |
| **Claude Sonnet 5.6**（`claude-sonnet-5-6`） | 2026-12-21 公開。速さと賢さの釣り合いがよい。1M コンテキスト・考える機能は常時オン・既定 effort medium・入力$2・出力$10/MTok（5.5 と同じ）。学習した知識は 2026-10 まで | 向く＝範囲のはっきりした実装・バグ直し・調査・データの分析。向かない＝後戻りコストが高い設計判断の単独決定 | 並行起動しやすく枠の主消費源になりやすい。models.conf の sonnet-* が指す（同上） |
| **Claude Haiku 5.5**（`claude-haiku-5-5`） | 2026-10-07（米国）リリース。Claude 系で最も軽量・高速。1M コンテキスト・128K 出力・adaptive thinking・既定 effort medium・入力$0.10・出力$0.50/MTok（100K トークン超は $0.50/$2.50） | 向く＝分類・抽出・定型変換など判断の重くない大量処理。向かない＝設計判断・複雑なコード理解 | models.conf の haiku が 2026-10-10 から本モデル（effort=medium 明示）。Haiku 4.5 は Legacy。出典: https://platform.claude.com/docs/en/models/haiku-5-5/overview （2026-10-10 取得） |
| **Codex 既定（GPT-6.2 Sol、`gpt-6.2-sol`）** | 2026-11-17 発表。公式が日常の仕事に勧めるモデルで、Codex の一次レビュー・実装委任・画像生成一気通貫で使う既定。API 入力$2・出力$10/MTok（6.1 Sol と同じ）。Codex での既定の会話の長さは 500,000 | 向く＝コードレビュー、bounded task（目的・範囲・出力形式・停止条件が明確な小さな実装委任）、非同期の反復作業。向かない＝広範囲・複数部品にまたがる不可逆な設計判断の単独決定 | Plus の5時間の目安 17〜180。6.1 Sol とのレビュー品質の比較は未実施。codex-sol-* と Codex の config 既定が 2026-12-26 から本モデル（[[Decisions/2026-12-26-small-rules-merge]]）。出典: https://learn.chatgpt.com/docs/models （2026-12-26 取得） |
| **GPT-6.1 Terra**（`gpt-6.1-terra`） | 2026-10-26 発表。速く効率のよい中位モデル。画像の理解・画面操作・自然な文章に向く（公式）。API 入力$1・出力$5/MTok | 向く＝日常のコードレビューで枠を節約したい中間ケース、文書の検証、Sol ほど重くしなくてよい一般的な作業。向かない＝締めの全体構成レビューなど品質最優先の場面（そこは Sol＋高 effort） | Codex CLI 0.159.0 以上。Plus の5時間の目安 35〜285。実効モデルの確認はセッションログの `model` フィールドで行う（自己申告は不正確）。前の GPT-5.6 Terra は 2026-12-23 に Codex から引退。codex-terra-* が 2026-12-26 から本モデル（[[Decisions/2026-12-26-small-rules-merge]]） |
| **GPT-6 Luna**（`gpt-6-luna`） | 2026-09-22 リリース。GPT-6 系で最速・最安（API 入力$0.10・出力$0.50/MTok）。高速・大量処理向け | 向く＝形式・命名・小差分など正解が明確な軽い定型チェック、抽出・分類等の定型大量処理。向かない＝複雑な設計判断・微妙な文脈理解が要るレビュー | Plus の Codex で到達可（2026-09-25・2026-10-10 実測）。models.conf の codex-luna-* が 2026-10-10 から本モデル |
| **GPT-6.3 Astra**（`gpt-6.3-astra`） | Codex 経由で使える最上位モデル。消費量が Sol より重い。API 入力$8・出力$40/MTok。Codex での既定の会話の長さは 272,000 | 向く＝デザイン系案件（3D モデル等）で Codex が上流を主担当する要件定義・設計、および**見た目そのものを作る実装（絵・ドット絵・画面の見た目・画像生成）**（2026-11-06 本人決定＝[[Decisions/2026-11-06-astra-for-visual-production]]）。向かない＝機能側の実装・一次レビュー（Sol のまま） | 既定を切り替えず用途限定で使う運用（ベンチ1本で既定を動かさない方針）。Plus の5時間の目安 18〜150。codex-astra-* が 2026-12-26 から本モデル（[[Decisions/2026-12-26-small-rules-merge]]） |
| **gpt-oss-20b**（OpenAI・オープンウェイト） | MoE（専門家混合）構成で総パラメータ約21B・活性化パラメータ約3.6B。**reasoning effort を low/medium/high から選べる**（プロンプトで指示）。エージェント向けにブラウジング（検索）・Python 実行・関数呼び出しをネイティブに訓練されている | 向く＝reasoning effort を落として軽い定型応答に使う、関数呼び出し中心のエージェント作業。向かない＝ブラウジング・Python 実行はモデルがそのツール呼び出し形式を**訓練で覚えているだけ**で、vLLM 側にそのツール自体を実装・接続しない限り実行されない（提供状況は要確認） | ライセンス＝**Apache 2.0**（改変・商用利用とも制限が緩い）。多言語評価（公式 MMMLU）に日本語を含むが、日本語特化のチューニングではない素の多言語能力（日本語特化の派生モデルは別途コミュニティ製が存在する＝本モデルとは別物） |
| **Gemma 4 12B**（Google DeepMind・オープンウェイト。"12B Unified"） | 約11.95B パラメータ・エンコーダ不要のマルチモーダル（テキスト・画像・音声を1つのデコーダで直接処理）。ローカル／ハイブリッド注意機構（局所+全体）で256Kトークンの長文脈に対応。**ツール利用（function calling）をネイティブサポート**、エージェント的ワークフロー向け | 向く＝長文脈が要る要約・ドキュメント処理、画像を含むマルチモーダル入力が要る軽作業、関数呼び出しを使うエージェント処理。向かない＝皮肉・比喩など機微なニュアンスの読み取り、最新事実の参照（学習データ依存で知識が古くなりうる） | ライセンス＝**Apache 2.0**（Google公式ページ・Hugging Face の両方で確認。旧世代 Gemma の Gemma 利用規約から変わっている点に注意＝再配布時は現行ライセンス文言を都度確認）。35以上の言語に対応し**日本語を含む**（公式サポート言語として明記） |

## ②サービス（経路）の違い
> Bedrock 経路（Claude・Codex）は 2026-11-01 に ai-env から撤去（[[Decisions/2026-11-01-remove-bedrock]]）。

同じ「Claude」「Codex」でも、**サブスクで呼ぶか・ローカルで動かすか**で性質が変わる。

| サービス | 認証 | 枠・窓 | リセットの仕組み | 使用率の取れ方 | 機能差 | 費用の性質 | 向く・向かない |
|---|---|---|---|---|---|---|---|
| **Claude サブスク** | claude.ai ログイン（キーチェーン保存の OAuth） | `claude-subscription`。`five_hour`・`seven_day`（＋Fable 専用の週次上限＝全体7日枠の内側。Fable 利用は両方を進める） | `/limit-reset`＝**未公開**の CLI コマンド。**5時間窓だけ**リセット、週次には効かない。残数の機械取得は未確認。2026-09-22 の Opus 5.5 発表文がサブスク利用者向けの公式 rate limit reset（保存して任意時に使用）を明記＝取得方法・機械取得・`/limit-reset` との関係は未確認 | **【使用率】ブロックに出る**（3枠の1つ） | 組み込み WebSearch 等フル機能 | 定額（契約プラン） | 向く＝通常運用・判断の重い上流工程。向かない＝枠が切迫した状況での大量消費 |
| **Codex サブスク**（ChatGPT ログイン） | ChatGPT の OAuth ログイン | `codex-subscription`。`five_hour`・`seven_day` | **公式の「rate-limit reset credit」**（本人の呼び方＝チケット）。**5時間窓と週次窓の両方**を一度にリセット、付与から30日で失効 | **【使用率】ブロックに出る**。チケットの枚数・期限も `account/rateLimits/read` から機械取得できる（確度高＝[[Knowledge/codex-rate-limit-reset-banking]]） | フル機能（WebSearch 含む） | 定額（契約プラン） | 向く＝一次レビュー・bounded task の実装委任・画像生成一気通貫。向かない＝枠切迫時の大量投入（チケットで回復できるが枚数に限りがある） |
| **ローカル LLM（vLLM）** | API キー認証（管理方式は設計中） | `unlimited`（枠の概念なし＝「何を任せても持ち時間が減らない」） | 無し | 出ない（そもそも使用率を読まない設計） | Claude Code の組み込みツール（WebSearch 等）が使えるかはモデル・呼び出し元次第で個別確認が要る。vLLM 自体はモデルを提供するだけでツール実行機構を持たない | 電気代・機材維持費（従量課金でも定額でもない自己ホスト） | 向く＝枠を気にせず量をこなしたい定型・反復作業。向かない＝高度な判断・複雑な設計（モデル規模が小さく性能が下位）。注意＝Claude Code 側の経路統合（認証ヘッダの要否等）は要確認事項 |


## ③組み合わせの向き不向き（役割 × サービス）

- **検証職（Codex 一次レビュー）**＝Codex サブスクが既定。枠が切迫してもチケット（reset credit）で回復できる余地がある。
- **researcher・裏取りが要る調査**＝Claude サブスクか Codex サブスク（どちらも WebSearch 可）。
- **上流工程（要件定義・設計・採否判定）**＝Claude の Opus 5.6（Fable 5.2 は追加の利用クレジットがあるときだけ）。ローカル LLM は不向き（性能が下位）。
- **量産・定型（分類・抽出・軽い実装の反復）**＝ローカル LLM か Claude Haiku 5.5。サブスク枠を温存できる。
- **サブスク枠が枯渇している状況**＝まずローカル LLM（費用ゼロに近い）→ サブスクの `/limit-reset`（Claude）やチケット（Codex）は温存策であって代替経路ではない。

## ④選ぶときの目安（職種→モデル固定ではない）
- 上流工程（要件定義・設計・採用判定）は思考の深い定義（例: opus-high）が向く（経緯＝[[Decisions/2026-07-25-opus5-upstream-roles]]）。
- デザイン系案件の上流工程と、見た目そのものを作る実装は codex-astra 系が向く（経緯＝[[Decisions/2026-09-05-astra-for-design-upstream-only]]・[[Decisions/2026-11-06-astra-for-visual-production]]）。
- 検証は作成者と別系統が推奨（経緯＝[[Decisions/2026-09-10-verifier-lineage-recommended]]）。

## 出典・確認日
- Codex の rate-limit reset credit＝[[Knowledge/codex-rate-limit-reset-banking]]・[[Knowledge/claude-codex-usage]]（2026-09-09 実測節）。
- Claude `/limit-reset` の性質＝[[Knowledge/claude-codex-usage]]（2026-09-09 節）。
- vLLM の稼働実態（gpt-oss-20b・Gemma 4 12B・ポート8000）＝`ローカルLLM段階経路-要件-2026-09-03.md` §1。枠・窓・`kind` 4値の定義＝同書 §2.1・§2.2・§4.4・§4.14。
- 運用上の役割分担＝`Preferences/coding-delegation`・`Preferences/codex-review-protocol`（既定モデルは持たない＝[[Decisions/2026-09-10-leader-free-model-choice]]）。
- GPT-5.6 3階層の位置づけ（Sol=flagship／Terra=miniティア相当・日常主力／Luna=nanoティア相当・最速最安）＝OpenAI 公式 https://openai.com/index/gpt-5-6/ （2026-09-09 取得）。
- Codex 一次レビューでの Terra/Luna の使い分け運用（軽い定型チェック=Luna・日常レビューの中間=Terra）＝[[Preferences/codex-review-protocol]]「使用モデルと effort」節（2026-07-20 追加・2026-09-09 参照）。
- モデル一覧・実測可否の背景＝[[Knowledge/gpt-5-6-and-gpt-live]]。
- gpt-oss-20b の構成・reasoning effort・ツール（ブラウジング/Python/関数呼び出し）・ライセンス＝OpenAI 公式モデルカード https://openai.com/index/gpt-oss-model-card/ （PDF: https://cdn.openai.com/pdf/419b6906-9da6-406c-a19d-1bb078ac7637/oai_gpt-oss_model_card.pdf ）・OpenAI Developers https://developers.openai.com/api/docs/models/gpt-oss-20b ・GitHub https://github.com/openai/gpt-oss （2026-09-09 取得）。
- gpt-oss-20b の日本語を含む多言語評価（MMMLU）＝同モデルカード（arXiv版 https://arxiv.org/abs/2508.10925 、2026-09-09 取得。数値スコアは本カタログには転記せず定性のみ記載）。
- Gemma 4 12B の構成・マルチモーダル・注意機構・ツール利用・言語対応＝Google AI for Developers 公式モデルカード https://ai.google.dev/gemma/docs/core/model_card_4 （2026-09-09 取得）。
- Gemma 4 12B のライセンス（Apache 2.0）＝上記公式ページおよび Hugging Face https://huggingface.co/google/gemma-4-12B （2026-09-09 取得・2ソース一致で確認）。
- Claude Opus 5.5（価格・effort 既定・破壊的変更・Legacy 化した Opus 5）＝ https://platform.claude.com/docs/en/models/opus-5-5/overview ・ https://www.anthropic.com/claude-opus-5-5 ・ https://platform.claude.com/docs/en/models/opus-5/overview （2026-09-23 取得）。Claude Code の必要バージョンは 2026-09-23 実測。
- Sonnet 5.5／Haiku 5.5／GPT-6.1 Sol の採用と実測＝[[Decisions/2026-10-10-sonnet-haiku-5-5-gpt-6-1-sol-adoption]]（2026-10-10）。

- Claude の現行4本（値段・既定 effort・公開日）＝ https://platform.claude.com/docs/en/models/overview と各モデルのページ（2026-12-26 取得）。
## 未裏取り・要確認
- GPT Astra 系の詳細な特徴・ベンチマークは [[Knowledge/gpt-6-astra]] を直接読んでいない（用途限定の事実のみ `Decisions/2026-09-05-astra-for-design-upstream-only` から確認）。
- vLLM の Claude Code 側属性（`attribution_header` の要否・`auth_header` の種別）は EXP-4・EXP-5 の実測待ち（要件書 §2.2 注記）。Codex CLI から同じ vLLM サーバーへ独自 `model_providers` 定義で接続できる可能性は技術的に確認したが（Codex は任意の OpenAI 互換エンドポイントを `base_url`＋`wire_api` で受け付ける）。採用の有無は各機の記録による。
- gpt-oss-20b のブラウジング／Python ツールが**実際のデプロイで有効化されているか**は未確認（モデル側の訓練済み能力と、サーバー側のツール実装は別物）。
- Gemma のライセンスが Apache 2.0 である点は2つの独立ソースで一致したが、Google の従来の Gemma シリーズは「Gemma利用規約」という独自ライセンスだったため、この世代（Gemma 4）で条件が変わった可能性がある——再配布・商用利用時は都度一次情報を再確認する運用を注意点欄に明記した。

## 更新の掟

新しいモデル・新しいサービス（経路）が使えるようになったら、その都度この手順で反映する。
- **(a) 表に1行足す**＝該当する表（①モデル or ②サービス）に、既存行と同じ列で書く。①＝特徴・向く仕事/向かない仕事・注意点。②＝認証・枠と窓・リセットの仕組み・使用率の取れ方・機能差・費用の性質・向く/向かない。**出典 URL と確認日**を注意点欄か出典節に必ず添える。
- **(b) `models.conf` に定義を足す**＝`team/data/models.conf.sample` を更新して配布し（実値は各マシンローカルの `models.conf` が持つ）、本ノートの表とローカルカタログの両方から参照できるようにする。
- **(c) 既存行の陳腐化は読み時に直す**＝新しい行を足すついでに古い行が古くなっていないか確認し、直したら frontmatter の `updated` を引き直す。放置しない。
- **(d) 実測・使用感を材料にしてよいが個人情報は書かない**＝本人の Fragments 等の記録から特徴・注意点を拾ってよいが、呼び名・Personal 配下へのリンク・ホーム配下の絶対パス（`~/` 表記にする）・契約プランの金額は書かない（プラン名そのものは可＝[[Preferences/absolute-rules]] ①③）。
