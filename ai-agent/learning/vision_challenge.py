"""
learning/vision_challenge.py - Camera-Based Real-World Learning evaluator
with strict confidence threshold gating.
"""

from dataclasses import dataclass


@dataclass
class VisionResult:
    accepted: bool
    message: str


def evaluate_vision_response(
    detected_label: str,
    confidence: float,
    target_prompt: str,
    threshold: float = 0.72,
) -> VisionResult:
    if confidence < threshold or not detected_label.strip():
        return VisionResult(
            accepted=False,
            message="I'm not completely sure. Can you show me a clearer picture?",
        )

    label_clean = detected_label.strip().lower()
    target_clean = target_prompt.strip().lower()
    if target_clean in label_clean or label_clean in target_clean:
        return VisionResult(
            accepted=True,
            message=f"Waah! Bilkul sahi — ye {detected_label} hai! Shabash!",
        )
    return VisionResult(
        accepted=False,
        message=f"Ye {detected_label} lag raha hai. Chalo {target_prompt} dhoondh kar dikhao!",
    )
