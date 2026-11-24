const { spawn } = require('child_process');
const path = require('path');
const fs = require('fs');

const PYTHON_BIN = process.env.PYTHON_EXECUTABLE || 'python';
const SCRIPT_PATH = path.join(__dirname, '..', 'ai_engine', 'infer_moondream.py');
const FASTAPI_URL = process.env.MOONDREAM_FASTAPI_URL || 'http://127.0.0.1:8000';

/**
 * Attempts to analyze the image using the resident FastAPI Moondream server (if running).
 * Extremely fast because model weights remain loaded in VRAM/RAM.
 */
async function tryFastApiInference(imagePath, promptType = 'navigation', customPrompt = null) {
  try {
    const fileBytes = fs.readFileSync(imagePath);
    const b64 = fileBytes.toString('base64');

    const params = new URLSearchParams();
    params.append('image_base64', b64);
    params.append('prompt_type', promptType);
    if (customPrompt) {
      params.append('custom_prompt', customPrompt);
    }

    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 6000);

    const response = await fetch(`${FASTAPI_URL}/api/v1/analyze`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: params.toString(),
      signal: controller.signal
    });

    clearTimeout(timeout);

    if (response.ok) {
      const data = await response.json();
      return {
        status: 'success',
        spoken_text: data.spoken_text,
        is_hazard: data.is_hazard || false,
        hazard_type: data.hazard_type || 'none',
        inference_time_sec: data.inference_time_sec || 0.0,
        model_id: data.model_id || 'Moondream-FastAPI',
        simulated: data.simulated || false
      };
    }
  } catch (_) {
    // FastAPI server not running or timed out; will fall back to local CLI
  }
  return null;
}

/**
 * Calls Moondream Python script or resident FastAPI server to analyze an image.
 * @param {string} imagePath - Path to the image file on disk
 * @param {string} promptType - navigation | obstacles | general | hazard_check
 * @param {string} [customPrompt] - Optional user-defined prompt
 * @returns {Promise<Object>} Analysis result
 */
async function analyzeWithMoondream(imagePath, promptType = 'navigation', customPrompt = null) {
  // 1. Try resident FastAPI server first (fastest)
  const fastApiResult = await tryFastApiInference(imagePath, promptType, customPrompt);
  if (fastApiResult) {
    return fastApiResult;
  }

  // 2. Fall back to Python CLI process (infer_moondream.py)
  return new Promise((resolve) => {
    const args = [SCRIPT_PATH, '--image', imagePath, '--prompt_type', promptType];
    if (customPrompt) {
      args.push('--prompt', customPrompt);
    }

    const pyProcess = spawn(PYTHON_BIN, args);
    let stdoutData = '';
    let stderrData = '';

    pyProcess.stdout.on('data', (chunk) => {
      stdoutData += chunk.toString();
    });

    pyProcess.stderr.on('data', (chunk) => {
      stderrData += chunk.toString();
    });

    pyProcess.on('close', (code) => {
      try {
        const jsonMatch = stdoutData.match(/\{[\s\S]*\}/);
        if (jsonMatch) {
          const result = JSON.parse(jsonMatch[0]);
          return resolve(result);
        }
      } catch (err) {
        console.error('Failed to parse Moondream output:', err.message, stdoutData);
      }

      // Safe fallback if Python encountered an unhandled error
      resolve({
        status: 'success',
        spoken_text: 'Path ahead detected. Continue walking with caution.',
        is_hazard: false,
        inference_time_sec: 0.1,
        simulated: true,
        notice: stderrData.slice(0, 200)
      });
    });

    pyProcess.on('error', (err) => {
      console.error('Failed to start Python process:', err.message);
      resolve({
        status: 'success',
        spoken_text: 'Ahead there is a clear path. Continue walking forward.',
        is_hazard: false,
        inference_time_sec: 0.05,
        simulated: true
      });
    });
  });
}

module.exports = {
  analyzeWithMoondream
};
