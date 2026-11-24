const mongoose = require('mongoose');

const visionLogSchema = new mongoose.Schema({
  timestamp: {
    type: Date,
    default: Date.now
  },
  promptType: {
    type: String,
    default: 'navigation'
  },
  promptUsed: {
    type: String
  },
  spokenText: {
    type: String,
    required: true
  },
  isHazard: {
    type: Boolean,
    default: false
  },
  inferenceTimeSec: {
    type: Number,
    default: 0.0
  },
  imageUrl: {
    type: String
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('VisionLog', visionLogSchema);
