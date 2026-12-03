-- Workspace Board: database table and file storage.
-- Run once in the Supabase dashboard (SQL Editor). The Edge Functions use the service-role key,
-- so the table needs no public policies: Row Level Security stays on and blocks direct browser access.

create table if not exists public.workspace_boards (
  id              text primary key,             -- board id (UUID made by the browser)
  revision        integer     not null default 1,
  updated_at      timestamptz not null default now(),
  data            jsonb       not null default '{}'::jsonb,  -- title, icon, items, strokes, access, deletedAt
  viewer_hash     text,                         -- SHA-256 of the viewer passcode
  admin_hash      text,                         -- SHA-256 of the admin password
  lock_token      text,                         -- who is editing right now (one editor at a time)
  lock_editor     text,
  lock_client_id  text,
  lock_expires_at timestamptz
);

alter table public.workspace_boards enable row level security;

-- Uploaded files and their preview images. Public so that boards can show them by URL;
-- uploads only happen through signed URLs issued by the workspace-admin function.
insert into storage.buckets (id, name, public)
values ('workspace-files', 'workspace-files', true)
on conflict (id) do nothing;
