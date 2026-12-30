"""Face tracker: finds the largest face and sends its X/Y error from frame center over serial.

Run:    python vision\\turret.py
Redo camera/port selection:    python vision\\turret.py --setup
"""
import json
import sys
import time
import urllib.request
from pathlib import Path

import cv2
import mediapipe as mp
import serial
from mediapipe.tasks import python
from mediapipe.tasks.python import vision

import find_camera

# ---------------- Settings (same on every computer) ----------------
BAUD_RATE = 115200
CAMERA_WIDTH = 640      # resolution requested from the camera (it may ignore this)
CAMERA_HEIGHT = 480
FPS = 30
PROCESS_WIDTH = 640     # frames wider than this are shrunk before detection (keeps aspect ratio)
MIN_CONFIDENCE = 0.6
PRINT_SENT = False      # True prints every message sent over serial (floods the terminal)

HERE = Path(__file__).parent
CONFIG_PATH = HERE / "local_config.json"  # per-computer: camera index + COM port
MODEL_PATH = HERE / "blaze_face_short_range.tflite"
MODEL_URL = ("https://storage.googleapis.com/mediapipe-models/face_detector/"
             "blaze_face_short_range/float16/latest/blaze_face_short_range.tflite")


def load_config(force_setup=False):
    """Read local_config.json, or create it by scanning for the camera and port."""
    if CONFIG_PATH.exists() and not force_setup:
        return json.loads(CONFIG_PATH.read_text())

    print("Setting up this computer...")
    config = {
        "camera_index": find_camera.pick_camera(),
        "com_port": find_camera.pick_com_port(),
    }
    CONFIG_PATH.write_text(json.dumps(config, indent=2))
    print(f"Saved to {CONFIG_PATH.name}. Run with --setup to change it.\n")
    return config


def download_model():
    if not MODEL_PATH.exists():
        print("Downloading face model...")
        urllib.request.urlretrieve(MODEL_URL, MODEL_PATH)


def make_detector():
    options = vision.FaceDetectorOptions(
        base_options=python.BaseOptions(model_asset_path=str(MODEL_PATH)),
        running_mode=vision.RunningMode.VIDEO,
        min_detection_confidence=MIN_CONFIDENCE,
    )
    return vision.FaceDetector.create_from_options(options)


def detect(detector, frame, timestamp_ms):
    """Return a list of boxes (x1, y1, x2, y2) clamped to the frame.

    This is the only face-specific part. To track drones later, replace this
    function with a YOLO version that returns boxes in the same format.
    """
    h, w = frame.shape[:2]
    rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
    result = detector.detect_for_video(mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb), timestamp_ms)

    boxes = []
    for det in result.detections:
        b = det.bounding_box
        x1, y1 = max(0, b.origin_x), max(0, b.origin_y)
        x2, y2 = min(w - 1, b.origin_x + b.width), min(h - 1, b.origin_y + b.height)
        boxes.append((x1, y1, x2, y2))
    return boxes


def draw(frame, box, center, err_x, err_y):
    x1, y1, x2, y2 = box
    cx, cy = center
    h, w = frame.shape[:2]
    cv2.rectangle(frame, (x1, y1), (x2, y2), (0, 255, 0), 2)
    cv2.circle(frame, (cx, cy), 6, (0, 0, 255), -1)
    cv2.line(frame, (w // 2, h // 2), (cx, cy), (0, 255, 255), 2)
    cv2.putText(frame, f"err_x: {err_x}", (10, 30), cv2.FONT_HERSHEY_SIMPLEX, 0.8, (255, 255, 255), 2)
    cv2.putText(frame, f"err_y: {err_y}", (10, 60), cv2.FONT_HERSHEY_SIMPLEX, 0.8, (255, 255, 255), 2)


def main():
    config = load_config(force_setup="--setup" in sys.argv)
    download_model()
    detector = make_detector()

    ser = serial.Serial(config["com_port"], BAUD_RATE, timeout=1, write_timeout=0)
    time.sleep(2)  # let the serial link settle

    cap = cv2.VideoCapture(config["camera_index"], cv2.CAP_DSHOW)
    # MJPG lets many webcams run at full frame rate on Windows; set it before the resolution
    cap.set(cv2.CAP_PROP_FOURCC, cv2.VideoWriter_fourcc(*"MJPG"))
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, CAMERA_WIDTH)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, CAMERA_HEIGHT)
    cap.set(cv2.CAP_PROP_FPS, FPS)
    if not cap.isOpened():
        raise RuntimeError(f"Could not open camera {config['camera_index']}. Try --setup.")

    t0 = time.time()
    first_frame = True
    fps_count, fps_t, fps_shown = 0, time.time(), 0
    while True:
        ret, frame = cap.read()
        if not ret:
            break

        # Shrink large frames so detection runs faster (less delay in the control loop)
        cam_h, cam_w = frame.shape[:2]
        if cam_w > PROCESS_WIDTH:
            frame = cv2.resize(frame, (PROCESS_WIDTH, cam_h * PROCESS_WIDTH // cam_w))
        h, w = frame.shape[:2]
        if first_frame:
            print(f"Camera gives {cam_w}x{cam_h}, processing at {w}x{h}")
            first_frame = False

        # Frame rate, printed once per second and shown on screen
        fps_count += 1
        if time.time() - fps_t >= 1:
            fps_shown = fps_count
            print(f"FPS: {fps_shown}")
            fps_count, fps_t = 0, time.time()

        cx0, cy0 = w // 2, h // 2
        cv2.line(frame, (cx0, 0), (cx0, h), (255, 255, 255), 2)
        cv2.line(frame, (0, cy0), (w, cy0), (255, 255, 255), 2)

        boxes = detect(detector, frame, int((time.time() - t0) * 1000))
        if boxes:
            # Track the largest box (assumed closest)
            box = max(boxes, key=lambda b: (b[2] - b[0]) * (b[3] - b[1]))
            cx, cy = (box[0] + box[2]) // 2, (box[1] + box[3]) // 2
            err_x, err_y = cx - cx0, cy - cy0

            try:
                ser.reset_output_buffer()
                ser.write(f"{err_x},{err_y}\n".encode())
                if PRINT_SENT:
                    print(f"Sent: {err_x}, {err_y}")
            except Exception as e:
                print(f"Serial error: {e}")

            draw(frame, box, (cx, cy), err_x, err_y)

        cv2.putText(frame, f"FPS: {fps_shown}", (10, h - 15), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (255, 255, 255), 2)
        cv2.imshow("Turret (q to quit)", frame)
        if cv2.waitKey(1) & 0xFF == ord("q"):
            break

    cap.release()
    cv2.destroyAllWindows()
    detector.close()
    ser.close()


if __name__ == "__main__":
    main()
