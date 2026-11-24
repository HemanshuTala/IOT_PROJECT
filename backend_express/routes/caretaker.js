const express = require('express');
const router = express.Router();
const User = require('../models/User');
const Incident = require('../models/Incident');

// GET /api/caretaker/dashboard
router.get('/dashboard', async (req, res) => {
  try {
    const totalIncidents = await Incident.countDocuments();
    const urgentIncidents = await Incident.countDocuments({ status: 'URGENT' });
    const latestIncident = await Incident.findOne().sort({ timestamp: -1 });

    let primaryUser = await User.findOne({ role: 'blind_person' });
    if (!primaryUser) {
      primaryUser = {
        name: 'Visually Impaired User',
        phoneNumber: '+919876543210',
        caretakerPhoneNumber: '+919123456780',
        lastKnownLocation: {
          latitude: latestIncident ? latestIncident.latitude : 28.6139,
          longitude: latestIncident ? latestIncident.longitude : 77.2090,
          updatedAt: new Date()
        }
      };
    }

    return res.json({
      summary: {
        totalIncidents,
        urgentIncidents,
        latestIncident
      },
      blindUser: primaryUser
    });
  } catch (error) {
    return res.status(500).json({ error: error.message });
  }
});

// GET /api/caretaker/profile
router.get('/profile', async (req, res) => {
  try {
    let user = await User.findOne({ role: 'blind_person' });
    if (!user) {
      user = await User.create({
        userId: 'default_user',
        name: 'Visually Impaired User',
        role: 'blind_person',
        phoneNumber: '+919876543210',
        caretakerPhoneNumber: '+919123456780',
        caretakerName: 'Primary Caretaker'
      });
    }
    return res.json({ profile: user });
  } catch (error) {
    return res.status(500).json({ error: error.message });
  }
});

// POST /api/caretaker/profile
router.post('/profile', async (req, res) => {
  try {
    const { name, phoneNumber, caretakerPhoneNumber, caretakerName, address } = req.body;
    let user = await User.findOneAndUpdate(
      { role: 'blind_person' },
      {
        name,
        phoneNumber,
        caretakerPhoneNumber,
        caretakerName,
        address
      },
      { upsert: true, new: true, setDefaultsOnInsert: true }
    );
    return res.json({ status: 'success', profile: user });
  } catch (error) {
    return res.status(500).json({ error: error.message });
  }
});

module.exports = router;
