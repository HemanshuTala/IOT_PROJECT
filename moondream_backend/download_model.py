"""
Download & Cache script for Moondream model.
Run this script to pre-download the model weights:
python download_model.py
"""

import sys
import time
import torch
from transformers import AutoModelForCausalLM, CodeGenTokenizerFast

MODEL_ID = "vikhyatk/moondream1"

def main():
    print("=" * 60)
    print(f"Pre-downloading Moondream model: {MODEL_ID}")
    print(f"CUDA Available: {torch.cuda.is_available()}")
    print("=" * 60)

    start_time = time.time()
    try:
        print(f"Downloading tokenizer for {MODEL_ID}...")
        tokenizer = CodeGenTokenizerFast.from_pretrained(MODEL_ID)
        print("Tokenizer ready!")

        print(f"Downloading model weights for {MODEL_ID} (this may take several minutes on first download)...")
        model = AutoModelForCausalLM.from_pretrained(
            MODEL_ID,
            trust_remote_code=True,
            torch_dtype=torch.float32,
        )
        print("Model downloaded and verified successfully!")
        print(f"Total time taken: {time.time() - start_time:.2f} seconds.")
    except Exception as e:
        print(f"Error during download: {e}", file=sys.stderr)
        sys.exit(1)

if __name__ == "__main__":
    main()
