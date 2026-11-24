const express = require('express');
const router = express.Router();
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const { analyzeWithMoondream } = require('../services/moondream_bridge');
const VisionLog = require('../models/VisionLog');

// Configure Multer storage
const uploadDir = path.join(__dirname, '..', 'uploads');
if (!fs.existsSync(uploadDir)) {
  fs.mkdirSync(uploadDir, { recursive: true });
}

const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, uploadDir),
  filename: (req, file, cb) => {
    const ext = path.extname(file.originalname) || '.jpg';
    cb(null, `vision_${Date.now()}_${Math.random().toString(36).substring(7)}${ext}`);
  }
});
const upload = multer({ storage, limits: { fileSize: 10 * 1024 * 1024 } });

// POST /api/vision/analyze
router.post('/analyze', upload.single('file'), async (req, res) => {
  try {
    let imagePath = null;
    let tempCreated = false;

    if (req.file) {
      imagePath = req.file.path;
    } else if (req.body.image_base64) {
      let b64 = req.body.image_base64;
      if (b64.includes(',')) {
        b64 = b64.split(',')[1];
      }
      const buffer = Buffer.from(b64, 'base64');
      imagePath = path.join(uploadDir, `vision_b64_${Date.now()}.jpg`);
      fs.writeFileSync(imagePath, buffer);
      tempCreated = true;
    } else {
      return res.status(400).json({ error: 'Please provide either a file upload or image_base64 string.' });
    }

    const promptType = req.body.prompt_type || 'navigation';
    const customPrompt = req.body.custom_prompt || null;

    // Run Moondream VLM analysis
    const result = await analyzeWithMoondream(imagePath, promptType, customPrompt);

    // Save log to MongoDB Atlas
    try {
      const publicUrl = `/uploads/${path.basename(imagePath)}`;
      await VisionLog.create({
        promptType,
        promptUsed: result.prompt_used || promptType,
        spokenText: result.spoken_text,
        isHazard: !!result.is_hazard,
        inferenceTimeSec: result.inference_time_sec || 0.0,
        imageUrl: publicUrl
      });
    } catch (dbErr) {
      console.warn('MongoDB log save warning:', dbErr.message);
    }

    return res.json({
      status: 'success',
      spoken_text: result.spoken_text,
      is_hazard: result.is_hazard,
      inference_time_sec: result.inference_time_sec,
      model_id: result.model_id,
      simulated: result.simulated
    });
  } catch (error) {
    console.error('Vision analysis error:', error);
    return res.status(500).json({ error: error.message, spoken_text: 'Error processing vision frame.' });
  }
});

module.exports = router;
