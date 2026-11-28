require('dotenv').config();
const http = require('http');
const express = require('express');
const cors = require('cors');
const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { WebSocketServer } = require('ws');
const User = require('./models/User');
const Alert = require('./models/Alert');

const app = express();
app.use(cors());
app.use(express.json({ limit: '15mb' }));

const PORT = process.env.PORT || 5000;
const JWT_SECRET = process.env.JWT_SECRET || 'vision_assist_secret';

// In-memory latest live state per blind userId
const liveStates = new Map();
// Connected WebSocket clients: Map<userId, Set<{ ws, role, linkedUserId }>>
const userSockets = new Map();
const parentSockets = new Map();

function generatePairingCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let code = '';
  for (let i = 0; i < 6; i++) {
    code += chars[Math.floor(Math.random() * chars.length)];
  }
  return code;
}

function signToken(user) {
  return jwt.sign(
    { id: user._id.toString(), role: user.role, email: user.email },
    JWT_SECRET,
    { expiresIn: '30d' }
  );
}

async function authMiddleware(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Unauthorized' });
  try {
    const decoded = jwt.verify(token, JWT_SECRET);
    const user = await User.findById(decoded.id);
    if (!user) return res.status(401).json({ error: 'User not found' });
    req.user = user;
    next();
  } catch (err) {
    return res.status(401).json({ error: 'Invalid token' });
  }
}

function serializeUser(user, linkedUser = null) {
  return {
    id: user._id.toString(),
    name: user.name,
    email: user.email,
    role: user.role,
    phone: user.phone || '',
    pairingCode: user.pairingCode || null,
    linkedUserId: user.linkedUserId ? user.linkedUserId.toString() : null,
    linkedUser: linkedUser
      ? {
          id: linkedUser._id.toString(),
          name: linkedUser.name,
          email: linkedUser.email,
          phone: linkedUser.phone || '',
        }
      : null,
  };
}

function broadcastToParents(userId, payload) {
  const parents = parentSockets.get(userId.toString());
  if (!parents) return;
  const raw = JSON.stringify(payload);
  for (const ws of parents) {
    if (ws.readyState === 1) {
      ws.send(raw);
    }
  }
}

const lastTwilioSent = new Map();

function normalizePhone(raw) {
  const cleaned = String(raw || '').replace(/[\s\-()]/g, '');
  if (!cleaned) return '';
  if (cleaned.startsWith('+')) return cleaned;
  if (/^\d{10}$/.test(cleaned)) return `+91${cleaned}`;
  return `+${cleaned}`;
}

async function sendTwilioAlert(user, alertMessage, overridePhone = '', location = null, caption = '') {
  const uid = user._id.toString();
  const now = Date.now();
  if (now - (lastTwilioSent.get(uid) || 0) < 3000) return;
  lastTwilioSent.set(uid, now);

  const sid = (process.env.TWILIO_ACCOUNT_SID || '').trim();
  const token = (process.env.TWILIO_AUTH_TOKEN || '').trim();
  const fromNumber = normalizePhone(process.env.TWILIO_FROM_NUMBER || '');
  if (!sid || !token || !fromNumber) {
    console.log('[Twilio] Skipping SMS/Call — set TWILIO_FROM_NUMBER in backend/.env');
    return;
  }

  const parents = await User.find({ role: 'parent', linkedUserId: user._id }).lean();
  const userOwnPhone = normalizePhone(user.phone || '');
  const targets = new Set();
  for (const p of parents) {
    const n = normalizePhone(p.phone);
    if (n && n !== userOwnPhone) targets.add(n);
  }
  // Only fall back to overridePhone / env if no linked parent phone was found
  if (targets.size === 0) {
    const ov = normalizePhone(overridePhone);
    if (ov && ov !== userOwnPhone) targets.add(ov);
    const envTo = normalizePhone(process.env.TWILIO_TO_NUMBER || '');
    if (envTo && envTo !== userOwnPhone) targets.add(envTo);
  }

  if (targets.size === 0) {
    console.log('[Twilio] No parent/emergency phone number configured.');
    return;
  }

  const auth = Buffer.from(`${sid}:${token}`).toString('base64');
  const locLine =
    location && location.mapsUrl
      ? `\nLocation: ${location.mapsUrl}`
      : '';
  const sceneLine = caption && caption.trim() ? `\nScene: ${caption.trim()}` : '';
  const smsBody = `[Vision Assist] ${user.name}: ${alertMessage}${sceneLine}${locLine}`;

  const safeText = `${user.name} triggered an emergency alert. ${alertMessage}`
    .replace(/[<>&"]/g, ' ');
  const safeScene = caption && caption.trim()
    ? ` Last camera view: ${caption.trim().replace(/[<>&"]/g, ' ')}.`
    : '';
  const locSpeech =
    location && location.lat != null && location.lng != null
      ? ` Location latitude ${Number(location.lat).toFixed(4)}, longitude ${Number(location.lng).toFixed(4)}.`
      : ' Location unavailable.';
  const voiceUrl = `https://twimlets.com/message?${new URLSearchParams({
    'Message[0]': `${safeText}.${safeScene}${locSpeech} Open the Vision Assist Parent app for the Google Maps link and last 4 camera photos.`,
  }).toString()}`;

  const results = [];
  for (const to of targets) {
    try {
      let smsRes = await fetch(`https://api.twilio.com/2010-04-01/Accounts/${sid}/Messages.json`, {
        method: 'POST',
        headers: {
          Authorization: `Basic ${auth}`,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: new URLSearchParams({ From: fromNumber, To: to, Body: smsBody }).toString(),
      });
      let smsText = await smsRes.text();
      if (smsRes.status === 400 && smsText.includes('572006')) {
        // Twilio Trial only allows predefined template names
        smsRes = await fetch(`https://api.twilio.com/2010-04-01/Accounts/${sid}/Messages.json`, {
          method: 'POST',
          headers: {
            Authorization: `Basic ${auth}`,
            'Content-Type': 'application/x-www-form-urlencoded',
          },
          body: new URLSearchParams({ From: fromNumber, To: to, Body: 'sms_appointment_reminders' }).toString(),
        });
        smsText = await smsRes.text();
      }
      console.log(`[Twilio SMS -> ${to}] ${smsRes.status}: ${smsText.slice(0, 140)}`);
      results.push({ to, type: 'sms', status: smsRes.status });
    } catch (err) {
      console.error(`[Twilio SMS -> ${to}] Error:`, err.message);
      results.push({ to, type: 'sms', error: err.message });
    }

    try {
      const callRes = await fetch(`https://api.twilio.com/2010-04-01/Accounts/${sid}/Calls.json`, {
        method: 'POST',
        headers: {
          Authorization: `Basic ${auth}`,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: new URLSearchParams({ From: fromNumber, To: to, Url: voiceUrl }).toString(),
      });
      const callText = await callRes.text();
      console.log(`[Twilio CALL -> ${to}] ${callRes.status}: ${callText.slice(0, 140)}`);
      results.push({ to, type: 'call', status: callRes.status });
    } catch (err) {
      console.error(`[Twilio CALL -> ${to}] Error:`, err.message);
      results.push({ to, type: 'call', error: err.message });
    }
  }
  return results;
}

async function sendNtfyAlert(user, alertMessage, location = null, caption = '') {
  const topic = `vision-assist-${user.pairingCode || user._id.toString().slice(-6)}`;
  const locLine = location && location.mapsUrl ? `\nMap: ${location.mapsUrl}` : '';
  const sceneLine = caption && caption.trim() ? `\nScene: ${caption.trim()}` : '';
  const headers = {
    Title: `Vision Assist Alert: ${user.name}`,
    Priority: 'urgent',
    Tags: 'rotating_light,sos',
  };
  if (location && location.mapsUrl) {
    headers['Click'] = location.mapsUrl;
    headers['Actions'] = `view, Open Google Maps, ${location.mapsUrl}`;
  }
  try {
    const res = await fetch(`https://ntfy.sh/${topic}`, {
      method: 'POST',
      headers,
      body: `${alertMessage}${sceneLine}${locLine}`,
    });
    console.log(`[ntfy -> ${topic}] ${res.status}`);
  } catch (err) {
    console.error(`[ntfy -> ${topic}] Error:`, err.message);
  }
}

function extractTextFromHf(data) {
  if (!data) return '';
  if (typeof data === 'string') return data.trim();
  if (Array.isArray(data)) {
    if (data.length === 0) return '';
    if (data[0] && typeof data[0] === 'object' && data[0].label) {
      return `${data[0].label} (${Math.round((data[0].score || 0) * 100)}%)`;
    }
    return extractTextFromHf(data[0]);
  }
  if (typeof data === 'object') {
    for (const key of ['generated_text', 'caption', 'description', 'answer', 'text', 'result', 'output', 'data']) {
      if (data[key] != null) {
        const found = extractTextFromHf(data[key]);
        if (found) return found;
      }
    }
  }
  return '';
}

app.get('/health', (req, res) => {
  res.json({
    ok: true,
    model: process.env.HF_MODEL || 'vikhyatk/moondream1',
    dbConnected: mongoose.connection.readyState === 1,
  });
});

// Register User or Parent
app.post('/api/auth/register', async (req, res) => {
  try {
    const { name, email, password, role, phone } = req.body;
    if (!name || !email || !password || !['user', 'parent'].includes(role)) {
      return res.status(400).json({ error: 'Name, email, password, and role (user/parent) are required.' });
    }

    const existing = await User.findOne({ email: email.toLowerCase().trim() });
    if (existing) {
      return res.status(409).json({ error: 'An account with this email already exists.' });
    }

    const passwordHash = await bcrypt.hash(password, 10);
    let pairingCode;
    if (role === 'user') {
      pairingCode = generatePairingCode();
      while (await User.findOne({ pairingCode })) {
        pairingCode = generatePairingCode();
      }
    }

    const user = await User.create({
      name: name.trim(),
      email: email.toLowerCase().trim(),
      passwordHash,
      role,
      phone: (phone || '').trim(),
      ...(pairingCode ? { pairingCode } : {}),
    });

    const token = signToken(user);
    res.status(201).json({ token, user: serializeUser(user) });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Login User or Parent
app.post('/api/auth/login', async (req, res) => {
  try {
    const { email, password, role, phone } = req.body;
    if (!email || !password) {
      return res.status(400).json({ error: 'Email and password are required.' });
    }

    const user = await User.findOne({ email: email.toLowerCase().trim() });
    if (!user) {
      return res.status(401).json({ error: 'Invalid email or password.' });
    }
    if (role && user.role !== role) {
      return res.status(403).json({ error: `This account is registered as '${user.role}', not '${role}'.` });
    }

    const ok = await bcrypt.compare(password, user.passwordHash);
    if (!ok) {
      return res.status(401).json({ error: 'Invalid email or password.' });
    }

    if (phone && phone.trim()) {
      user.phone = phone.trim();
      await user.save();
    }

    let linkedUser = null;
    if (user.linkedUserId) {
      linkedUser = await User.findById(user.linkedUserId);
    }
    let linkedParentPhone = '';
    if (user.role === 'user') {
      const parent = await User.findOne({ role: 'parent', linkedUserId: user._id, phone: { $ne: '' } }).lean();
      linkedParentPhone = parent?.phone || '';
    }

    const token = signToken(user);
    res.json({ token, user: { ...serializeUser(user, linkedUser), linkedParentPhone } });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/auth/me', authMiddleware, async (req, res) => {
  let linkedUser = null;
  if (req.user.linkedUserId) {
    linkedUser = await User.findById(req.user.linkedUserId);
  }
  let linkedParentPhone = '';
  if (req.user.role === 'user') {
    const parent = await User.findOne({ role: 'parent', linkedUserId: req.user._id, phone: { $ne: '' } }).lean();
    linkedParentPhone = parent?.phone || '';
  }
  res.json({ user: { ...serializeUser(req.user, linkedUser), linkedParentPhone } });
});

// Parent links to Blind User via pairingCode or email
app.post('/api/parent/link', authMiddleware, async (req, res) => {
  try {
    if (req.user.role !== 'parent') {
      return res.status(403).json({ error: 'Only parent accounts can link to a user.' });
    }

    const { pairingCode, userEmail } = req.body;
    let targetUser = null;
    if (pairingCode && pairingCode.trim()) {
      targetUser = await User.findOne({
        role: 'user',
        pairingCode: pairingCode.trim().toUpperCase(),
      });
    } else if (userEmail && userEmail.trim()) {
      targetUser = await User.findOne({
        role: 'user',
        email: userEmail.toLowerCase().trim(),
      });
    }

    if (!targetUser) {
      return res.status(404).json({ error: 'Blind user not found. Check the pairing code or email.' });
    }

    req.user.linkedUserId = targetUser._id;
    await req.user.save();

    res.json({ user: serializeUser(req.user, targetUser) });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// User App sends reliable HTTP alert (SOS or Fall) to Parent + MongoDB
app.post('/api/user/alert', authMiddleware, async (req, res) => {
  try {
    if (req.user.role !== 'user') {
      return res.status(403).json({ error: 'Only user accounts can send alerts.' });
    }
    const { alertMessage, caption, sensor, imageBase64, recentImages, location, emergencyPhone } = req.body;
    if (!alertMessage) {
      return res.status(400).json({ error: 'alertMessage is required.' });
    }

    const frames5 = Array.isArray(recentImages) ? recentImages.slice(-5) : [];
    const userId = req.user._id.toString();
    const prev = liveStates.get(userId) || {};
    const updated = {
      ...prev,
      sensor: sensor || prev.sensor || null,
      caption: caption || prev.caption || '',
      imageBase64: imageBase64 || prev.imageBase64 || null,
      recentImages: frames5.length > 0 ? frames5 : (prev.recentImages || []),
      location: location || prev.location || null,
      timestamp: new Date().toISOString(),
    };
    liveStates.set(userId, updated);

    const savedAlert = await Alert.create({
      userId: req.user._id,
      message: alertMessage,
      caption: updated.caption || '',
      location: location || undefined,
      recentImages: frames5,
    });

    broadcastToParents(userId, {
      type: 'alert',
      ...updated,
      alertMessage,
    });

    const [twilio] = await Promise.all([
      sendTwilioAlert(req.user, alertMessage, emergencyPhone || '', location || null, updated.caption || '').catch((e) => [{ error: e.message }]),
      sendNtfyAlert(req.user, alertMessage, location || null, updated.caption || '').catch(() => {}),
    ]);

    res.status(201).json({ ok: true, alert: savedAlert, twilio });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Parent fetches latest state + alert history
app.get('/api/parent/status', authMiddleware, async (req, res) => {
  try {
    if (req.user.role !== 'parent') {
      return res.status(403).json({ error: 'Parent role required.' });
    }
    if (!req.user.linkedUserId) {
      return res.json({ linked: false, state: null, alerts: [] });
    }

    const targetId = req.user.linkedUserId.toString();
    const state = liveStates.get(targetId) || null;
    const alerts = await Alert.find({ userId: req.user.linkedUserId })
      .sort({ createdAt: -1 })
      .limit(20)
      .lean();

    res.json({ linked: true, state, alerts });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ── Gradio Space helpers ───────────────────────────────────────────────────
const MOONDREAM_SPACE = 'https://vikhyatk-moondream1.hf.space';

async function callMoondreamGradio(imageBuffer, prompt) {
  const crypto = require('crypto');
  const sessionHash = crypto.randomBytes(8).toString('hex');

  // 1. Upload image
  const { FormData, Blob } = await import('node-fetch').then(() => globalThis).catch(() => {
    // node 18+ has FormData built-in
    return globalThis;
  });

  // Build multipart using raw boundary (works in Node 18+)
  const boundary = '----FormBoundary' + crypto.randomBytes(8).toString('hex');
  const filename = 'frame.jpg';
  const pre = Buffer.from(
    `--${boundary}\r\nContent-Disposition: form-data; name="files"; filename="${filename}"\r\nContent-Type: image/jpeg\r\n\r\n`
  );
  const post = Buffer.from(`\r\n--${boundary}--\r\n`);
  const body = Buffer.concat([pre, imageBuffer, post]);

  const uploadRes = await fetch(`${MOONDREAM_SPACE}/upload`, {
    method: 'POST',
    headers: { 'Content-Type': `multipart/form-data; boundary=${boundary}` },
    body,
  });
  if (!uploadRes.ok) {
    const t = await uploadRes.text();
    throw new Error(`Upload failed ${uploadRes.status}: ${t.slice(0, 200)}`);
  }
  const uploadedPaths = await uploadRes.json(); // e.g. ["/tmp/gradio/.../frame.jpg"]
  const uploadedPath = Array.isArray(uploadedPaths) ? uploadedPaths[0] : uploadedPaths;

  // 2. Queue join
  const joinRes = await fetch(`${MOONDREAM_SPACE}/queue/join`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      data: [{ path: uploadedPath, meta: { _type: 'gradio.FileData' } }, prompt],
      fn_index: 0,
      session_hash: sessionHash,
    }),
  });
  if (!joinRes.ok) {
    const t = await joinRes.text();
    throw new Error(`Queue join failed ${joinRes.status}: ${t.slice(0, 200)}`);
  }

  // 3. Poll SSE stream for result
  return new Promise(async (resolve, reject) => {
    const sseRes = await fetch(
      `${MOONDREAM_SPACE}/queue/data?session_hash=${sessionHash}`,
      { headers: { Accept: 'text/event-stream' } }
    );
    if (!sseRes.ok) {
      return reject(new Error(`SSE stream failed ${sseRes.status}`));
    }

    let buffer = '';
    const timeout = setTimeout(() => reject(new Error('Moondream timeout after 60s')), 60000);

    for await (const chunk of sseRes.body) {
      buffer += Buffer.from(chunk).toString('utf8');
      const lines = buffer.split('\n');
      buffer = lines.pop(); // keep incomplete line
      for (const line of lines) {
        if (!line.startsWith('data:')) continue;
        try {
          const evt = JSON.parse(line.slice(5).trim());
          if (evt.msg === 'process_completed') {
            clearTimeout(timeout);
            const output = evt.output?.data?.[0];
            if (typeof output === 'string') return resolve(output.trim());
            return resolve(JSON.stringify(output));
          }
          if (evt.msg === 'queue_full') {
            clearTimeout(timeout);
            return reject(new Error('Moondream queue is full — retry in a moment'));
          }
        } catch (_) {}
      }
    }
    clearTimeout(timeout);
    reject(new Error('SSE stream ended without result'));
  });
}

// User App sends image to vikhyatk/moondream1 via Backend (Gradio Space)
app.post('/api/vision/describe', authMiddleware, async (req, res) => {
  try {
    const {
      imageBase64,
      prompt = 'Describe what is directly in front of the camera in 1 short sentence, focusing on obstacles, objects, people, doors, or stairs.',
    } = req.body;

    if (!imageBase64) {
      return res.status(400).json({ error: 'imageBase64 is required.' });
    }

    const imageBuffer = Buffer.from(imageBase64, 'base64');

    let parsedText;
    try {
      parsedText = await callMoondreamGradio(imageBuffer, prompt);
    } catch (modelErr) {
      return res.status(503).json({ error: `Moondream error: ${modelErr.message}` });
    }

    const userId = req.user._id.toString();
    const prev = liveStates.get(userId) || {};
    const updated = {
      ...prev,
      caption: parsedText,
      imageBase64,
      timestamp: new Date().toISOString(),
    };
    liveStates.set(userId, updated);
    broadcastToParents(userId, { type: 'state', ...updated });

    res.json({ text: parsedText });
  } catch (err) {
    res.status(500).json({ error: `Vision request failed: ${err.message}` });
  }
});

const server = http.createServer(app);
const wss = new WebSocketServer({ server, path: '/ws' });

wss.on('connection', async (ws, req) => {
  try {
    const url = new URL(req.url, `http://${req.headers.host}`);
    const token = url.searchParams.get('token');
    if (!token) return ws.close(4001, 'Missing token');

    const decoded = jwt.verify(token, JWT_SECRET);
    const user = await User.findById(decoded.id);
    if (!user) return ws.close(4001, 'User not found');

    const userId = user._id.toString();

    if (user.role === 'user') {
      if (!userSockets.has(userId)) userSockets.set(userId, new Set());
      userSockets.get(userId).add(ws);

      ws.on('message', async (raw) => {
        try {
          const msg = JSON.parse(raw.toString());
          const prev = liveStates.get(userId) || {};
          const frames5 = Array.isArray(msg.recentImages) ? msg.recentImages.slice(-5) : [];
          const updated = {
            ...prev,
            sensor: msg.sensor || prev.sensor || null,
            caption: msg.caption || prev.caption || '',
            imageBase64: msg.imageBase64 || prev.imageBase64 || null,
            recentImages: frames5.length > 0 ? frames5 : (prev.recentImages || []),
            location: msg.location || prev.location || null,
            timestamp: msg.timestamp || new Date().toISOString(),
          };
          liveStates.set(userId, updated);

          if (msg.alertMessage) {
            await Alert.create({
              userId: user._id,
              message: msg.alertMessage,
              caption: updated.caption || '',
              location: msg.location || undefined,
              recentImages: frames5,
            });
            sendTwilioAlert(user, msg.alertMessage, msg.emergencyPhone || '', msg.location || null, updated.caption || '').catch(() => {});
            sendNtfyAlert(user, msg.alertMessage, msg.location || null, updated.caption || '').catch(() => {});
          }

          broadcastToParents(userId, {
            type: msg.alertMessage ? 'alert' : 'state',
            ...updated,
            ...(msg.alertMessage ? { alertMessage: msg.alertMessage } : {}),
          });
        } catch (_) {}
      });

      ws.on('close', () => {
        userSockets.get(userId)?.delete(ws);
      });
    } else if (user.role === 'parent') {
      const targetId = user.linkedUserId ? user.linkedUserId.toString() : null;
      if (targetId) {
        if (!parentSockets.has(targetId)) parentSockets.set(targetId, new Set());
        parentSockets.get(targetId).add(ws);

        const existingState = liveStates.get(targetId);
        if (existingState) {
          ws.send(JSON.stringify({ type: 'state', ...existingState }));
        }
      }

      ws.on('close', () => {
        if (targetId) parentSockets.get(targetId)?.delete(ws);
      });
    }
  } catch (_) {
    ws.close(4001, 'Invalid token');
  }
});

mongoose
  .connect(process.env.MONGODB_URI)
  .then(() => {
    console.log('Connected to MongoDB Atlas');
    server.listen(PORT, '0.0.0.0', () => {
      console.log(`Vision Assist backend listening on http://0.0.0.0:${PORT}`);
    });
  })
  .catch((err) => {
    console.error('MongoDB connection failed:', err.message);
    process.exit(1);
  });
