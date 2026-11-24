const mongoose = require('mongoose');

const userSchema = new mongoose.Schema({
  userId: {
    type: String,
    required: true,
    unique: true
  },
  name: {
    type: String,
    required: true,
    default: 'Visually Impaired User'
  },
  role: {
    type: String,
    enum: ['blind_person', 'caretaker'],
    default: 'blind_person'
  },
  phoneNumber: {
    type: String,
    default: '+1234567890'
  },
  caretakerPhoneNumber: {
    type: String,
    default: '+1987654321'
  },
  caretakerName: {
    type: String,
    default: 'Primary Caretaker'
  },
  address: {
    type: String,
    default: '123 Main Street'
  },
  lastKnownLocation: {
    latitude: { type: Number, default: 28.6139 },
    longitude: { type: Number, default: 77.2090 },
    updatedAt: { type: Date, default: Date.now }
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('User', userSchema);
