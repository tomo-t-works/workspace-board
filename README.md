# Workspace Board（資料ボード）

**English version: [README.en.md](README.en.md)**

学校・職場・会議・イベントのための、軽くて使いやすい「無限に広がる資料ボード」です。
画像・PDF・Word・Excel・PowerPoint・付箋・図形・手書きを1枚のボードに並べて、URL や二次元コードでみんなに共有できます。

![ボードの画面](docs/images/03-board-view.png)

- 作者：**tomoaki.t**
- ライセンス：[Apache License 2.0](LICENSE)（無料・改造・再配布・商用利用OK）

---

## できること

| | |
|---|---|
| 📄 **資料をそのまま表示** | 画像・PDF・Word・Excel・PowerPoint の中身がボード上にそのまま見えます。ファイルを開き直す必要はありません。 |
| ⚡ **すぐ追加できる** | ファイルを選んでから約1秒でボードに表示。送信は裏で続きます。 |
| 🗒️ **付箋・図形・手書き** | 付箋、四角・丸・三角、矢印、直線、手書きペン、リンクカードを置けます。 |
| 📋 **貼り付け** | Word・Excel・Googleドキュメントでコピーした表を、書式ごと Ctrl+V で貼り付け。スクリーンショットも貼れます。 |
| 🔍 **大きな資料も軽い** | 見ている部分だけを必要な細かさで読み込むので、古いタブレットやスマホでも動きます。 |
| 👀 **閲覧者と管理者** | 見るだけの「閲覧者」と、編集できる「管理者」を分けられます。それぞれパスコードを付けることもできます。 |
| ✏️ **編集は1人ずつ** | 管理者が編集している間は、ほかの人は編集できません。上書き事故を防ぎます。 |
| 📱 **どこでも開ける** | パソコン・タブレット・スマホに対応。ホーム画面に追加してアプリのようにも使えます。 |
| 🔗 **かんたん共有** | 二次元コード・LINE・URL・メールでボードを共有できます。 |
| 🌐 **6つの言語** | 日本語・English・한국어・Français・中文・Español に切り替えられます（ボードの中身は翻訳しません）。 |
| 🗑️ **ゴミ箱** | 消したボードはゴミ箱から元に戻せます。 |

---

## 画面と使い方

### 1. ボード一覧
用途ごとにボードを作れます。「＋ 新しいボード」で作成、「⋯」からURLのコピーやゴミ箱への移動ができます。

![ボード一覧](docs/images/01-board-list.png)

### 2. 入口：閲覧者か管理者かを選ぶ
ボードを開くと、まず開き方を選びます。パスコードを設定していなければ、ボタン1つで入れます。

![入口の画面](docs/images/02-entrance.png)

### 3. 見る（閲覧者）
- ドラッグで移動、マウスホイール・ピンチ・「−」「＋」で拡大縮小します。
- 「⌗」で全体を表示。右下の小さな地図を押すと、その場所へ移動します。
- 資料をクリックすると、大きく表示されます。

![資料を大きく表示](docs/images/04-viewer-large.png)

### 4. 追加・編集する（管理者）
- 右下の「＋」から、**ファイル・付箋・リンク・図形・手書きペン**を追加します。
- 資料をドラッグで移動、四隅の〇で大きさを変更、上の「↻」で回転します。
- 「前面へ」「背面へ」で重なり順を変えられます。「複製」「削除」もここから。
- Shift を押しながらクリックで複数選択。Ctrl+C / Ctrl+X / Ctrl+V / Ctrl+D、「↶」「↷」で元に戻す・やり直しもできます。
- 変更は自動で保存されます。上部が「クラウドに保存済み」になれば完了です。
- 作業が終わったら「終了」を押してください。次の人が編集できるようになります。

![管理者モード](docs/images/05-admin-edit.png)

### 5. 言語の切り替え
右上の 🌐 から、画面の言語を選べます。

![英語表示](docs/images/06-english.png)

### 6. スマホでも
<img src="docs/images/07-mobile.png" alt="スマホでの表示" width="320">

### 試せるサンプル資料
[`docs/sample-files/`](docs/sample-files/) に、説明用の架空の資料（学年だよりのPDF、ポスター画像）を置いています。ボードへの追加を試すときにお使いください。

---

## 自分で設置する

画面は HTML / CSS / JavaScript だけで、ビルドは不要です。
データの保存に [Supabase](https://supabase.com/)（無料プランで動きます）、公開に [Vercel](https://vercel.com/) を使います。

### 必要なもの
- Supabase のアカウント
- Vercel のアカウント（または、静的ファイルを置ける任意のサーバー）
- [Supabase CLI](https://supabase.com/docs/guides/cli)（サーバー処理の登録に使います）

### 手順

**1. Supabase のプロジェクトを作り、データベースを用意する**

Supabase のダッシュボードで「SQL Editor」を開き、[`supabase/schema.sql`](supabase/schema.sql) の内容を実行します。
ボードを保存する表 `workspace_boards` と、ファイルを置く場所 `workspace-files` ができます。

**2. サーバー処理（Edge Functions）を登録する**

```bash
supabase login
supabase link --project-ref <あなたのプロジェクトID>
supabase functions deploy workspace-create --no-verify-jwt
supabase functions deploy workspace-read   --no-verify-jwt
supabase functions deploy workspace-list   --no-verify-jwt
supabase functions deploy workspace-admin  --no-verify-jwt
```

全体管理者パスワード（パスワードを忘れたボードの解除・削除に使います。8文字以上）を登録します。

```bash
supabase secrets set MASTER_PASSWORD=<8文字以上のパスワード>
```

**3. 接続先を自分のプロジェクトに書き換える**

[`cloud.js`](cloud.js) と [`api/keep-alive.js`](api/keep-alive.js) の先頭にある2行を書き換えます。
値は Supabase の「Project Settings → API」にあります。

```js
const CLOUD_URL='https://<あなたのプロジェクトID>.supabase.co';
const CLOUD_KEY='<publishable key（公開用キー）>';
```

> ⚠️ ここに書くのは **公開用キー（publishable key / anon key）** です。`service_role` などの秘密キーは、絶対にコードに書かないでください。

**4. Vercel で公開する**

このリポジトリを Vercel に読み込ませると、そのまま公開されます（[`vercel.json`](vercel.json) の設定を使います）。
Supabase の無料プランは7日間使われないと一時停止するため、毎日1回アクセスする仕組み（[`api/keep-alive.js`](api/keep-alive.js)）も一緒に動きます。

### 手元のパソコンで動かす（Windows・任意）

[`tools/serve.ps1`](tools/serve.ps1) を実行すると、http://localhost:5173 でボードが開きます。
Microsoft Office が入っているパソコンでは、Word・Excel・PowerPoint を Office で正確に変換して表示します（Office がない場合はブラウザ内で表示します）。

```powershell
powershell -ExecutionPolicy Bypass -File tools\serve.ps1
```

---

## ファイルの構成

| ファイル | 役割 |
|---|---|
| `index.html` / `app.js` / `styles.css` / `ui-theme.css` / `shape-fix.css` | 画面とボードの動き |
| `cloud.js` | Supabase との通信 |
| `media-previews.mjs` | 画像・PDF・Office ファイルの表示用画像づくり |
| `i18n.js` | 6言語の切り替え |
| `sw.js` / `manifest.webmanifest` | アプリとして使うための設定 |
| `api/` | Vercel のサーバー処理（リンクのプレビュー、Supabase の一時停止防止） |
| `supabase/` | Supabase のサーバー処理とデータベースの定義 |
| `tools/` | 手元のパソコンで動かすためのスクリプト（Windows） |
| `docs/` | 説明用の画面写真とサンプル資料 |

---

## ライセンス

[Apache License 2.0](LICENSE) で公開しています。

- 無料で使えます。改造・再配布・商用利用もできます。
- このソフトウェアに関わる特許について、使う人に無料・取り消し不能の利用許可を与えています（ライセンス第3条）。
- 改造・再配布するときは、[LICENSE](LICENSE) と [NOTICE](NOTICE) を添えて、作者表示（Copyright 2026 tomoaki.t）を残してください。
