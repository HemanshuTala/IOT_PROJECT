const express = require('express');
const User = require('../models/User');
const Incident = require('../models/Incident');
const { authenticateToken, requireRole } = require('../middleware/auth');

module.exports = function (io) {
  const router = express.Router();

  // GET /api/connection/pairing-code
  // Blind User gets or regenerates their 6-digit pairing code
  router.get('/pairing-code', authenticateToken, async (req, res) => {
    try {
      const user = req.user;
      const { regenerate } = req.query;

      if (regenerate === 'true' || !user.pairingCode || (user.pairingCodeExpires && user.pairingCodeExpires < new Date())) {
        user.generatePairingCode();
        await user.save();
      }

      return res.json({
        success: true,
        pairingCode: user.pairingCode,
        expiresAt: user.pairingCodeExpires,
        userName: user.name,
        linkedCaretakersCount: user.linkedCaretakers ? user.linkedCaretakers.length : 0
      });
    } catch (error) {
      console.error('Pairing Code Error:', error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // POST /api/connection/pair
  // Caretaker pairs with Child using the 6-digit code
  router.post('/pair', authenticateToken, requireRole('caretaker'), async (req, res) => {
    try {
      const { pairingCode } = req.body;

      if (!pairingCode) {
        return res.status(400).json({
          success: false,
          error: '6-digit pairing code is required.'
        });
      }

      const cleanCode = pairingCode.toString().trim().toUpperCase();

      // Find blind user by pairing code
      const child = await User.findOne({
        pairingCode: cleanCode,
        role: 'blind_user'
      });

      if (!child) {
        return res.status(404).json({
          success: false,
          error: 'Invalid pairing code. Please verify the code shown on the Smart Goggles app.'
        });
      }

      if (child.pairingCodeExpires && child.pairingCodeExpires < new Date()) {
        return res.status(400).json({
          success: false,
          error: 'Pairing code has expired. Please ask the blind user to generate a new code.'
        });
      }

      const caretaker = req.user;

      // Link child to caretaker if not already linked
      if (!caretaker.linkedChildren.some(id => id.toString() === child._id.toString())) {
        caretaker.linkedChildren.push(child._id);
      }
      caretaker.activeChildId = child._id;
      await caretaker.save();

      // Link caretaker to child if not already linked
      if (!child.linkedCaretakers.some(id => id.toString() === caretaker._id.toString())) {
        child.linkedCaretakers.push(caretaker._id);
        await child.save();
      }

      // Real-time socket broadcast
      if (io) {
        io.emit('CHILD_PAIRED', {
          caretakerId: caretaker._id,
          caretakerName: caretaker.name,
          childId: child._id,
          childName: child.name
        });
      }

      return res.json({
        success: true,
        message: `Successfully connected with ${child.name}!`,
        child: {
          id: child._id,
          name: child.name,
          phoneNumber: child.phoneNumber,
          lastKnownLocation: child.lastKnownLocation
        }
      });
    } catch (error) {
      console.error('Pairing Error:', error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // GET /api/connection/my-children
  // Caretaker retrieves all linked children & their live status
  router.get('/my-children', authenticateToken, requireRole('caretaker'), async (req, res) => {
    try {
      const caretaker = await User.findById(req.user._id).populate({
        path: 'linkedChildren',
        select: 'name phoneNumber lastKnownLocation createdAt updatedAt'
      });

      const childrenWithStats = await Promise.all(
        (caretaker.linkedChildren || []).map(async (child) => {
          const totalIncidents = await Incident.countDocuments({
            $or: [{ childId: child._id }, { userId: child._id.toString() }]
          });
          const activeUrgent = await Incident.countDocuments({
            $or: [{ childId: child._id }, { userId: child._id.toString() }],
            status: 'URGENT'
          });

          return {
            id: child._id,
            name: child.name,
            phoneNumber: child.phoneNumber,
            lastKnownLocation: child.lastKnownLocation,
            totalIncidents,
            activeUrgent,
            isSafe: activeUrgent === 0,
            isActiveSelected: caretaker.activeChildId && caretaker.activeChildId.toString() === child._id.toString()
          };
        })
      );

      return res.json({
        success: true,
        children: childrenWithStats,
        activeChildId: caretaker.activeChildId
      });
    } catch (error) {
      console.error('Get Children Error:', error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // GET /api/connection/my-caretakers
  // Blind user retrieves all linked parents/guardians
  router.get('/my-caretakers', authenticateToken, requireRole('blind_user'), async (req, res) => {
    try {
      const child = await User.findById(req.user._id).populate({
        path: 'linkedCaretakers',
        select: 'name phoneNumber email'
      });

      return res.json({
        success: true,
        caretakers: (child.linkedCaretakers || []).map(c => ({
          id: c._id,
          name: c.name,
          phoneNumber: c.phoneNumber,
          email: c.email
        }))
      });
    } catch (error) {
      console.error('Get Caretakers Error:', error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // GET /api/connection/family-circle/:childId
  // Retrieves all parents/caretakers linked to a child (Multi-Parent Support)
  router.get('/family-circle/:childId', optionalAuth, async (req, res) => {
    try {
      const child = await User.findById(req.params.childId).populate({
        path: 'linkedCaretakers',
        select: 'name phoneNumber email role createdAt'
      });

      if (!child) {
        return res.status(404).json({ success: false, error: 'Child not found' });
      }

      return res.json({
        success: true,
        childName: child.name,
        childId: child._id,
        pairingCode: child.pairingCode,
        totalGuardians: child.linkedCaretakers ? child.linkedCaretakers.length : 0,
        guardians: (child.linkedCaretakers || []).map(c => ({
          id: c._id,
          name: c.name,
          phoneNumber: c.phoneNumber,
          email: c.email || 'N/A',
          joinedAt: c.createdAt
        }))
      });
    } catch (error) {
      console.error('Family Circle Error:', error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // POST /api/connection/unlink
  // Unlink child & caretaker
  router.post('/unlink', authenticateToken, async (req, res) => {
    try {
      const { targetUserId } = req.body;
      const currentUser = req.user;

      if (!targetUserId) {
        return res.status(400).json({ success: false, error: 'targetUserId is required.' });
      }

      if (currentUser.role === 'caretaker') {
        currentUser.linkedChildren = currentUser.linkedChildren.filter(
          id => id.toString() !== targetUserId
        );
        if (currentUser.activeChildId && currentUser.activeChildId.toString() === targetUserId) {
          currentUser.activeChildId = currentUser.linkedChildren[0] || null;
        }
        await currentUser.save();

        await User.findByIdAndUpdate(targetUserId, {
          $pull: { linkedCaretakers: currentUser._id }
        });
      } else {
        currentUser.linkedCaretakers = currentUser.linkedCaretakers.filter(
          id => id.toString() !== targetUserId
        );
        await currentUser.save();

        await User.findByIdAndUpdate(targetUserId, {
          $pull: { linkedChildren: currentUser._id }
        });
      }

      return res.json({
        success: true,
        message: 'Successfully unlinked.'
      });
    } catch (error) {
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  // POST /api/connection/ping-telemetry
  // Push live GPS location & telemetry from smart goggles / child app
  router.post('/ping-telemetry', authenticateToken, async (req, res) => {
    try {
      const { latitude, longitude, batteryLevel, sensorStatus } = req.body;
      const child = req.user;

      const lat = parseFloat(latitude) || (child.lastKnownLocation ? child.lastKnownLocation.latitude : 28.6139);
      const lng = parseFloat(longitude) || (child.lastKnownLocation ? child.lastKnownLocation.longitude : 77.2090);
      const battery = parseInt(batteryLevel, 10) || 85;

      child.lastKnownLocation = {
        latitude: lat,
        longitude: lng,
        batteryLevel: battery,
        sensorStatus: sensorStatus || 'ACTIVE',
        updatedAt: new Date()
      };

      await child.save();

      // Emit to socket for real-time live map tracking on parent dashboard
      if (io) {
        io.emit('CHILD_TELEMETRY_UPDATE', {
          childId: child._id,
          childName: child.name,
          telemetry: child.lastKnownLocation
        });
      }

      return res.json({
        success: true,
        message: 'Telemetry updated',
        location: child.lastKnownLocation
      });
    } catch (error) {
      console.error('Ping Telemetry Error:', error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });

  return router;
};
