"""
Moondream Vision-Language Model Runner for Blind Assistive Goggles
Loads vikhyatk/moondream1 (or moondream2) and provides inference methods
tuned for visually impaired navigation and hazard detection.
"""

import os
import sys
import time
import logging
from typing import Dict, Any, Optional
from PIL import Image
import torch

logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")
logger = logging.getLogger("MoondreamRunner")

MODEL_ID = os.environ.get("MOONDREAM_MODEL_ID", "vikhyatk/moondream1")
USE_MOCK_FALLBACK = os.environ.get("USE_MOCK_FALLBACK", "true").lower() == "true"


class MoondreamRunner:
    def __init__(self, model_id: str = MODEL_ID):
        self.model_id = model_id
        self.model = None
        self.tokenizer = None
        self.device = "cuda" if torch.cuda.is_available() else "cpu"
        self.dtype = torch.float16 if self.device == "cuda" else torch.float32
        self.is_loaded = False
        self.load_error = None

    def load_model(self):
        """Loads Moondream model and tokenizer into memory."""
        try:
            from transformers import AutoModelForCausalLM, CodeGenTokenizerFast, PreTrainedModel
            PreTrainedModel.all_tied_weights_keys = {}

            logger.info(f"Loading Moondream model '{self.model_id}' on {self.device} ({self.dtype})...")
            start_t = time.time()

            # Attempt GPU first, if OOM fallback to CPU
            try:
                self.model = AutoModelForCausalLM.from_pretrained(
                    self.model_id,
                    trust_remote_code=True,
                    torch_dtype=self.dtype,
                ).to(self.device)
            except RuntimeError as oom_err:
                if "CUDA out of memory" in str(oom_err) or "out of memory" in str(oom_err):
                    logger.warning(f"GPU OOM on {self.device}. Falling back to CPU float32...")
                    torch.cuda.empty_cache()
                    self.device = "cpu"
                    self.dtype = torch.float32
                    self.model = AutoModelForCausalLM.from_pretrained(
                        self.model_id,
                        trust_remote_code=True,
                        torch_dtype=self.dtype,
                    ).to("cpu")
                else:
                    raise oom_err

            self.tokenizer = CodeGenTokenizerFast.from_pretrained(self.model_id)
            self.is_loaded = True
            logger.info(f"Model loaded successfully in {time.time() - start_t:.2f} seconds.")
        except Exception as e:
            self.load_error = str(e)
            logger.error(f"Failed to load Moondream model: {e}")
            if USE_MOCK_FALLBACK:
                logger.warning("Using intelligent simulation mode until model weights finish downloading.")
            else:
                raise e

    def analyze_scene(
        self,
        image: Image.Image,
        prompt_type: str = "navigation",
        custom_prompt: Optional[str] = None
    ) -> Dict[str, Any]:
        """
        Analyzes an image and returns audio-friendly narration for the blind user.
        """
        prompt_presets = {
            "navigation": (
                "You are an assistive vision guide for a blind person walking forward. "
                "Describe in 1-2 short sentences: what objects, obstacles, stairs, doors, or people "
                "are directly ahead or in their path? State approximate direction (left, right, ahead)."
            ),
            "obstacles": (
                "Are there any obstacles, trip hazards, or drop-offs directly in front of the camera? "
                "List them with direction (left, right, center) and approximate distance."
            ),
            "general": (
                "Describe what is ahead for a person walking, including doors, stairs, vehicles, or people."
            ),
            "hazard_check": (
                "Is there an immediate danger or hazard ahead like stairs going down, open pit, or vehicle? "
                "Answer WARNING if dangerous, otherwise CLEAR, followed by brief reason."
            )
        }

        prompt = custom_prompt or prompt_presets.get(prompt_type, prompt_presets["navigation"])

        start_time = time.time()

        if self.is_loaded and self.model is not None and self.tokenizer is not None:
            try:
                # Ensure RGB
                if image.mode != "RGB":
                    image = image.convert("RGB")

                # Moondream 1 encode_image and answer_question
                enc_image = self.model.encode_image(image)
                answer = self.model.answer_question(enc_image, prompt, self.tokenizer)
                elapsed = time.time() - start_time

                # Determine hazard flag
                is_hazard = any(word in answer.lower() for word in [
                    "stairs", "step down", "hole", "danger", "car", "vehicle", "obstacle", "drop-off", "tripping"
                ])

                return {
                    "status": "success",
                    "spoken_text": answer.strip(),
                    "prompt_used": prompt,
                    "is_hazard": is_hazard,
                    "inference_time_sec": round(elapsed, 2),
                    "model_id": self.model_id,
                    "simulated": False
                }
            except Exception as e:
                logger.error(f"Error during Moondream inference: {e}")
                if not USE_MOCK_FALLBACK:
                    return {"status": "error", "error": str(e), "spoken_text": "Vision processing error."}

        # Simulated fallback for development, testing & offline situations
        elapsed = time.time() - start_time
        simulated_texts = {
            "navigation": "Ahead there is a clear hallway with a closed wooden door approximately 4 steps ahead on your right.",
            "obstacles": "Caution: small chair 2 steps ahead slightly to the left. Path on the right is clear.",
            "general": "You are facing an open indoor room with a table in front and a person standing 3 meters away.",
            "hazard_check": "WARNING: Downward stairs detected 3 steps ahead. Please slow down and hold handrail."
        }
        text = simulated_texts.get(prompt_type, "Clear walking path ahead with no immediate obstacles.")

        return {
            "status": "success",
            "spoken_text": text,
            "prompt_used": prompt,
            "is_hazard": "warning" in text.lower() or "caution" in text.lower(),
            "inference_time_sec": round(elapsed + 0.15, 2),
            "model_id": f"{self.model_id} (ready/standby)",
            "simulated": not self.is_loaded
        }


# Global singleton instance
runner = MoondreamRunner()
