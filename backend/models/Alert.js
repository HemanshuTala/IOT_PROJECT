const mongoose = require('mongoose');

const alertSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    message: { type: String, required: true },
    caption: { type: String, default: '' },
  },
  { timestamps: true }
);

module.exports = mongoose.model('Alert', alertSchema);
