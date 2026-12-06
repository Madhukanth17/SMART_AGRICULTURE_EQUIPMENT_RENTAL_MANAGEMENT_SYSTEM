import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import makeWASocket, {
  Browsers,
  DisconnectReason,
  fetchLatestBaileysVersion,
  useMultiFileAuthState,
} from '@whiskeysockets/baileys';
import pino from 'pino';
import QRCode from 'qrcode';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const AUTH_DIR = path.join(__dirname, 'auth_info');
const PORT = Number(process.env.PORT || 3005);

let sock = null;
let isConnected = false;
let connectedPhone = '';
let latestQrDataUrl = '';
let connectionStatus = 'Initializing WhatsApp connection...';

function cleanIndianJid(rawPhone) {
  let digits = String(rawPhone || '').replace(/\D/g, '');
  if (digits.length === 10) {
    digits = `91${digits}`;
  }
  return `${digits}@s.whatsapp.net`;
}

async function connectToWhatsApp() {
  const { state, saveCreds } = await useMultiFileAuthState(AUTH_DIR);
  const { version } = await fetchLatestBaileysVersion();

  sock = makeWASocket({
    version,
    logger: pino({ level: 'silent' }),
    auth: state,
    browser: Browsers.windows('AgriRental'),
    printQRInTerminal: false,
  });

  sock.ev.on('creds.update', saveCreds);

  sock.ev.on('connection.update', async (update) => {
    const { connection, lastDisconnect, qr } = update;

    if (qr) {
      latestQrDataUrl = await QRCode.toDataURL(qr, { width: 280, margin: 2 });
      connectionStatus = 'Scan the QR code below with WhatsApp -> Linked Devices';
      const terminalQr = await QRCode.toString(qr, { type: 'terminal', small: true });
      console.log('\n==================================================');
      console.log('Scan this QR in WhatsApp (or open http://localhost:' + PORT + ')');
      console.log('==================================================');
      console.log(terminalQr);
    }

    if (connection === 'open') {
      isConnected = true;
      latestQrDataUrl = '';
      connectedPhone = (sock.user?.id || '').split(':')[0].split('@')[0];
      connectionStatus = `Connected to WhatsApp (+${connectedPhone})`;
      console.log(`✅ AgriRental WhatsApp Bridge CONNECTED (+${connectedPhone})`);
    } else if (connection === 'close') {
      isConnected = false;
      const statusCode = lastDisconnect?.error?.output?.statusCode;
      const loggedOut = statusCode === DisconnectReason.loggedOut;
      console.log(`⚠️ WhatsApp connection closed (code=${statusCode}). Reconnecting...`);

      if (loggedOut) {
        connectionStatus = 'Logged out. Generating new QR code...';
        fs.rmSync(AUTH_DIR, { recursive: true, force: true });
      } else {
        connectionStatus = 'Reconnecting to WhatsApp...';
      }
      setTimeout(connectToWhatsApp, 2000);
    }
  });
}

function sendJson(res, statusCode, payload) {
  res.writeHead(statusCode, {
    'Content-Type': 'application/json',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
  });
  res.end(JSON.stringify(payload));
}

function renderStatusHtml() {
  const autoRefresh = isConnected ? '' : '<meta http-equiv="refresh" content="3">';
  const qrBlock = latestQrDataUrl
    ? `<img src="${latestQrDataUrl}" alt="WhatsApp QR Code" style="border:6px solid #1B5E20;border-radius:16px;background:#fff;padding:8px;" />`
    : '';

  return `<!doctype html>
<html>
<head>
  <meta charset="utf-8" />
  ${autoRefresh}
  <title>AgriRental WhatsApp Bridge</title>
  <style>
    body { font-family: system-ui, -apple-system, sans-serif; background: #f4f7f2; color: #1b2e1b; display: flex; align-items: center; justify-content: center; min-height: 100vh; margin: 0; }
    .card { background: #fff; padding: 28px 32px; border-radius: 20px; box-shadow: 0 10px 30px rgba(0,0,0,0.08); max-width: 440px; text-align: center; }
    .badge { display: inline-block; padding: 6px 14px; border-radius: 999px; font-weight: 700; font-size: 13px; background: ${isConnected ? '#e8f5e9' : '#fff8e1'}; color: ${isConnected ? '#1b5e20' : '#e65100'}; }
    h1 { margin: 12px 0 6px; font-size: 22px; color: #1b5e20; }
    p { font-size: 14px; line-height: 1.5; color: #444; }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">${isConnected ? 'CONNECTED' : 'WAITING FOR LINK'}</div>
    <h1>AgriRental WhatsApp Bridge</h1>
    <p>${connectionStatus}</p>
    ${qrBlock}
    <p style="font-size:12px;color:#666;margin-top:16px;">
      ${isConnected
        ? 'Instant silent booking alerts are active! Keep this window running in the background during your presentation.'
        : 'Open WhatsApp on your phone → <b>Linked Devices</b> → <b>Link a Device</b> and scan this QR code.'}
    </p>
  </div>
</body>
</html>`;
}

const server = http.createServer((req, res) => {
  if (req.method === 'OPTIONS') {
    res.writeHead(204, {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type',
    });
    res.end();
    return;
  }

  if (req.method === 'GET' && req.url === '/') {
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
    res.end(renderStatusHtml());
    return;
  }

  if (req.method === 'GET' && req.url === '/health') {
    sendJson(res, 200, {
      ok: true,
      connected: isConnected,
      connectedPhone,
      status: connectionStatus,
    });
    return;
  }

  if (req.method === 'POST' && req.url === '/send-whatsapp') {
    let body = '';
    req.on('data', (chunk) => {
      body += chunk;
    });
    req.on('end', async () => {
      try {
        const parsed = JSON.parse(body || '{}');
        const phone = parsed.phone || '';
        const message = parsed.message || '';

        if (!phone || !message) {
          sendJson(res, 400, { success: false, error: 'Missing phone or message' });
          return;
        }
        if (!isConnected || !sock) {
          sendJson(res, 503, {
            success: false,
            error: `WhatsApp bridge not linked yet. Open http://localhost:${PORT} and scan QR.`,
          });
          return;
        }

        const jid = cleanIndianJid(phone);
        await sock.sendMessage(jid, { text: message });
        console.log(`💬 Sent WhatsApp alert to ${jid}`);
        sendJson(res, 200, { success: true, jid });
      } catch (err) {
        console.error('❌ Failed to send WhatsApp:', err);
        sendJson(res, 500, { success: false, error: String(err) });
      }
    });
    return;
  }

  sendJson(res, 404, { error: 'Not found' });
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`🚀 AgriRental WhatsApp Bridge running at http://localhost:${PORT}`);
  connectToWhatsApp().catch((err) => {
    console.error('❌ WhatsApp initialization failed:', err);
  });
});
