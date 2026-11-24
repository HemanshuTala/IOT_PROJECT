const express = require('express');
const router = express.Router();
const User = require('../models/User');
const Incident = require('../models/Incident');
const { optionalAuth, authenticateToken } = require('../middleware/auth');

// GET /api/caretaker/dashboard
router.get('/dashboard', optionalAuth, async (req, res) => {
  try {
    let targetChild = null;
    let linkedChildren = [];

    if (req.user && req.user.role === 'caretaker') {
      const caretaker = await User.findById(req.user._id).populate({
        path: 'linkedChildren',
        select: 'name phoneNumber lastKnownLocation createdAt'
      });

      linkedChildren = caretaker.linkedChildren || [];

      if (caretaker.activeChildId) {
        targetChild = linkedChildren.find(c => c._id.toString() === caretaker.activeChildId.toString());
      }
      if (!targetChild && linkedChildren.length > 0) {
        targetChild = linkedChildren[0];
      }
    }

    if (!targetChild) {
      targetChild = await User.findOne({ role: 'blind_user' });
    }

    // Query for incidents
    const query = {};
    if (targetChild) {
      query.$or = [{ childId: targetChild._id }, { userId: targetChild._id.toString() }];
    }

    const totalIncidents = await Incident.countDocuments(query);
    const urgentIncidents = await Incident.countDocuments({ ...query, status: 'URGENT' });
    const latestIncident = await Incident.findOne(query).sort({ timestamp: -1 });

    const blindUserResponse = targetChild ? {
      id: targetChild._id,
      name: targetChild.name,
      phoneNumber: targetChild.phoneNumber,
      lastKnownLocation: targetChild.lastKnownLocation || {
        latitude: latestIncident ? latestIncident.latitude : 28.6139,
        longitude: latestIncident ? latestIncident.longitude : 77.2090,
        batteryLevel: 85,
        updatedAt: new Date()
      }
    } : {
      name: 'Alex (Ward)',
      phoneNumber: '+919876543210',
      lastKnownLocation: {
        latitude: 28.6139,
        longitude: 77.2090,
        batteryLevel: 85,
        updatedAt: new Date()
      }
    };

    return res.json({
      success: true,
      summary: {
        totalIncidents,
        urgentIncidents,
        latestIncident
      },
      blindUser: blindUserResponse,
      linkedChildrenCount: linkedChildren.length,
      linkedChildren
    });
  } catch (error) {
    console.error('Caretaker Dashboard Error:', error);
    return res.status(500).json({ success: false, error: error.message });
  }
});

// POST /api/caretaker/select-child
router.post('/select-child', authenticateToken, async (req, res) => {
  try {
    const { childId } = req.body;
    if (!childId) {
      return res.status(400).json({ success: false, error: 'childId is required' });
    }

    const caretaker = req.user;
    if (!caretaker.linkedChildren.some(id => id.toString() === childId)) {
      return res.status(403).json({ success: false, error: 'This child is not linked to your account' });
    }

    caretaker.activeChildId = childId;
    await caretaker.save();

    return res.json({
      success: true,
      message: 'Active child switched successfully',
      activeChildId: childId
    });
  } catch (error) {
    return res.status(500).json({ success: false, error: error.message });
  }
});

// GET /api/caretaker/incidents (Alias for /api/emergency/incidents)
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

// GET /api/caretaker/profile
router.get('/profile', optionalAuth, async (req, res) => {
  try {
    let user = req.user;
    if (!user) {
      user = await User.findOne({ role: 'blind_user' });
    }
    return res.json({ success: true, profile: user });
  } catch (error) {
    return res.status(500).json({ success: false, error: error.message });
  }
});

module.exports = router;
