// GET /link-preview?url=https://...  -> { finalUrl, title, description, image, siteName, embeddable }
// Vercel version of the endpoint in .claude/serve.ps1: reads the page's OGP tags and whether it allows
// being shown in an iframe. Same-origin pages only; local/private addresses are refused on every redirect.
const dns = require('node:dns').promises;
const net = require('node:net');

function privateIp(ip) {
  if (net.isIPv6(ip)) {
    const v = ip.toLowerCase();
    if (v.startsWith('::ffff:')) return privateIp(v.slice(7));
    return v === '::1' || v === '::' || v.startsWith('fc') || v.startsWith('fd') || v.startsWith('fe80');
  }
  const [a, b] = ip.split('.').map(Number);
  return a === 0 || a === 10 || a === 127 || (a === 100 && b >= 64 && b <= 127) || (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) || (a === 192 && b === 168);
}

async function isPublic(url) {
  if (!/^https?:$/.test(url.protocol)) return false;
  const host = url.hostname.replace(/^\[|\]$/g, '');
  const addrs = net.isIP(host) ? [{ address: host }] : await dns.lookup(host, { all: true }).catch(() => []);
  return addrs.length > 0 && !addrs.some(a => privateIp(a.address));
}

async function readHead(res, limit = 524288) {
  const chunks = [];
  let size = 0;
  const reader = res.body.getReader();
  while (size < limit) {
    const { done, value } = await reader.read();
    if (done) break;
    chunks.push(value);
    size += value.length;
  }
  reader.cancel().catch(() => {});
  return Buffer.concat(chunks).subarray(0, limit);
}

const decodeEntities = s => s.replace(/&(#x[\da-f]+|#\d+|amp|lt|gt|quot|apos|#39|nbsp);/gi, (m, e) => {
  const k = e.toLowerCase();
  if (k[0] === '#') return String.fromCodePoint(k[1] === 'x' ? parseInt(k.slice(2), 16) : parseInt(k.slice(1), 10));
  return { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ' }[k] ?? m;
}).trim();

module.exports = async (req, res) => {
  if (req.headers['sec-fetch-site'] !== 'same-origin') return res.status(403).end();
  let url;
  try { url = new URL(String(req.query.url || '')); } catch { return res.status(400).end(); }
  let response;
  try {
    for (let hop = 0; ; hop++) {
      if (hop > 5 || !(await isPublic(url))) return res.status(400).end();
      response = await fetch(url, {
        redirect: 'manual',
        signal: AbortSignal.timeout(8000),
        headers: { 'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36', 'Accept-Language': 'ja,en;q=0.8' }
      });
      const location = response.headers.get('location');
      if (response.status >= 300 && response.status < 400 && location) { url = new URL(location, url); continue; }
      break;
    }
  } catch { return res.status(502).end(); }

  const xfo = response.headers.get('x-frame-options');
  const csp = response.headers.get('content-security-policy') || '';
  let embeddable = !xfo;
  const ancestors = csp.match(/frame-ancestors\s+([^;]*)/i);
  if (ancestors && !/(^|\s)\*(\s|$)/.test(ancestors[1])) embeddable = false;
  const info = { finalUrl: url.href, embeddable, title: '', description: '', image: '', siteName: '' };

  const type = response.headers.get('content-type') || '';
  if (response.ok && (!type || /html/i.test(type))) {
    const buf = await readHead(response);
    const ascii = buf.toString('latin1');
    const charset = (type.match(/charset=["']?([\w-]+)/i) || ascii.match(/<meta[^>]+charset=["']?([\w-]+)/i) || [])[1] || 'utf-8';
    let html;
    try { html = new TextDecoder(charset).decode(buf); } catch { html = new TextDecoder().decode(buf); }
    const meta = {};
    for (const [tag] of html.matchAll(/<meta\s[^>]*>/gi)) {
      const key = (tag.match(/(?:property|name)\s*=\s*["']([^"']+)["']/i) || [])[1]?.toLowerCase();
      const content = (tag.match(/content\s*=\s*"([^"]*)"/i) || tag.match(/content\s*=\s*'([^']*)'/i) || [])[1];
      if (key && content != null && !(key in meta)) meta[key] = decodeEntities(content);
    }
    const titleTag = decodeEntities((html.match(/<title[^>]*>([\s\S]*?)<\/title>/i) || [])[1] || '');
    info.title = meta['og:title'] || meta['twitter:title'] || titleTag;
    info.description = meta['og:description'] || meta['twitter:description'] || meta.description || '';
    const image = meta['og:image'] || meta['twitter:image'];
    if (image) { try { info.image = new URL(image, url).href; } catch {} }
    info.siteName = meta['og:site_name'] || '';
  }
  res.setHeader('Cache-Control', 'public, s-maxage=86400');
  res.status(200).json(info);
};
