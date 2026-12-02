// GET /api/keep-alive — called once a day by the Vercel cron in vercel.json.
// Supabase's free plan pauses a project after 7 days without activity, which takes the boards offline.
// Reading the board list touches the database, so a daily call keeps the project awake.
const CLOUD_URL = 'https://tpaixogmkgwjkitgrbnl.supabase.co';
const CLOUD_KEY = 'sb_publishable_V1DMfmMr6CUXMHyMFcf2wA_rL4bUfFv';

module.exports = async (req, res) => {
  try {
    const response = await fetch(`${CLOUD_URL}/functions/v1/workspace-list`, {
      method: 'POST',
      headers: { apikey: CLOUD_KEY, 'Content-Type': 'application/json' },
      body: '{}',
      signal: AbortSignal.timeout(20000)
    });
    const { boards } = await response.json().catch(() => ({}));
    res.setHeader('Cache-Control', 'no-store');
    res.status(response.ok ? 200 : 502).json({ ok: response.ok, status: response.status, boards: Array.isArray(boards) ? boards.length : null, at: new Date().toISOString() });
  } catch (error) {
    res.status(502).json({ ok: false, error: String(error?.message || error) });
  }
};
