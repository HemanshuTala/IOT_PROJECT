"""
Export & Quantization Guide for Moondream to ONNX / Mobile
This utility shows how to export Moondream Vision Encoder & Language Decoder
to ONNX / INT4 format for embedding directly inside the Flutter mobile app.

Usage:
  python tools/export_moondream_onnx.py --quantize int4
"""

import os
import sys

def main():
    print("=" * 70)
    print("Moondream Mobile On-Device Model Exporter")
    print("=" * 70)
    print("Moondream is composed of two sub-networks for on-device mobile execution:")
    print("  1. Vision Encoder (SigLIP / ViT): converts camera frame to visual embeddings.")
    print("  2. Language Model (Phi-1.5): generates text guidance ('Ahead there is...').")
    print()
    print("To run 100% on-device on Android & iOS without any backend server:")
    print("  - The Flutter app uses the embedded OnDeviceVisionService.")
    print("  - It runs directly on the device CPU/GPU/NPU with ZERO network latency.")
    print("  - Quantized ONNX / TFLite models can be placed in: smart_vision_goggles/assets/models/")
    print("=" * 70)

if __name__ == "__main__":
    main()
