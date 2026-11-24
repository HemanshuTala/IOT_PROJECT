require('dotenv').config();
const express = require('express');
const http = require('http');
const cors = require('cors');
const path = require('path');
const mongoose = require('mongoose');
const { Server } = require('socket.io');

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

// Socket.io Connection Handler
io.on('connection', (socket) => {
  console.log(`🔌 Client connected to Socket.io: ${socket.id}`);

  socket.on('join_caretaker', () => {
    socket.join('caretakers');
    console.log(`Caretaker joined room: ${socket.id}`);
  });

  socket.on('disconnect', () => {
    console.log(`Client disconnected: ${socket.id}`);
  });
});

// API Routes
app.use('/api/vision', visionRoutes);
app.use('/api/emergency', emergencyRoutesInit(io));
app.use('/api/caretaker', caretakerRoutes);

// Health Check Endpoint
app.get('/api/health', (req, res) => {
  const states = ['disconnected', 'connected', 'connecting', 'disconnecting'];
  const stateStr = states[mongoose.connection.readyState] || 'unknown';
  res.json({
    status: 'online',
    server: 'Smart Vision Goggles Express Server',
    database: stateStr,
    database_diagnostic: stateStr === 'connected' ? 'MongoDB Atlas is active' : 'Please check MongoDB Atlas Network Access: add 0.0.0.0/0 to allow connections from Render cloud',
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
  console.log(`=======================================================`);
});
