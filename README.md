# 資料ボード（Workspace Board）

職員室・会議・イベント向けの、軽くて使いやすい無限キャンバス型の資料ボードです。
画像・PDF・Office文書・メモ・図形・手書きをボードに並べて、みんなで見たり編集したりできます。

- 作者：**tomoaki.t**
- ライセンス：[Apache License 2.0](LICENSE)

## だれでも自由に使えます

このソフトウェアは Apache License 2.0 で公開しています。

- 無料で使えます。改造・再配布・商用利用もできます。
- このコードに関わる特許について、使う人に無料・取り消し不能の利用許可を与えています（ライセンス第3条）。
- 改造・再配布するときは、[LICENSE](LICENSE) と [NOTICE](NOTICE) を添えて、作者表示（Copyright 2026 tomoaki.t）を残してください。

## アプリとして使う

- Chrome / Edge：アドレスバー付近のインストールアイコン、または画面上部の「アプリを追加」
- iPhone / iPad：Safariの共有ボタン →「ホーム画面に追加」
- Android：Chromeメニュー →「ホーム画面に追加」または「アプリをインストール」

PDFは全ページを一度に描かず、見ている部分だけを必要な細かさで読み込むので、メモリの少ない端末でも動きます。

## 自分で動かすには

画面はふつうのHTML/CSS/JavaScriptだけでできていて、ビルドは不要です。データの保存には [Supabase](https://supabase.com/)、公開には [Vercel](https://vercel.com/) を使っています。

1. Supabase でプロジェクトを作り、テーブル `workspace_boards` とストレージ `workspace-files` を用意します。
2. `supabase/` フォルダの Edge Functions をデプロイし、環境変数 `MASTER_PASSWORD`（全体管理者パスワード）を設定します。
3. `cloud.js` と `api/keep-alive.js` の `CLOUD_URL` と `CLOUD_KEY` を、自分のプロジェクトのURLと公開用キー（publishable key）に書き換えます。
4. このフォルダを Vercel にデプロイします（`vercel.json` の設定がそのまま使えます）。

パスワードやサービス用の秘密キーはコードに書かず、必ず Supabase の環境変数に入れてください。
