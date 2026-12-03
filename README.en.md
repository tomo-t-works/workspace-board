# Workspace Board

**日本語版: [README.md](README.md)**

A light, easy-to-use **infinite canvas for sharing materials** in schools, offices, meetings and events.
Put images, PDFs, Word, Excel and PowerPoint files, sticky notes, shapes and hand drawing on one board, then share it by URL or QR code.

![A board](docs/images/03-board-view.png)

- Author: **tomoaki.t**
- License: [Apache License 2.0](LICENSE) (free to use, modify, redistribute and use commercially)

> The screenshots show the Japanese interface with fictional sample content. The interface can be switched to English and four other languages.

---

## Features

| | |
|---|---|
| 📄 **See documents on the board** | Images, PDF, Word, Excel and PowerPoint files show their contents right on the board. |
| ⚡ **Fast to add** | A file appears about one second after you pick it; uploading continues in the background. |
| 🗒️ **Notes, shapes, drawing** | Sticky notes, rectangles, ellipses, triangles, arrows, lines, a pen, and link cards. |
| 📋 **Paste** | Paste tables copied from Word, Excel or Google Docs with their formatting (Ctrl+V). Screenshots can be pasted too. |
| 🔍 **Light even with big files** | Only the visible part is loaded at the detail needed, so older tablets and phones keep up. |
| 👀 **Viewers and admins** | Separate view-only "viewers" from "admins" who edit. Either can be protected with a passcode. |
| ✏️ **One editor at a time** | While an admin is editing, nobody else can, which prevents overwriting each other. |
| 📱 **Works everywhere** | PC, tablet and phone. Can be installed to the home screen like an app. |
| 🔗 **Easy sharing** | Share a board by QR code, LINE, URL or email. |
| 🌐 **6 languages** | 日本語, English, 한국어, Français, 中文, Español (board contents are not translated). |
| 🗑️ **Trash** | Deleted boards can be restored from the trash. |

---

## Screens and how to use

### 1. Board list
Make a board for each purpose with "+ New board". The "⋯" menu copies a board's URL or moves it to the trash.

![Board list](docs/images/01-board-list.png)

### 2. Entrance: viewer or admin
When a board opens, choose how to open it. Without passcodes, one button lets you in.

![Entrance](docs/images/06-english.png)

### 3. Viewing
- Drag to move around; zoom with the mouse wheel, a pinch, or "−" / "+".
- "⌗" shows everything; click the mini map at the bottom right to jump there.
- Click an item to show it large.

![Showing an item large](docs/images/04-viewer-large.png)

### 4. Adding and editing (admin)
- "+" at the bottom right adds **files, notes, links, shapes and pen drawings**.
- Drag to move, use the corner circles to resize, and "↻" on top to rotate.
- Change stacking with "Bring forward" / "Send backward"; duplicate and delete from the same bar.
- Shift-click selects several. Ctrl+C / Ctrl+X / Ctrl+V / Ctrl+D, and "↶" / "↷" for undo and redo.
- Changes save automatically; it is done when the top shows "Saved to cloud".
- Press "Exit" when you finish so the next person can edit.

![Admin mode](docs/images/05-admin-edit.png)

### 5. On a phone
<img src="docs/images/07-mobile.png" alt="On a phone" width="320">

### Sample files
[`docs/sample-files/`](docs/sample-files/) has fictional sample materials (a school newsletter PDF and a poster image) to try adding files.

---

## Host it yourself

The app is plain HTML / CSS / JavaScript with no build step.
It stores data in [Supabase](https://supabase.com/) (the free plan works) and is served by [Vercel](https://vercel.com/).

### You need
- A Supabase account
- A Vercel account (or any static file host)
- The [Supabase CLI](https://supabase.com/docs/guides/cli) to deploy the server functions

### Steps

**1. Create a Supabase project and its database**

Open "SQL Editor" in the Supabase dashboard and run [`supabase/schema.sql`](supabase/schema.sql).
It creates the `workspace_boards` table and the `workspace-files` storage bucket.

**2. Deploy the Edge Functions**

```bash
supabase login
supabase link --project-ref <your-project-id>
supabase functions deploy workspace-create --no-verify-jwt
supabase functions deploy workspace-read   --no-verify-jwt
supabase functions deploy workspace-list   --no-verify-jwt
supabase functions deploy workspace-admin  --no-verify-jwt
```

Set the site-wide master password (8+ characters), used to unlock or delete a board whose admin password was forgotten:

```bash
supabase secrets set MASTER_PASSWORD=<8+ characters>
```

**3. Point the app to your project**

Edit the first two lines of [`cloud.js`](cloud.js) and [`api/keep-alive.js`](api/keep-alive.js).
The values are in Supabase under "Project Settings → API".

```js
const CLOUD_URL='https://<your-project-id>.supabase.co';
const CLOUD_KEY='<publishable key>';
```

> ⚠️ Only the **publishable (anon) key** belongs here. Never put the `service_role` key or any other secret in the code.

**4. Deploy on Vercel**

Import this repository in Vercel; [`vercel.json`](vercel.json) is used as is.
Because Supabase pauses free projects after 7 idle days, a daily request ([`api/keep-alive.js`](api/keep-alive.js)) keeps it awake.

### Run on your own PC (Windows, optional)

Run [`tools/serve.ps1`](tools/serve.ps1) and open http://localhost:5173.
On a PC with Microsoft Office installed, Word, Excel and PowerPoint files are converted with Office for exact layout (otherwise they are drawn in the browser).

```powershell
powershell -ExecutionPolicy Bypass -File tools\serve.ps1
```

---

## Files

| File | Purpose |
|---|---|
| `index.html` / `app.js` / `styles.css` / `ui-theme.css` / `shape-fix.css` | Interface and board behavior |
| `cloud.js` | Talking to Supabase |
| `media-previews.mjs` | Preview images for images, PDF and Office files |
| `i18n.js` | Six interface languages |
| `sw.js` / `manifest.webmanifest` | Installing as an app |
| `api/` | Vercel functions (link previews, keeping Supabase awake) |
| `supabase/` | Supabase functions and database definition |
| `tools/` | Scripts to run it on your own PC (Windows) |
| `docs/` | Screenshots and sample files |

---

## License

Released under the [Apache License 2.0](LICENSE).

- Free to use, modify, redistribute and use commercially.
- It grants users a free, irrevocable license to any patents covering this software (Section 3).
- When you modify or redistribute it, include [LICENSE](LICENSE) and [NOTICE](NOTICE) and keep the author notice (Copyright 2026 tomoaki.t).
