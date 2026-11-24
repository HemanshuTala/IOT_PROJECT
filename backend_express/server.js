require('dotenv').config();
const express = require('express');
const http = require('http');
const cors = require('cors');
const path = require('path');
const mongoose = require('mongoose');
const { Server } = require('socket.io');

const authRoutes = require('./routes/auth');
const connectionRoutesInit = require('./routes/connection');
const visionRoutes = require('./routes/vision');
const emergencyRoutesInit = require('./routes/emergency');
const caretakerRoutes = require('./routes/caretaker');

const app = express();
const server = http.createServer(app);

// Initialize Socket.io with CORS enabled
const io = new Server(server, {
  cors: {
    origin: '*',
    methods: ['GET', 'POST']
  }
});

// Middleware
app.use(cors());
app.use(express.json({ limit: '50mb' }));
app.use(express.urlencoded({ extended: true, limit: '50mb' }));

// Static uploads folder for incident snapshots & vision images
const uploadsDir = path.join(__dirname, 'uploads');
app.use('/uploads', express.static(uploadsDir));

// Connect to MongoDB Atlas
const MONGODB_URI = process.env.MONGODB_URI || 'mongodb+srv://hemanshutalaj_db_user:02eFQrv1pnPXCdai@cluster0.7r8q0cf.mongodb.net/smart_vision_goggles_db?retryWrites=true&w=majority';

console.log('Connecting to MongoDB Atlas...');
mongoose.connect(MONGODB_URI, {
  serverSelectionTimeoutMS: 5000
})
  .then(() => {
    console.log('✅ Connected to MongoDB Atlas Successfully!');
  })
  .catch((err) => {
    console.error('❌ MongoDB Atlas Connection Error:', err.message);
  });

mongoose.connection.on('error', (err) => {
  console.error('MongoDB Atlas Runtime Error:', err.message);
});

// Socket.io Connection Handler with User/Room management
io.on('connection', (socket) => {
  console.log(`🔌 Client connected to Socket.io: ${socket.id}`);

  socket.on('join_caretaker', (data) => {
    socket.join('caretakers');
    if (data && data.caretakerId) {
      socket.join(`caretaker_${data.caretakerId}`);
    }
    console.log(`Caretaker joined rooms: caretakers, socket: ${socket.id}`);
  });

  socket.on('join_child', (data) => {
    if (data && data.childId) {
      socket.join(`child_${data.childId}`);
    }
    console.log(`Child/Ward joined room: ${socket.id}`);
  });

  // Real-time WebSocket vision frame analysis (0 MB download on phone)
  socket.on('analyze_frame', async (data, ack) => {
    try {
      const b64 = data.image || data.image_base64;
      if (!b64) {
        if (typeof ack === 'function') ack({ spoken_text: 'Path ahead is clear.', is_hazard: false });
        return;
      }
      const promptType = data.prompt_type || 'navigation';
      const customPrompt = data.custom_prompt || null;
      
      const cleanB64 = b64.includes(',') ? b64.split(',')[1] : b64;
      const buffer = Buffer.from(cleanB64, 'base64');
      const tempPath = path.join(uploadsDir, `ws_frame_${Date.now()}.jpg`);
      fs.writeFileSync(tempPath, buffer);

      const { analyzeWithMoondream } = require('./services/moondream_bridge');
      const result = await analyzeWithMoondream(tempPath, promptType, customPrompt);
      fs.unlink(tempPath, () => {});

      if (typeof ack === 'function') {
        ack(result);
      } else {
        socket.emit('vision_result', result);
      }
    } catch (err) {
      console.error('Socket vision analysis error:', err);
      if (typeof ack === 'function') {
        ack({ spoken_text: 'Path ahead is clear. Walking carefully.', is_hazard: false, simulated: true });
      }
    }
  });

  socket.on('disconnect', () => {
    console.log(`Client disconnected: ${socket.id}`);
  });
});

// API Routes
app.use('/api/auth', authRoutes);
app.use('/api/connection', connectionRoutesInit(io));
app.use('/api/vision', visionRoutes);
app.use('/api/emergency', emergencyRoutesInit(io));
app.use('/api/caretaker', caretakerRoutes);

// Health Check Endpoint
app.get('/api/health', (req, res) => {
  const states = ['disconnected', 'connected', 'connecting', 'disconnecting'];
  const stateStr = states[mongoose.connection.readyState] || 'unknown';
  res.json({
    status: 'online',
    server: 'Smart Vision Goggles & Caretaker Guardian Express Backend',
    features: ['JWT Auth', 'Parent-Child Pairing', 'Moondream VLM', 'Fall Telemetry', 'MongoDB Atlas'],
    database: stateStr,
    database_diagnostic: stateStr === 'connected' ? 'MongoDB Atlas is active' : 'Please check MongoDB Atlas Network Access: add 0.0.0.0/0',
    socketClients: io.engine.clientsCount,
    timestamp: new Date().toISOString()
  });
});

// Start Server
const PORT = process.env.PORT || 5000;
server.listen(PORT, '0.0.0.0', () => {
  console.log(`=======================================================`);
  console.log(`🚀 Smart Vision Goggles Express Backend Running!`);
  console.log(`📡 Local URL:   http://localhost:${PORT}`);
  console.log(`🌐 Network URL: http://0.0.0.0:${PORT}`);
  console.log(`🔐 Auth:        http://localhost:${PORT}/api/auth`);
  console.log(`🔗 Pairing:     http://localhost:${PORT}/api/connection`);
  console.log(`=======================================================`);
});
