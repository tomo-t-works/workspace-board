# Workspace Board

**A detective's evidence wall for any team.**

You know the scene: a detective's wall covered with photos, reports and maps, connected by red string.
Workspace Board puts that wall in your browser. Pin your documents, photos and notes on one infinite board, connect the dots, and share it with your team by URL or QR code.

![A case board: documents, an evidence photo, a floor plan and sticky notes connected by red lines](docs/images/en/03-board-view.png)

- Author: **tomoaki.t**
- License: [Apache License 2.0](LICENSE): free to use, modify, redistribute and use commercially
- 日本語の説明: [README.ja.md](README.ja.md)

---

## Use it for

- **Investigations and research**: case files, evidence photos, timelines and leads on one wall
- **Projects**: specs, mockups, schedules and to-dos side by side
- **Meetings and workshops**: put every handout on one board and walk through it together
- **Planning events**: floor plans, checklists, posters and contacts in one place
- **Classrooms and staff rooms**: worksheets, newsletters and notices everyone can open

---

## Features

| | |
|---|---|
| 📄 **Real documents on the wall** | Images, PDF, Word, Excel and PowerPoint files show their contents right on the board. No need to download and open them. |
| ⚡ **Pin it in a second** | A file appears about one second after you pick it. Uploading continues in the background. |
| 🧵 **Connect the dots** | Sticky notes, lines, arrows, circles, boxes, a drawing pen and link cards. |
| 📋 **Paste anything** | Paste tables from Word, Excel or Google Docs with their formatting (Ctrl+V). Screenshots too. |
| 🔍 **Huge boards stay light** | Only the part you are looking at is loaded, at the detail needed, so older tablets and phones keep up. |
| 👀 **Viewers and editors** | Separate view-only "viewers" from "admins" who edit. Either can be protected with a passcode. |
| ✏️ **One editor at a time** | While someone is editing, others cannot, so nobody overwrites anybody. |
| 📱 **Works everywhere** | PC, tablet and phone. Install it to the home screen like an app. |
| 🔗 **Easy to share** | Share a board by QR code, LINE, URL or email. |
| 🌐 **6 languages** | English, 日本語, 한국어, Français, 中文, Español (board contents are never translated). |
| 🗑️ **Trash** | Deleted boards can be restored. |

---

## How it works

### 1. Make a board for each case
"+ New board" creates a board. The "⋯" menu copies its URL or moves it to the trash.

![Board list](docs/images/en/01-board-list.png)

### 2. Open it as a viewer or an admin
Without passcodes, one button lets you in.

![Entrance](docs/images/en/02-entrance.png)

### 3. Look around
- Drag to move; zoom with the mouse wheel, a pinch, or "−" / "+".
- "⌗" shows the whole wall. Click the mini map at the bottom right to jump.
- Click any item to see it large.

![An item shown large](docs/images/en/04-viewer-large.png)

### 4. Pin, move and connect (admin)
- "+" at the bottom right adds **files, notes, links, shapes and pen drawings**.
- Drag to move, use the corner circles to resize, and "↻" to rotate.
- "Bring forward" / "Send backward" change the stacking. "Duplicate" and "Delete" are on the same bar.
- Shift-click selects several. Ctrl+C / Ctrl+X / Ctrl+V / Ctrl+D, and "↶" / "↷" undo and redo.
- Everything saves automatically ("Saved to cloud" at the top).
- Press "Exit" when you finish so the next person can edit.

![Admin mode](docs/images/en/05-admin-edit.png)

### 5. On a phone
<img src="docs/images/en/06-mobile.png" alt="On a phone" width="320">

### Try it with the sample case
[`docs/sample-files/`](docs/sample-files/) contains the fictional case shown above: a case file (PDF), a floor plan and an evidence photo.

---

## Host it yourself

Plain HTML / CSS / JavaScript, no build step.
Data is stored in [Supabase](https://supabase.com/) (the free plan works) and the site is served by [Vercel](https://vercel.com/).

### You need
- A Supabase account
- A Vercel account (or any static file host)
- The [Supabase CLI](https://supabase.com/docs/guides/cli)

### Steps

**1. Create a Supabase project and its database**

In the Supabase dashboard open "SQL Editor" and run [`supabase/schema.sql`](supabase/schema.sql).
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

Set the site-wide master password (8+ characters). It unlocks or deletes a board whose admin password was forgotten.

```bash
supabase secrets set MASTER_PASSWORD=<8+ characters>
```

**3. Point the app to your project**

Edit the first two lines of [`cloud.js`](cloud.js) and [`api/keep-alive.js`](api/keep-alive.js).
Find the values in Supabase under "Project Settings → API".

```js
const CLOUD_URL='https://<your-project-id>.supabase.co';
const CLOUD_KEY='<publishable key>';
```

> ⚠️ Only the **publishable (anon) key** belongs here. Never put the `service_role` key or any other secret in the code.

**4. Deploy on Vercel**

Import this repository in Vercel. [`vercel.json`](vercel.json) is used as is.
Supabase pauses free projects after 7 idle days, so a daily request ([`api/keep-alive.js`](api/keep-alive.js)) keeps yours awake.

### Run it on your own PC (Windows, optional)

Run [`tools/serve.ps1`](tools/serve.ps1) and open http://localhost:5173.
If Microsoft Office is installed, Word, Excel and PowerPoint files are converted with Office for an exact layout. Otherwise they are drawn in the browser.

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
| `tools/` | Running it on your own PC (Windows) |
| `docs/` | Screenshots and the sample case |

---

## License

Released under the [Apache License 2.0](LICENSE).

- Free to use, modify, redistribute and use commercially.
- Users get a free, irrevocable license to any patents covering this software (Section 3).
- When you modify or redistribute it, include [LICENSE](LICENSE) and [NOTICE](NOTICE) and keep the author notice (Copyright 2026 tomoaki.t).

The sample case, its people and places are fictional.
