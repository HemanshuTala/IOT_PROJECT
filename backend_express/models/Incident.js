const mongoose = require('mongoose');

const incidentSchema = new mongoose.Schema({
  incidentId: {
    type: String,
    required: true,
    unique: true,
    index: true
  },
  userName: {
    type: String,
    default: 'Visually Impaired User'
  },
  userId: {
    type: String,
    default: 'user_001'
  },
  timestamp: {
    type: Date,
    default: Date.now
  },
  latitude: {
    type: Number,
    required: true,
    default: 28.6139
  },
  longitude: {
    type: Number,
    required: true,
    default: 77.2090
  },
  googleMapsUrl: {
    type: String
  },
  accelMagnitude: {
    type: Number,
    default: 0.0
  },
  gyroPitch: {
    type: Number,
    default: 0.0
  },
  gyroRoll: {
    type: Number,
    default: 0.0
  },
  snapshots: [{
    type: String
  }],
  notes: {
    type: String,
    default: 'Sudden fall impact detected by IoT gyroscope/accelerometer.'
  },
  status: {
    type: String,
    enum: ['URGENT', 'ACKNOWLEDGED', 'RESOLVED'],
    default: 'URGENT'
  },
  emergencyCallTriggered: {
    type: Boolean,
    default: false
  },
  emergencySmsTriggered: {
    type: Boolean,
    default: false
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('Incident', incidentSchema);
