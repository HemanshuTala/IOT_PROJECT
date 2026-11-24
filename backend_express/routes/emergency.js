const express = require('express');
const router = express.Router();
const path = require('path');
const fs = require('fs');
const Incident = require('../models/Incident');

const uploadDir = path.join(__dirname, '..', 'uploads');

// Function to attach Socket.io instance
module.exports = function (io) {
  // POST /api/emergency/fall-alert
  router.post('/fall-alert', async (req, res) => {
    try {
      const {
        user_name,
        user_id,
        latitude,
        longitude,
        accel_magnitude,
        gyro_pitch,
        gyro_roll,
        images_base64,
        notes
      } = req.body;

      const incidentId = `fall_${Date.now()}_${Math.random().toString(36).substring(7)}`;
      const savedSnapshots = [];

      // Save snapshots to disk if base64 provided
      if (Array.isArray(images_base64)) {
        images_base64.forEach((b64, idx) => {
          try {
            let cleanB64 = b64.includes(',') ? b64.split(',')[1] : b64;
            const buffer = Buffer.from(cleanB64, 'base64');
            const filename = `${incidentId}_img_${idx + 1}.jpg`;
            const filePath = path.join(uploadDir, filename);
            fs.writeFileSync(filePath, buffer);
            savedSnapshots.push(`/uploads/${filename}`);
          } catch (e) {
            console.error('Error saving incident snapshot:', e.message);
          }
        });
      }

      const lat = parseFloat(latitude) || 28.6139;
      const lng = parseFloat(longitude) || 77.2090;
      const mapsUrl = `https://www.google.com/maps/search/?api=1&query=${lat},${lng}`;

      // Save to MongoDB Atlas
      const incident = await Incident.create({
        incidentId,
        userName: user_name || 'Visually Impaired User',
        userId: user_id || 'user_001',
        latitude: lat,
        longitude: lng,
        googleMapsUrl: mapsUrl,
        accelMagnitude: parseFloat(accel_magnitude) || 0.0,
        gyroPitch: parseFloat(gyro_pitch) || 0.0,
        gyroRoll: parseFloat(gyro_roll) || 0.0,
        snapshots: savedSnapshots.length > 0 ? savedSnapshots : ['https://images.unsplash.com/photo-1584515979956-d9f6e5d09982?w=600'],
        notes: notes || 'Fall impact confirmed by wearable IoT gyroscope sensor.',
        status: 'URGENT'
      });

      // Broadcast real-time alarm to all connected Caretaker clients via Socket.io
      if (io) {
        io.emit('FALL_EMERGENCY_ALERT', {
          type: 'FALL_ALERT',
          incident
        });
        console.log(`🚨 Broadcasted Fall Emergency to Caretaker app for ${incident.userName}!`);
      }

      return res.status(201).json({
        status: 'success',
        message: 'Fall emergency recorded and Caretaker notified.',
        incident
      });
    } catch (error) {
      console.error('Fall alert error:', error);
      return res.status(500).json({ error: error.message });
    }
  });

  // GET /api/emergency/incidents
  router.get('/incidents', async (req, res) => {
    try {
      const incidents = await Incident.find().sort({ timestamp: -1 }).limit(50);
      return res.json({ incidents });
    } catch (error) {
      return res.status(500).json({ error: error.message });
    }
  });

  // GET /api/emergency/incidents/:id
  router.get('/incidents/:id', async (req, res) => {
    try {
      const incident = await Incident.findOne({
        $or: [{ _id: req.params.id }, { incidentId: req.params.id }]
      });
      if (!incident) {
        return res.status(404).json({ error: 'Incident not found' });
      }
      return res.json({ incident });
    } catch (error) {
      return res.status(500).json({ error: error.message });
    }
  });

  // PATCH /api/emergency/incidents/:id/status
  router.patch('/incidents/:id/status', async (req, res) => {
    try {
      const { status } = req.body;
      const incident = await Incident.findOneAndUpdate(
        { $or: [{ _id: req.params.id }, { incidentId: req.params.id }] },
        { status },
        { new: true }
      );
      if (!incident) {
        return res.status(404).json({ error: 'Incident not found' });
      }

      if (io) {
        io.emit('INCIDENT_STATUS_CHANGED', { incidentId: incident.incidentId, status });
      }

      return res.json({ status: 'success', incident });
    } catch (error) {
      return res.status(500).json({ error: error.message });
    }
  });

  return router;
};
