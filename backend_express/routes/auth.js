const express = require('express');
const router = express.Router();
const User = require('../models/User');
const { authenticateToken, generateToken } = require('../middleware/auth');

// POST /api/auth/register
router.post('/register', async (req, res) => {
  try {
    const { name, email, phoneNumber, password, role } = req.body;

    if (!phoneNumber || !password) {
      return res.status(400).json({
        success: false,
        error: 'Phone number and password are required.'
      });
    }

    const assignedRole = role === 'caretaker' ? 'caretaker' : 'blind_user';

    // Check if phone already registered
    const existingUser = await User.findOne({ phoneNumber: phoneNumber.trim() });
    if (existingUser) {
      return res.status(400).json({
        success: false,
        error: 'A user with this phone number already exists.'
      });
    }

    const user = new User({
      name: name ? name.trim() : (assignedRole === 'caretaker' ? 'Parent Guardian' : 'Visually Impaired User'),
      email: email ? email.trim().toLowerCase() : undefined,
      phoneNumber: phoneNumber.trim(),
      password,
      role: assignedRole
    });

    // If blind user, generate their unique 6-digit pairing code
    if (assignedRole === 'blind_user') {
      user.generatePairingCode();
    }

    await user.save();

    const token = generateToken(user);

    return res.status(201).json({
      success: true,
      message: 'Registration successful!',
      token,
      user: {
        id: user._id,
        name: user.name,
        email: user.email,
        phoneNumber: user.phoneNumber,
        role: user.role,
        pairingCode: user.pairingCode,
        pairingCodeExpires: user.pairingCodeExpires,
        linkedChildren: [],
        linkedCaretakers: []
      }
    });
  } catch (error) {
    console.error('Registration Error:', error);
    return res.status(500).json({ success: false, error: error.message });
  }
});

// POST /api/auth/login
router.post('/login', async (req, res) => {
  try {
    const { identifier, password } = req.body;

    if (!identifier || !password) {
      return res.status(400).json({
        success: false,
        error: 'Phone number/Email and password are required.'
      });
    }

    const cleanId = identifier.trim();
    // Search by phone or email
    const user = await User.findOne({
      $or: [
        { phoneNumber: cleanId },
        { email: cleanId.toLowerCase() }
      ]
    }).populate('linkedChildren', 'name phoneNumber lastKnownLocation')
      .populate('linkedCaretakers', 'name phoneNumber');

    if (!user) {
      return res.status(401).json({
        success: false,
        error: 'Invalid credentials. User not found.'
      });
    }

    const isMatch = await user.comparePassword(password);
    if (!isMatch) {
      return res.status(401).json({
        success: false,
        error: 'Invalid password. Please check your credentials.'
      });
    }

    // Ensure blind user always has an active pairing code
    if (user.role === 'blind_user' && (!user.pairingCode || (user.pairingCodeExpires && user.pairingCodeExpires < new Date()))) {
      user.generatePairingCode();
      await user.save();
    }

    const token = generateToken(user);

    return res.json({
      success: true,
      message: 'Login successful!',
      token,
      user: {
        id: user._id,
        name: user.name,
        email: user.email,
        phoneNumber: user.phoneNumber,
        role: user.role,
        pairingCode: user.pairingCode,
        pairingCodeExpires: user.pairingCodeExpires,
        linkedChildren: user.linkedChildren || [],
        linkedCaretakers: user.linkedCaretakers || [],
        activeChildId: user.activeChildId || (user.linkedChildren && user.linkedChildren.length > 0 ? user.linkedChildren[0]._id : null)
      }
    });
  } catch (error) {
    console.error('Login Error:', error);
    return res.status(500).json({ success: false, error: error.message });
  }
});

// POST /api/auth/quick-child-login
// Accessible instant login for Blind Users / Children
router.post('/quick-child-login', async (req, res) => {
  try {
    const { phoneNumber, name, pin } = req.body;
    const phone = phoneNumber ? phoneNumber.trim() : '+919876543210';
    const userName = name ? name.trim() : 'Alex (Child)';
    const password = pin || '123456';

    let user = await User.findOne({ phoneNumber: phone, role: 'blind_user' })
      .populate('linkedCaretakers', 'name phoneNumber');

    if (!user) {
      user = new User({
        name: userName,
        phoneNumber: phone,
        password,
        role: 'blind_user'
      });
      user.generatePairingCode();
      await user.save();
    } else {
      if (!user.pairingCode || (user.pairingCodeExpires && user.pairingCodeExpires < new Date())) {
        user.generatePairingCode();
        await user.save();
      }
    }

    const token = generateToken(user);

    return res.json({
      success: true,
      message: 'Quick blind user login successful!',
      token,
      user: {
        id: user._id,
        name: user.name,
        phoneNumber: user.phoneNumber,
        role: user.role,
        pairingCode: user.pairingCode,
        pairingCodeExpires: user.pairingCodeExpires,
        linkedCaretakers: user.linkedCaretakers || []
      }
    });
  } catch (error) {
    console.error('Quick Child Login Error:', error);
    return res.status(500).json({ success: false, error: error.message });
  }
});

// GET /api/auth/me
router.get('/me', authenticateToken, async (req, res) => {
  try {
    const user = await User.findById(req.user._id)
      .select('-password')
      .populate('linkedChildren', 'name phoneNumber lastKnownLocation')
      .populate('linkedCaretakers', 'name phoneNumber');

    if (!user) {
      return res.status(404).json({ success: false, error: 'User not found' });
    }

    // Refresh pairing code if expired
    if (user.role === 'blind_user' && (!user.pairingCode || (user.pairingCodeExpires && user.pairingCodeExpires < new Date()))) {
      user.generatePairingCode();
      await user.save();
    }

    return res.json({
      success: true,
      user
    });
  } catch (error) {
    return res.status(500).json({ success: false, error: error.message });
  }
});

// PUT /api/auth/profile
router.put('/profile', authenticateToken, async (req, res) => {
  try {
    const { name, address, activeChildId } = req.body;
    const user = req.user;

    if (name) user.name = name.trim();
    if (address !== undefined) user.address = address;
    if (activeChildId) user.activeChildId = activeChildId;

    await user.save();

    return res.json({
      success: true,
      message: 'Profile updated successfully!',
      user
    });
  } catch (error) {
    return res.status(500).json({ success: false, error: error.message });
  }
});

module.exports = router;
