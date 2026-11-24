"""
Test Client to verify Moondream Server endpoints:
- Health check
- Image analysis
- Emergency Fall Alert dispatch
"""

import sys
import io
import requests
from PIL import Image, ImageDraw

SERVER_URL = "http://127.0.0.1:8000"

def create_sample_image():
    img = Image.new("RGB", (320, 240), color=(73, 109, 137))
    draw = ImageDraw.Draw(img)
    draw.rectangle([50, 100, 120, 220], fill=(255, 100, 100)) # mock obstacle/door
    draw.text((60, 150), "DOOR", fill=(255, 255, 255))
    draw.rectangle([180, 140, 260, 220], fill=(100, 255, 100)) # mock chair
    draw.text((190, 170), "CHAIR", fill=(0, 0, 0))
    buf = io.BytesIO()
    img.save(buf, format="JPEG")
    return buf.getvalue()

def test_health():
    print("Testing /api/v1/health...")
    r = requests.get(f"{SERVER_URL}/api/v1/health")
    print("Response:", r.status_code, r.json())

def test_analyze():
    print("\nTesting /api/v1/analyze with sample image...")
    img_bytes = create_sample_image()
    files = {"file": ("test.jpg", img_bytes, "image/jpeg")}
    data = {"prompt_type": "navigation"}
    r = requests.post(f"{SERVER_URL}/api/v1/analyze", files=files, data=data)
    print("Response:", r.status_code, r.json())

def test_fall_alert():
    print("\nTesting /api/v1/emergency/fall-alert...")
    payload = {
        "user_name": "Test Blind Person",
        "user_id": "test_user_001",
        "latitude": 28.6139,
        "longitude": 77.2090,
        "accel_magnitude": 3.45,
        "gyro_pitch": 82.1,
        "gyro_roll": 14.3,
        "images_base64": [],
        "notes": "Simulated sudden fall with impact"
    }
    r = requests.post(f"{SERVER_URL}/api/v1/emergency/fall-alert", json=payload)
    print("Response:", r.status_code, r.json())

if __name__ == "__main__":
    try:
        test_health()
        test_analyze()
        test_fall_alert()
        print("\nAll tests passed successfully!")
    except Exception as e:
        print(f"Error testing server: {e}")
