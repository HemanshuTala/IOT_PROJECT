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
    pairingCode: user.pairingCode || null,
    linkedUserId: user.linkedUserId ? user.linkedUserId.toString() : null,
    linkedUser: linkedUser
      ? { id: linkedUser._id.toString(), name: linkedUser.name, email: linkedUser.email }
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
    const { name, email, password, role } = req.body;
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
    const { email, password, role } = req.body;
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

    let linkedUser = null;
    if (user.linkedUserId) {
      linkedUser = await User.findById(user.linkedUserId);
    }

    const token = signToken(user);
    res.json({ token, user: serializeUser(user, linkedUser) });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/auth/me', authMiddleware, async (req, res) => {
  let linkedUser = null;
  if (req.user.linkedUserId) {
    linkedUser = await User.findById(req.user.linkedUserId);
  }
  res.json({ user: serializeUser(req.user, linkedUser) });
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

// User App sends image to vikhyatk/moondream1 via Backend
app.post('/api/vision/describe', authMiddleware, async (req, res) => {
  try {
    const {
      imageBase64,
      prompt = 'Describe what is ahead for a person walking, including doors, stairs, vehicles, or people.',
      hfUrl,
      hfToken,
    } = req.body;

    if (!imageBase64) {
      return res.status(400).json({ error: 'imageBase64 is required.' });
    }

    const imageBuffer = Buffer.from(imageBase64, 'base64');
    const customSpace = (hfUrl || process.env.MOONDREAM_SPACE_URL || '').trim();
    const apiUrl = customSpace || process.env.HF_API_URL || 'https://router.huggingface.co/hf-inference/models/vikhyatk/moondream1';
    const token = (hfToken || process.env.HF_TOKEN || '').trim();

    const headers = {};
    if (token) headers['Authorization'] = `Bearer ${token}`;

    let response;
    if (customSpace && !apiUrl.includes('huggingface.co/hf-inference') && !apiUrl.includes('api-inference.huggingface.co')) {
      // Custom Colab/HF Space JSON endpoint (e.g. FastAPI or Gradio)
      headers['Content-Type'] = 'application/json';
      response = await fetch(apiUrl, {
        method: 'POST',
        headers,
        body: JSON.stringify({
          image: imageBase64,
          prompt,
          data: [`data:image/jpeg;base64,${imageBase64}`, prompt],
        }),
      });
    } else {
      // Hugging Face Inference API for vikhyatk/moondream1
      headers['Content-Type'] = 'image/jpeg';
      response = await fetch(apiUrl, {
        method: 'POST',
        headers,
        body: imageBuffer,
      });
    }

    if (response.status === 503) {
      return res.status(503).json({
        error: 'Moondream1 model is warming up on Hugging Face. Please retry in a few seconds.',
      });
    }

    const rawText = await response.text();
    if (!response.ok) {
      return res.status(response.status).json({
        error: `Hugging Face error (${response.status}): ${rawText.slice(0, 200)}`,
      });
    }

    let parsedText = rawText;
    try {
      const json = JSON.parse(rawText);
      parsedText = extractTextFromHf(json) || rawText;
    } catch (_) {}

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
          const updated = {
            ...prev,
            sensor: msg.sensor || prev.sensor || null,
            caption: msg.caption || prev.caption || '',
            imageBase64: msg.imageBase64 || prev.imageBase64 || null,
            timestamp: msg.timestamp || new Date().toISOString(),
          };
          liveStates.set(userId, updated);

          if (msg.alertMessage) {
            await Alert.create({
              userId: user._id,
              message: msg.alertMessage,
              caption: updated.caption || '',
            });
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
