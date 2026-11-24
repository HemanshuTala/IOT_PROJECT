const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');

const userSchema = new mongoose.Schema({
  userId: {
    type: String,
    unique: true,
    sparse: true,
    default: () => 'user_' + Date.now() + '_' + Math.floor(Math.random() * 10000)
  },
  name: {
    type: String,
    required: true,
    trim: true,
    default: 'User'
  },
  email: {
    type: String,
    trim: true,
    lowercase: true,
    default: null
  },
  phoneNumber: {
    type: String,
    required: true,
    trim: true
  },
  password: {
    type: String,
    required: true
  },
  role: {
    type: String,
    enum: ['caretaker', 'blind_user'],
    required: true,
    default: 'blind_user'
  },
  // 6-digit unique pairing code generated for blind user / child
  pairingCode: {
    type: String,
    uppercase: true,
    trim: true,
    index: true,
    default: null
  },
  pairingCodeExpires: {
    type: Date,
    default: null
  },
  // If role === 'blind_user', the caretakers/parents connected to this child
  linkedCaretakers: [{
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User'
  }],
  // If role === 'caretaker', the blind users/children connected to this parent
  linkedChildren: [{
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User'
  }],
  // Currently active child being viewed in Caretaker Dashboard
  activeChildId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    default: null
  },
  // Real-time location and telemetry pushed from smart goggles / child phone
  lastKnownLocation: {
    latitude: { type: Number, default: 28.6139 },
    longitude: { type: Number, default: 77.2090 },
    batteryLevel: { type: Number, default: 85 },
    sensorStatus: { type: String, default: 'ACTIVE' },
    updatedAt: { type: Date, default: Date.now }
  },
  address: {
    type: String,
    default: ''
  }
}, {
  timestamps: true
});

// Helper to hash password before saving
userSchema.pre('save', async function () {
  if (!this.isModified('password')) return;
  const salt = await bcrypt.genSalt(10);
  this.password = await bcrypt.hash(this.password, salt);
});

// Password verification method
userSchema.methods.comparePassword = async function (candidatePassword) {
  return bcrypt.compare(candidatePassword, this.password);
};

// Generate 6-digit alphanumeric pairing code (e.g. 849201)
userSchema.methods.generatePairingCode = function () {
  const digits = '0123456789';
  let code = '';
  for (let i = 0; i < 6; i++) {
    code += digits.charAt(Math.floor(Math.random() * digits.length));
  }
  this.pairingCode = code;
  // Code valid for 7 days
  this.pairingCodeExpires = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000);
  return code;
};

module.exports = mongoose.model('User', userSchema);
