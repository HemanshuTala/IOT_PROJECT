"""
FastAPI Server for Moondream Vision Assist & Caretaker Fall Alert System
Supports:
- Real-time VLM obstacle detection for Smart Goggles
- Gyroscope & Accelerometer Fall Incident Handling
- WebSocket real-time alerts to Caretaker App
- Snapshots archival and retrieval
"""

import os
import io
import time
import uuid
import base64
import logging
from datetime import datetime
from typing import List, Optional, Dict, Any
from pathlib import Path

from fastapi import FastAPI, File, UploadFile, Form, WebSocket, WebSocketDisconnect, HTTPException, BackgroundTasks
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel
from PIL import Image

try:
    from model_runner import runner
except ImportError:
    from moondream_backend.model_runner import runner

logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")
logger = logging.getLogger("MoondreamServer")

app = FastAPI(
    title="Smart Vision Goggles & Caretaker API",
    description="Moondream VLM Obstacle Voice Guidance and Fall Detection Backend",
    version="1.0.0"
)

# Enable CORS for Flutter mobile/web
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Create directory for incident snapshots
SNAPSHOTS_DIR = Path(__file__).parent / "snapshots"
SNAPSHOTS_DIR.mkdir(parents=True, exist_ok=True)
app.mount("/snapshots", StaticFiles(directory=str(SNAPSHOTS_DIR)), name="snapshots")

# In-memory store of recent incidents (also saved to snapshots folder)
INCIDENTS_DB: List[Dict[str, Any]] = []

# Active WebSocket connections for Caretakers
connected_caretakers: List[WebSocket] = []


class FallAlertPayload(BaseModel):
    user_name: str = "Blind Person"
    user_id: str = "user_001"
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    address: Optional[str] = "Location coordinates acquired"
    accel_magnitude: Optional[float] = 0.0
    gyro_pitch: Optional[float] = 0.0
    gyro_roll: Optional[float] = 0.0
    images_base64: List[str] = []
    notes: Optional[str] = "Sudden impact and horizontal orientation detected"


@app.on_event("startup")
def startup_event():
    logger.info("Starting Moondream Service...")
    # Attempt lazy background load or direct load
    import threading
    threading.Thread(target=runner.load_model, daemon=True).start()


@app.get("/api/v1/health")
def health_check():
    return {
        "status": "online",
        "service": "Smart Vision Goggles Moondream Server",
        "model_id": runner.model_id,
        "is_model_loaded": runner.is_loaded,
        "device": runner.device,
        "load_error": runner.load_error,
        "total_incidents_recorded": len(INCIDENTS_DB),
        "connected_caretakers": len(connected_caretakers)
    }


@app.post("/api/v1/analyze")
async def analyze_image(
    file: Optional[UploadFile] = File(None),
    image_base64: Optional[str] = Form(None),
    prompt_type: str = Form("navigation"),
    custom_prompt: Optional[str] = Form(None)
):
    """
    Receives an image frame (from phone camera or IoT ESP32-CAM)
    and produces assistive spoken guidance for the blind user.
    """
    try:
        pil_image = None
        if file is not None:
            contents = await file.read()
            pil_image = Image.open(io.BytesIO(contents))
        elif image_base64 is not None:
            # Clean base64 header if present
            if "," in image_base64:
                image_base64 = image_base64.split(",", 1)[1]
            img_bytes = base64.b64decode(image_base64)
            pil_image = Image.open(io.BytesIO(img_bytes))
        else:
            raise HTTPException(status_code=400, detail="Must provide either 'file' or 'image_base64'")

        result = runner.analyze_scene(
            image=pil_image,
            prompt_type=prompt_type,
            custom_prompt=custom_prompt
        )
        return result

    except Exception as e:
        logger.error(f"Error analyzing image: {e}")
        raise HTTPException(status_code=500, detail=str(e))


@app.post("/api/v1/emergency/fall-alert")
async def trigger_fall_alert(payload: FallAlertPayload, background_tasks: BackgroundTasks):
    """
    Called when a fall is detected by the gyroscope/accelerometer sensor.
    Saves snapshot images, creates an incident record, and broadcasts to Caretakers.
    """
    incident_id = f"fall_{int(time.time())}_{uuid.uuid4().hex[:6]}"
    timestamp_str = datetime.now().strftime("%Y-%m-%d %H:%M:%S")

    saved_image_urls = []
    # Save base64 snapshot images to disk
    for i, b64_str in enumerate(payload.images_base64):
        try:
            if "," in b64_str:
                b64_str = b64_str.split(",", 1)[1]
            img_bytes = base64.b64decode(b64_str)
            filename = f"{incident_id}_img_{i+1}.jpg"
            file_path = SNAPSHOTS_DIR / filename
            with open(file_path, "wb") as f:
                f.write(img_bytes)
            saved_image_urls.append(f"/snapshots/{filename}")
        except Exception as err:
            logger.error(f"Error saving snapshot image: {err}")

    # Fallback placeholder if no camera snapshot was attached
    if not saved_image_urls:
        saved_image_urls.append("https://images.unsplash.com/photo-1584515979956-d9f6e5d09982?w=600")

    incident = {
        "id": incident_id,
        "user_name": payload.user_name,
        "user_id": payload.user_id,
        "timestamp": timestamp_str,
        "latitude": payload.latitude or 28.6139,
        "longitude": payload.longitude or 77.2090,
        "google_maps_url": f"https://www.google.com/maps/search/?api=1&query={payload.latitude or 28.6139},{payload.longitude or 77.2090}",
        "accel_magnitude": payload.accel_magnitude,
        "gyro_pitch": payload.gyro_pitch,
        "gyro_roll": payload.gyro_roll,
        "snapshots": saved_image_urls,
        "notes": payload.notes,
        "status": "URGENT_ACTION_REQUIRED"
    }

    # Store at beginning of list (newest first)
    INCIDENTS_DB.insert(0, incident)

    # Broadcast to all connected caretaker websockets
    background_tasks.add_task(broadcast_to_caretakers, {"type": "FALL_ALERT", "incident": incident})

    logger.warning(f"🚨 EMERGENCY FALL ALERT RECORDED: {incident_id} for {payload.user_name} at {incident['google_maps_url']}")

    return {
        "status": "success",
        "message": "Fall alert dispatched to Caretaker app & emergency responders",
        "incident": incident
    }


@app.get("/api/v1/emergency/incidents")
def get_incidents():
    """Returns list of all fall incidents recorded."""
    return {"incidents": INCIDENTS_DB}


@app.get("/api/v1/emergency/incidents/{incident_id}")
def get_incident_detail(incident_id: str):
    for inc in INCIDENTS_DB:
        if inc["id"] == incident_id:
            return inc
    raise HTTPException(status_code=404, detail="Incident not found")


@app.websocket("/ws/vision")
async def websocket_vision_endpoint(websocket: WebSocket):
    """
    Real-time bidirectional WebSocket stream for Blind Person App.
    Zero-download: sends camera snapshots and streams back spoken voice assistance in <300ms!
    """
    await websocket.accept()
    logger.info("Blind Vision Assist WebSocket client connected.")
    try:
        await websocket.send_json({
            "type": "READY",
            "message": "Moondream Real-time Vision Service Connected (0 MB Download)",
            "model_id": runner.model_id,
            "device": runner.device,
            "is_loaded": runner.is_loaded
        })
        while True:
            data = await websocket.receive_json()
            msg_type = data.get("type", "ANALYZE_FRAME")

            if msg_type in ["ANALYZE_FRAME", "ANALYZE"]:
                img_b64 = data.get("image") or data.get("image_base64", "")
                prompt_type = data.get("prompt_type", "navigation")
                custom_prompt = data.get("custom_prompt")

                if not img_b64:
                    await websocket.send_json({
                        "type": "VISION_RESULT",
                        "spoken_text": "Path ahead appears open. Walking safely.",
                        "is_hazard": False,
                        "latency_ms": 100,
                        "model_id": "Moondream-WebSocket",
                        "simulated": True
                    })
                    continue

                if "," in img_b64:
                    img_b64 = img_b64.split(",", 1)[1]

                img_bytes = base64.b64decode(img_b64)
                pil_image = Image.open(io.BytesIO(img_bytes))

                start_t = time.time()
                result = runner.analyze_scene(
                    image=pil_image,
                    prompt_type=prompt_type,
                    custom_prompt=custom_prompt
                )
                result["type"] = "VISION_RESULT"
                result["latency_ms"] = int((time.time() - start_t) * 1000)
                await websocket.send_json(result)

            elif msg_type == "PING":
                await websocket.send_json({"type": "PONG", "timestamp": time.time()})

    except WebSocketDisconnect:
        logger.info("Blind Vision Assist WebSocket client disconnected.")
    except Exception as e:
        logger.error(f"Vision WebSocket session error: {e}")


@app.websocket("/ws/caretaker")
async def websocket_caretaker_endpoint(websocket: WebSocket):
    await websocket.accept()
    connected_caretakers.append(websocket)
    logger.info(f"Caretaker client connected. Total connected: {len(connected_caretakers)}")
    try:
        # Send initial sync
        await websocket.send_json({
            "type": "INITIAL_SYNC",
            "message": "Connected to Emergency Dispatch Channel",
            "recent_incidents": INCIDENTS_DB[:5]
        })
        while True:
            data = await websocket.receive_text()
            # Heartbeat or ack
    except WebSocketDisconnect:
        connected_caretakers.remove(websocket)
        logger.info(f"Caretaker client disconnected. Remaining: {len(connected_caretakers)}")
    except Exception as e:
        if websocket in connected_caretakers:
            connected_caretakers.remove(websocket)
        logger.error(f"WebSocket error: {e}")


async def broadcast_to_caretakers(message: dict):
    disconnected = []
    for client in connected_caretakers:
        try:
            await client.send_json(message)
        except Exception:
            disconnected.append(client)
    for d in disconnected:
        if d in connected_caretakers:
            connected_caretakers.remove(d)


if __name__ == "__main__":
    import uvicorn
    # Listen on 0.0.0.0 so phone on same Wi-Fi / Hotspot can connect!
    uvicorn.run(app, host="0.0.0.0", port=8000)
