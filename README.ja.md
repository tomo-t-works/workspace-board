# Workspace Board

**どんなチームにも使える「探偵の資料壁」。**

刑事ドラマでよく見る、写真や報告書や地図を壁一面に貼って赤い糸でつないだ、あの壁です。
Workspace Board は、あの壁をブラウザの中に作ります。資料・写真・メモを1枚の無限に広がるボードに貼り、点と点をつなぎ、URLや二次元コードでチームに共有できます。

![捜査ボードの例：事件ファイル、証拠写真、見取り図、付箋を赤い線でつないだ画面](docs/images/ja/03-board-view.png)

- 作者：**tomoaki.t**
- ライセンス：[Apache License 2.0](LICENSE)（無料・改造・再配布・商用利用OK）
- English: [README.md](README.md)

---

## こんな場面で

- **調査・リサーチ**：資料、証拠写真、時系列、手がかりを1枚の壁に
- **プロジェクト**：仕様書、画面案、スケジュール、ToDoを並べて
- **会議・研修**：配布資料をすべて1枚に貼って、みんなで見ながら話す
- **イベントの準備**：会場図、チェックリスト、ポスター、連絡先をまとめて
- **学校・職員室**：ワークシート、おたより、お知らせをみんなが開ける場所に

---

## できること

| | |
|---|---|
| 📄 **資料をそのまま壁に** | 画像・PDF・Word・Excel・PowerPoint の中身がボード上に見えます。ダウンロードして開く必要はありません。 |
| ⚡ **1秒で貼れる** | ファイルを選んでから約1秒でボードに表示。送信は裏で続きます。 |
| 🧵 **点と点をつなぐ** | 付箋、線、矢印、丸、四角、手書きペン、リンクカード。 |
| 📋 **何でも貼り付け** | Word・Excel・Googleドキュメントの表を書式ごと Ctrl+V。スクリーンショットも貼れます。 |
| 🔍 **大きなボードも軽い** | 見ている部分だけを必要な細かさで読み込むので、古いタブレットやスマホでも動きます。 |
| 🏠 **ローカルでもクラウドでも** | 自分のパソコンや職場のサーバーに保存（インターネット不要・資料が建物の外に出ない）も、クラウドに保存してどこからでも共有も選べます。 |
| 👀 **閲覧者と管理者** | 見るだけの「閲覧者」と、編集できる「管理者」を分けられます。それぞれパスコードも付けられます。 |
| ✏️ **編集は1人ずつ** | 誰かが編集している間はほかの人は編集できないので、上書き事故が起きません。 |
| 📱 **どこでも開ける** | パソコン・タブレット・スマホ対応。ホーム画面に追加してアプリのようにも使えます。 |
| 🔗 **かんたん共有** | 二次元コード・LINE・URL・メールで共有できます。 |
| 🌐 **6つの言語** | 日本語・English・한국어・Français・中文・Español（ボードの中身は翻訳しません）。 |
| 🗑️ **ゴミ箱** | 消したボードは元に戻せます。 |

---

## 使い方

### 1. 案件ごとにボードを作る
「＋ 新しいボード」で作成。「⋯」から URL のコピーやゴミ箱への移動ができます。

![ボード一覧](docs/images/ja/01-board-list.png)

### 2. 閲覧者か管理者かを選んで開く
パスコードを設定していなければ、ボタン1つで入れます。

![入口の画面](docs/images/ja/02-entrance.png)

### 3. 見る
- ドラッグで移動、マウスホイール・ピンチ・「−」「＋」で拡大縮小します。
- 「⌗」で壁全体を表示。右下の小さな地図を押すと、その場所へ移動します。
- 資料をクリックすると大きく表示されます。

![資料を大きく表示](docs/images/ja/04-viewer-large.png)

### 4. 貼る・動かす・つなぐ（管理者）
- 右下の「＋」から、**ファイル・付箋・リンク・図形・手書きペン**を追加します。
- ドラッグで移動、四隅の〇で大きさを変更、「↻」で回転します。
- 「前面へ」「背面へ」で重なり順を変更。「複製」「削除」も同じ場所にあります。
- Shift を押しながらクリックで複数選択。Ctrl+C / Ctrl+X / Ctrl+V / Ctrl+D、「↶」「↷」で元に戻す・やり直し。
- 変更は自動で保存されます（上部に「クラウドに保存済み」）。
- 作業が終わったら「終了」を押してください。次の人が編集できるようになります。

![管理者モード](docs/images/ja/05-admin-edit.png)

### 5. スマホでも
<img src="docs/images/ja/06-mobile.png" alt="スマホでの表示" width="320">

### サンプルで試す
[`docs/sample-files/`](docs/sample-files/) に、上の画面で使った架空の事件の資料（事件ファイルのPDF、見取り図、証拠写真）を置いています。

---

## 2つの使い方

画面は HTML / CSS / JavaScript だけで、ビルドは不要です。ボードの保存場所を選べます。

| | **ローカル型** | **クラウド型** |
|---|---|---|
| ボードとファイルの保存先 | 自分のパソコン・職場のサーバーのフォルダ | [Supabase](https://supabase.com/)（インターネット上） |
| 準備 | スクリプトを1つ起動するだけ | Supabase と [Vercel](https://vercel.com/) の登録 |
| 開ける人 | そのパソコン、または同じネットワークの人 | リンクを知っている人なら、どこからでも |
| インターネット | 不要 | 必要 |
| 向いている場面 | 建物の外に出せない資料（調査・法務・人事・医療・学校など） | 外部の人と共有したい、スマホや自宅から見たい |
| 注意点 | パソコンを起動しておく必要がある。`data` フォルダのバックアップは自分で | 無料プランには容量の上限がある |

どちらも画面と機能は同じです。

---

## ローカル型（Windows）

**1. ダウンロード**

このページの **Code → Download ZIP** を押し、好きな場所に展開します（例：`C:\WorkspaceBoard`）。

**2. 起動**

展開したフォルダで PowerShell を開き、次を実行します。

```powershell
powershell -ExecutionPolicy Bypass -File tools\serve.ps1
```

**3. ブラウザで** http://localhost:5173 **を開く**。これで使えます。

ボードと追加したファイルは、アプリの隣にできる `data` フォルダに保存されます。バックアップはこのフォルダをコピーするだけです。使っている間は PowerShell の画面を閉じないでください。

**同じネットワークのみんなで使う（任意）**

`-Lan` を付けると、同じ Wi-Fi・社内LANのほかのパソコン・タブレット・スマホからも開けます。開くアドレス（例：`http://192.168.1.20:5173`）は起動した画面に表示されます。

```powershell
powershell -ExecutionPolicy Bypass -File tools\serve.ps1 -Lan
```

初回だけ、ほかの端末からの接続を受け付ける許可が必要です。PowerShell を **管理者として実行** し、次を1回入力してください。

```powershell
netsh http add urlacl url=http://+:5173/ user=Everyone
netsh advfirewall firewall add rule name="Workspace Board" dir=in action=allow protocol=TCP localport=5173
```

**オプション**

| オプション | 意味 |
|---|---|
| `-Lan` | 同じネットワークのほかの端末からも開けるようにする |
| `-Port 8080` | 使う番号を変える（標準は 5173） |
| `-DataDir D:\Boards` | 保存先を変える（バックアップされる共有ドライブなど） |
| `-MasterPassword <8文字以上>` | パスワードを忘れたボードを、一覧から解除・削除できるようにする |

そのパソコンに Microsoft Office が入っていれば、Word・Excel・PowerPoint を Office で正確に変換して表示します（ない場合はブラウザ内で表示します）。

---

## クラウド型

データの保存に [Supabase](https://supabase.com/)（無料プランで動きます）、公開に [Vercel](https://vercel.com/) を使います。

### 必要なもの
- Supabase のアカウント
- Vercel のアカウント（または、静的ファイルを置ける任意のサーバー）
- [Supabase CLI](https://supabase.com/docs/guides/cli)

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

全体管理者パスワード（8文字以上）を登録します。パスワードを忘れたボードの解除・削除に使います。

```bash
supabase secrets set MASTER_PASSWORD=<8文字以上のパスワード>
```

**3. 接続先を自分のプロジェクトに書き換える**

[`cloud.js`](cloud.js) と [`api/keep-alive.js`](api/keep-alive.js) の先頭2行を書き換えます。
値は Supabase の「Project Settings → API」にあります。

```js
const CLOUD_URL='https://<あなたのプロジェクトID>.supabase.co';
const CLOUD_KEY='<publishable key（公開用キー）>';
```

> ⚠️ ここに書くのは **公開用キー（publishable key / anon key）** です。`service_role` などの秘密キーは、絶対にコードに書かないでください。

**4. Vercel で公開する**

このリポジトリを Vercel に読み込ませると、そのまま公開されます（[`vercel.json`](vercel.json) の設定を使います）。
Supabase の無料プランは7日間使われないと一時停止するため、毎日1回アクセスする仕組み（[`api/keep-alive.js`](api/keep-alive.js)）も一緒に動きます。

設定したクラウドを手元のパソコンから試すときは、`tools\serve.ps1 -Cloud` で起動します。画面は手元から開き、ボードは Supabase に保存されます。

---

## ファイルの構成

| ファイル | 役割 |
|---|---|
| `index.html` / `app.js` / `styles.css` / `ui-theme.css` / `shape-fix.css` | 画面とボードの動き |
| `cloud.js` / `mode.js` | Supabase との通信（ローカル型では手元サーバーとの通信） |
| `media-previews.mjs` | 画像・PDF・Office ファイルの表示用画像づくり |
| `i18n.js` | 6言語の切り替え |
| `sw.js` / `manifest.webmanifest` | アプリとして使うための設定 |
| `api/` | Vercel のサーバー処理（リンクのプレビュー、Supabase の一時停止防止） |
| `supabase/` | Supabase のサーバー処理とデータベースの定義 |
| `tools/` | ローカル型のサーバー（Windows・`serve.ps1`）と Office 変換 |
| `data/` | ローカル型で作られる、ボードとファイルの保存先（リポジトリには含まれません） |
| `docs/` | 画面写真とサンプルの事件資料 |

---

## ライセンス

[Apache License 2.0](LICENSE) で公開しています。

- 無料で使えます。改造・再配布・商用利用もできます。
- このソフトウェアに関わる特許について、使う人に無料・取り消し不能の利用許可を与えています（ライセンス第3条）。
- 改造・再配布するときは、[LICENSE](LICENSE) と [NOTICE](NOTICE) を添えて、作者表示（Copyright 2026 tomoaki.t）を残してください。

サンプルの事件、人物、場所はすべて架空のものです。
