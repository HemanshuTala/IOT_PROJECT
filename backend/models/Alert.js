const mongoose = require('mongoose');

const alertSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    message: { type: String, required: true },
    caption: { type: String, default: '' },
    location: {
      lat: { type: Number, default: null },
      lng: { type: Number, default: null },
      mapsUrl: { type: String, default: '' },
    },
    recentImages: { type: [String], default: [] },
  },
  { timestamps: true }
);

module.exports = mongoose.model('Alert', alertSchema);
