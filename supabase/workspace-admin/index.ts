import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "content-type, x-admin-password, x-master-password, x-board-id, apikey, authorization",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const LOCK_MS = 5 * 60 * 1000;

async function sha256(value: string) {
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(hash)).map((b) => b.toString(16).padStart(2, "0")).join("");
}
function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), { status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" } });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const id = (req.headers.get("x-board-id") ?? "main").replace(/[^a-zA-Z0-9_-]/g, "").slice(0, 64) || "main";
  const secrets = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}"), secret = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? secrets.default;
  if (!secret) return json({ error: "Server secret is unavailable" }, 500);
  const supabase = createClient(Deno.env.get("SUPABASE_URL")!, secret);
  const { data: record, error: authError } = await supabase.from("workspace_boards")
    .select("admin_hash,data,revision,updated_at,lock_token,lock_editor,lock_client_id,lock_expires_at")
    .eq("id", id).single();
  if (authError || !record) return json({ error: "ボードが見つかりません" }, 404);
  const access = record.data?.access ?? {}, adminRequired = access.adminPasscodeRequired === true;
  let body;
  try { body = (await req.json()) ?? {}; } catch { return json({ error: "Invalid request" }, 400); }
  // The site owner's master password (secret MASTER_PASSWORD) can manage any board from the board list,
  // e.g. when its own admin password has been forgotten. It never opens a board for editing.
  const masterHeader = req.headers.get("x-master-password");
  if (masterHeader !== null) {
    const master = Deno.env.get("MASTER_PASSWORD") ?? "";
    if (!["trash_board", "restore_board", "purge_board", "unlock_board"].includes(body.action)) return json({ error: "この操作には使えません" }, 400);
    if (master.length < 8) return json({ error: "全体管理者パスワードがサーバーに設定されていません" }, 503);
    if (await sha256(masterHeader) !== await sha256(master)) {
      await new Promise((resolve) => setTimeout(resolve, 1500));
      return json({ error: "全体管理者パスワードが違います" }, 401);
    }
  } else if (adminRequired && await sha256(req.headers.get("x-admin-password") ?? "") !== record.admin_hash) return json({ error: "管理者パスワードが違います" }, 401);

  try {
    const now = new Date(), nowIso = now.toISOString(), expiresAt = new Date(now.getTime() + LOCK_MS).toISOString();
    const trashed = Boolean(record.data?.deletedAt);
    // Trash actions come from the board list, so they need no edit lock; a board someone is editing cannot be trashed.
    if (body.action === "trash_board") {
      if (record.lock_expires_at && new Date(record.lock_expires_at) > now) return json({ error: `${record.lock_editor || "別の利用者"}さんが編集中のため、ゴミ箱へ移動できません`, locked: true }, 423);
      const { error } = await supabase.from("workspace_boards").update({ data: { ...record.data, deletedAt: nowIso } }).eq("id", id);
      if (error) throw error;
      return json({ ok: true, deletedAt: nowIso });
    }
    if (body.action === "restore_board") {
      const { deletedAt: _, ...data } = record.data ?? {};
      const { error } = await supabase.from("workspace_boards").update({ data }).eq("id", id);
      if (error) throw error;
      return json({ ok: true });
    }
    if (body.action === "unlock_board") {
      const data = { ...record.data, access: { ...access, viewerPasscodeRequired: false, adminPasscodeRequired: false } };
      const { error } = await supabase.from("workspace_boards").update({ data, lock_token: null, lock_editor: null, lock_client_id: null, lock_expires_at: null }).eq("id", id);
      if (error) throw error;
      return json({ ok: true });
    }
    if (body.action === "purge_board") {
      if (!trashed) return json({ error: "ゴミ箱にあるボードだけ完全に削除できます" }, 400);
      const bucket = supabase.storage.from("workspace-files");
      for (let round = 0; round < 50; round++) {
        const { data: files, error } = await bucket.list(id, { limit: 1000 });
        if (error) throw error;
        if (!files?.length) break;
        const { error: removeError } = await bucket.remove(files.map((file) => `${id}/${file.name}`));
        if (removeError) throw removeError;
      }
      const { error } = await supabase.from("workspace_boards").delete().eq("id", id);
      if (error) throw error;
      return json({ ok: true });
    }
    if (trashed && (body.action === "check" || body.action === "save")) return json({ error: "このボードはゴミ箱にあります。一覧のゴミ箱から元に戻してください" }, 410);
    if (body.action === "check") {
      const editorName = String(body.editorName ?? "").trim().slice(0, 30);
      const clientId = String(body.clientId ?? "").replace(/[^a-zA-Z0-9_-]/g, "").slice(0, 80);
      if (!editorName) return json({ error: "編集者名を入力してください" }, 400);
      if (!clientId) return json({ error: "端末を確認できません" }, 400);
      const token = crypto.randomUUID();
      const { data: locked, error } = await supabase.from("workspace_boards")
        .update({ lock_token: token, lock_editor: editorName, lock_client_id: clientId, lock_expires_at: expiresAt })
        .eq("id", id)
        .or(`lock_expires_at.is.null,lock_expires_at.lt.${nowIso},lock_client_id.eq.${clientId}`)
        .select("data,revision,updated_at,lock_editor,lock_expires_at").maybeSingle();
      if (error) throw error;
      if (!locked) {
        const { data: current } = await supabase.from("workspace_boards").select("lock_editor,lock_expires_at").eq("id", id).single();
        return json({ error: `${current?.lock_editor || "別の利用者"}さんが編集中です`, locked: true, editor: current?.lock_editor, expiresAt: current?.lock_expires_at }, 423);
      }
      return json({ ok: true, board: locked.data, revision: locked.revision, updatedAt: locked.updated_at, lockToken: token, editor: editorName, expiresAt, access: { viewerPasscodeRequired: access.viewerPasscodeRequired === true, adminPasscodeRequired: adminRequired } });
    }

    const lockToken = String(body.lockToken ?? "");
    if (!lockToken || lockToken !== record.lock_token || !record.lock_expires_at || new Date(record.lock_expires_at) <= now) {
      return json({ error: "編集権の有効期限が切れました。管理者画面へ入り直してください", lockLost: true }, 423);
    }
    if (body.action === "renew_lock") {
      const { data, error } = await supabase.from("workspace_boards").update({ lock_expires_at: expiresAt }).eq("id", id).eq("lock_token", lockToken).select("lock_expires_at").maybeSingle();
      if (error) throw error;
      if (!data) return json({ error: "編集権を更新できませんでした", lockLost: true }, 423);
      return json({ ok: true, expiresAt: data.lock_expires_at });
    }
    if (body.action === "release_lock") {
      const { error } = await supabase.from("workspace_boards").update({ lock_token: null, lock_editor: null, lock_client_id: null, lock_expires_at: null }).eq("id", id).eq("lock_token", lockToken);
      if (error) throw error;
      return json({ ok: true });
    }
    if (body.action === "create_upload") {
      const original = String(body.name ?? "file").slice(0, 180), safe = original.normalize("NFKC").replace(/[^a-zA-Z0-9._-]/g, "_") || "file";
      const path = `${id}/${crypto.randomUUID()}-${safe}`;
      const { data, error } = await supabase.storage.from("workspace-files").createSignedUploadUrl(path);
      if (error) throw error;
      const { data: publicData } = supabase.storage.from("workspace-files").getPublicUrl(path);
      return json({ path, token: data.token, url: publicData.publicUrl });
    }
    if (body.action === "save") {
      const board = body.board;
      if (!board || !Array.isArray(board.items) || board.items.length > 1000 || !Array.isArray(board.strokes) || board.strokes.length > 5000) return json({ error: "Invalid board data" }, 400);
      const revision = Number(record.revision || 0) + 1;
      board.revision = revision;
      board.updatedAt = new Date().toISOString();
      const { data, error } = await supabase.from("workspace_boards").update({ revision, updated_at: board.updatedAt, data: board, lock_expires_at: expiresAt }).eq("id", id).eq("lock_token", lockToken).gt("lock_expires_at", nowIso).select("revision,updated_at").maybeSingle();
      if (error) throw error;
      if (!data) return json({ error: "編集権が失われたため保存できませんでした", lockLost: true }, 423);
      return json({ ok: true, revision: data.revision, updatedAt: data.updated_at, expiresAt });
    }
    if (body.action === "update_access") {
      const data = { ...record.data, access: { ...access, viewerPasscodeRequired: body.viewerPasscodeRequired === true, adminPasscodeRequired: body.adminPasscodeRequired === true } }, update: Record<string, unknown> = { data, lock_expires_at: expiresAt };
      if (typeof body.viewerPasscode === "string" && body.viewerPasscode.length >= 4) update.viewer_hash = await sha256(body.viewerPasscode);
      if (typeof body.adminPassword === "string" && body.adminPassword.length >= 8) update.admin_hash = await sha256(body.adminPassword);
      const { error } = await supabase.from("workspace_boards").update(update).eq("id", id).eq("lock_token", lockToken);
      if (error) throw error;
      return json({ ok: true, access: data.access });
    }
    if (body.action === "delete" && typeof body.path === "string") {
      if (!body.path.startsWith(id + "/")) return json({ error: "Invalid path" }, 400);
      const { error } = await supabase.storage.from("workspace-files").remove([body.path]);
      if (error) throw error;
      return json({ ok: true });
    }
    return json({ error: "Unknown action" }, 400);
  } catch (error) {
    console.error("[workspace-admin]", error);
    return json({ error: error instanceof Error ? error.message : "Server error" }, 500);
  }
});
