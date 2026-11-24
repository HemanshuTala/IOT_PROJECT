const express = require('express');
const router = express.Router();
const path = require('path');
const fs = require('fs');
const Incident = require('../models/Incident');
const User = require('../models/User');
const { optionalAuth, authenticateToken } = require('../middleware/auth');
const twilioService = require('../services/twilio_service');

const uploadDir = path.join(__dirname, '..', 'uploads');

module.exports = function (io) {
  // POST /api/emergency/fall-alert
  router.post('/fall-alert', optionalAuth, async (req, res) => {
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
        notes,
        caretaker_phone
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

      // Resolve childId and linked caretakers
      let childUser = req.user && req.user.role === 'blind_user' ? req.user : null;
      if (!childUser && user_id) {
        try {
          childUser = await User.findById(user_id).populate('linkedCaretakers', 'name phoneNumber');
        } catch (_) {}
      } else if (childUser) {
        await childUser.populate('linkedCaretakers', 'name phoneNumber');
      }

      let caretakerIds = [];
      let phoneNumbersToAlert = new Set();

      if (caretaker_phone) {
        phoneNumbersToAlert.add(caretaker_phone.trim());
      }

      if (childUser) {
        caretakerIds = childUser.linkedCaretakers ? childUser.linkedCaretakers.map(c => c._id) : [];

        if (childUser.linkedCaretakers) {
          childUser.linkedCaretakers.forEach(c => {
            if (c.phoneNumber) phoneNumbersToAlert.add(c.phoneNumber.trim());
          });
        }

        // Update child location
        childUser.lastKnownLocation = {
          latitude: lat,
          longitude: lng,
          batteryLevel: childUser.lastKnownLocation ? childUser.lastKnownLocation.batteryLevel : 80,
          sensorStatus: 'FALL_ALERT',
          updatedAt: new Date()
        };
        await childUser.save();
      }

      // Save to MongoDB Atlas
      const incident = await Incident.create({
        incidentId,
        childId: childUser ? childUser._id : null,
        caretakerIds: caretakerIds,
        userName: childUser ? childUser.name : (user_name || 'Visually Impaired User'),
        userId: childUser ? childUser._id.toString() : (user_id || 'user_001'),
        latitude: lat,
        longitude: lng,
        googleMapsUrl: mapsUrl,
        accelMagnitude: parseFloat(accel_magnitude) || 0.0,
        gyroPitch: parseFloat(gyro_pitch) || 0.0,
        gyroRoll: parseFloat(gyro_roll) || 0.0,
        snapshots: savedSnapshots.length > 0 ? savedSnapshots : ['https://images.unsplash.com/photo-1584515979956-d9f6e5d09982?w=600'],
        notes: notes || 'Fall impact confirmed by wearable IoT gyroscope sensor.',
        status: 'URGENT',
        emergencySmsTriggered: phoneNumbersToAlert.size > 0,
        emergencyCallTriggered: phoneNumbersToAlert.size > 0
      });

      // Automated Twilio Dispatch (SMS + Voice Call) in background
      if (phoneNumbersToAlert.size > 0) {
        for (const phone of phoneNumbersToAlert) {
          // Send SMS via Twilio
          twilioService.sendEmergencySms({
            to: phone,
            userName: incident.userName,
            latitude: lat,
            longitude: lng,
            mapsUrl
          }).catch(err => console.error('Twilio SMS async error:', err.message));

          // Automated Voice Call via Twilio
          twilioService.makeEmergencyCall({
            to: phone,
            userName: incident.userName,
            latitude: lat,
            longitude: lng
          }).catch(err => console.error('Twilio Call async error:', err.message));
        }
      }

      // Broadcast real-time alarm via Socket.io
      if (io) {
        io.emit('FALL_EMERGENCY_ALERT', {
          type: 'FALL_ALERT',
          incident,
          childId: childUser ? childUser._id : null,
          caretakerIds: caretakerIds
        });
        console.log(`🚨 Broadcasted Fall Emergency Alert for ${incident.userName}!`);
      }

      return res.status(201).json({
        success: true,
        status: 'success',
        message: 'Fall emergency recorded and Caretaker notified.',
        incident,
        twilioAlerts: {
          recipientsCount: phoneNumbersToAlert.size,
          recipients: Array.from(phoneNumbersToAlert)
        }
      });
    } catch (error) {
      console.error('Fall alert error:', error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // GET /api/emergency/twilio/status
  router.get('/twilio/status', (req, res) => {
    return res.json({
      success: true,
      twilio: twilioService.getStatus()
    });
  });

  // POST /api/emergency/twilio/test-sms
  router.post('/twilio/test-sms', async (req, res) => {
    try {
      const { to } = req.body;
      if (!to) {
        return res.status(400).json({ success: false, error: 'Recipient phone number (to) is required.' });
      }

      const result = await twilioService.sendEmergencySms({
        to,
        userName: 'Alex (Test)',
        latitude: 28.6139,
        longitude: 77.2090,
        mapsUrl: 'https://maps.google.com/?q=28.6139,77.2090'
      });

      return res.json({ success: true, result });
    } catch (error) {
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // POST /api/emergency/twilio/test-call
  router.post('/twilio/test-call', async (req, res) => {
    try {
      const { to } = req.body;
      if (!to) {
        return res.status(400).json({ success: false, error: 'Recipient phone number (to) is required.' });
      }

      const result = await twilioService.makeEmergencyCall({
        to,
        userName: 'Alex (Test)',
        latitude: 28.6139,
        longitude: 77.2090
      });

      return res.json({ success: true, result });
    } catch (error) {
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // POST /api/emergency/sos
  // 1-Tap Instant SOS Alert (Dispatches Twilio Cloud SMS & Voice Call)
  router.post('/sos', optionalAuth, async (req, res) => {
    try {
      const { user_name, user_id, latitude, longitude, reason, caretaker_phone } = req.body;

      const lat = parseFloat(latitude) || 28.6139;
      const lng = parseFloat(longitude) || 77.2090;
      const mapsUrl = `https://maps.google.com/?q=${lat},${lng}`;
      const incidentId = `sos_${Date.now()}_${Math.random().toString(36).substring(7)}`;

      let childUser = req.user && req.user.role === 'blind_user' ? req.user : null;
      if (!childUser && user_id) {
        try {
          childUser = await User.findById(user_id).populate('linkedCaretakers', 'name phoneNumber');
        } catch (_) {}
      } else if (childUser) {
        await childUser.populate('linkedCaretakers', 'name phoneNumber');
      }

      const phoneNumbersToAlert = new Set();
      if (caretaker_phone) phoneNumbersToAlert.add(caretaker_phone.trim());

      if (childUser && childUser.linkedCaretakers) {
        childUser.linkedCaretakers.forEach(c => {
          if (c.phoneNumber) phoneNumbersToAlert.add(c.phoneNumber.trim());
        });
      }

      // Record SOS in database
      const incident = await Incident.create({
        incidentId,
        childId: childUser ? childUser._id : null,
        caretakerIds: childUser && childUser.linkedCaretakers ? childUser.linkedCaretakers.map(c => c._id) : [],
        userName: childUser ? childUser.name : (user_name || 'Visually Impaired User'),
        userId: childUser ? childUser._id.toString() : (user_id || 'user_sos'),
        latitude: lat,
        longitude: lng,
        googleMapsUrl: mapsUrl,
        accelMagnitude: 0.0,
        gyroPitch: 0.0,
        gyroRoll: 0.0,
        snapshots: [],
        notes: reason || 'EMERGENCY SOS button pressed by user.',
        status: 'URGENT',
        emergencySmsTriggered: phoneNumbersToAlert.size > 0,
        emergencyCallTriggered: phoneNumbersToAlert.size > 0
      });

      // Automated Twilio Dispatch
      for (const phone of phoneNumbersToAlert) {
        twilioService.sendEmergencySms({
          to: phone,
          userName: incident.userName,
          latitude: lat,
          longitude: lng,
          mapsUrl
        }).catch(err => console.error('SOS Twilio SMS error:', err.message));

        twilioService.makeEmergencyCall({
          to: phone,
          userName: incident.userName,
          latitude: lat,
          longitude: lng
        }).catch(err => console.error('SOS Twilio Call error:', err.message));
      }

      // Socket.io Broadcast
      if (io) {
        io.emit('FALL_EMERGENCY_ALERT', {
          type: 'SOS_ALERT',
          incident
        });
      }

      return res.status(201).json({
        success: true,
        message: 'SOS Alert dispatched via Twilio to caretakers!',
        incident,
        recipients: Array.from(phoneNumbersToAlert)
      });
    } catch (error) {
      console.error('SOS Error:', error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // POST /api/emergency/twilio/config
  // Save or update Twilio credentials directly
  router.post('/twilio/config', (req, res) => {
    try {
      const { accountSid, twilioPhoneNumber, apiKeySid, apiKeySecret } = req.body;
      const status = twilioService.updateConfig({
        accountSid,
        twilioPhoneNumber,
        apiKeySid,
        apiKeySecret
      });

      return res.json({
        success: true,
        message: 'Twilio configuration updated!',
        twilio: status
      });
    } catch (error) {
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // GET /api/emergency/incidents
  router.get('/incidents', optionalAuth, async (req, res) => {
    try {
      const { childId, status } = req.query;
      const query = {};

      if (childId) {
        query.$or = [{ childId }, { userId: childId }];
      } else if (req.user && req.user.role === 'caretaker') {
        if (req.user.linkedChildren && req.user.linkedChildren.length > 0) {
          query.$or = [
            { childId: { $in: req.user.linkedChildren } },
            { caretakerIds: req.user._id }
          ];
        }
      }

      if (status) {
        query.status = status;
      }

      const incidents = await Incident.find(query).sort({ timestamp: -1 }).limit(50);
      return res.json({ success: true, incidents });
    } catch (error) {
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // GET /api/emergency/incidents/:id
  router.get('/incidents/:id', async (req, res) => {
    try {
      const incident = await Incident.findOne({
        $or: [{ _id: req.params.id }, { incidentId: req.params.id }]
      });
      if (!incident) {
        return res.status(404).json({ success: false, error: 'Incident not found' });
      }
      return res.json({ success: true, incident });
    } catch (error) {
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // PATCH /api/emergency/incidents/:id/status
  router.patch('/incidents/:id/status', optionalAuth, async (req, res) => {
    try {
      const { status } = req.body;
      const updateData = { status };

      if (status === 'ACKNOWLEDGED') {
        updateData.acknowledgedAt = new Date();
        if (req.user) updateData.acknowledgedBy = req.user._id;
      } else if (status === 'RESOLVED') {
        updateData.resolvedAt = new Date();
        if (req.user) updateData.resolvedBy = req.user._id;
      }

      const incident = await Incident.findOneAndUpdate(
        { $or: [{ _id: req.params.id }, { incidentId: req.params.id }] },
        updateData,
        { new: true }
      );

      if (!incident) {
        return res.status(404).json({ success: false, error: 'Incident not found' });
      }

      if (io) {
        io.emit('INCIDENT_STATUS_CHANGED', { incidentId: incident.incidentId, status });
      }

      return res.json({ success: true, status: 'success', incident });
    } catch (error) {
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  return router;
};
