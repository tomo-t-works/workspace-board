import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

// Read-only access to one board.
//   body {action:"access"}  -> which passcodes the entrance asks for, plus the board's name and icon (no contents)
//   body {}                 -> the whole board for viewing; needs header x-view-passcode when a viewer passcode is set
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "content-type, x-view-passcode, x-board-id, apikey, authorization",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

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
  let body;
  try { body = (await req.json()) ?? {}; } catch { body = {}; }

  const { data: record, error } = await supabase.from("workspace_boards")
    .select("data,revision,updated_at,viewer_hash").eq("id", id).single();
  if (error || !record) return json({ error: "ボードが見つかりません" }, 404);
  const stored = record.data?.access ?? {};
  const access = { viewerPasscodeRequired: stored.viewerPasscodeRequired === true, adminPasscodeRequired: stored.adminPasscodeRequired === true };

  if (body.action === "access") {
    const data = record.data ?? {};
    return json({ ...access, branding: { title: data.title || "名称未設定", iconText: data.iconText || "資", iconColor: data.iconColor || "#203c38" } });
  }

  if (access.viewerPasscodeRequired && await sha256(req.headers.get("x-view-passcode") ?? "") !== record.viewer_hash) {
    await new Promise((resolve) => setTimeout(resolve, 1000));
    return json({ error: "閲覧パスコードが違います" }, 401);
  }
  return json({ board: record.data, revision: record.revision, updatedAt: record.updated_at, access });
});
