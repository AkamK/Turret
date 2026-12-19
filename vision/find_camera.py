"""Find the camera index and serial port for this computer.

Used by turret.py on first run. Can also be run by itself to list devices:
    python vision\\find_camera.py
"""
import cv2
import serial.tools.list_ports

MAX_CAMERA_INDEX = 10
FTDI_VENDOR_ID = 0x0403  # USB vendor ID of the FTDI USB-to-TTL cable


def find_cameras():
    """Return a list of (index, frame) for every camera that opens and returns a frame."""
    found = []
    for i in range(MAX_CAMERA_INDEX):
        cap = cv2.VideoCapture(i, cv2.CAP_DSHOW)
        if cap.isOpened():
            ok, frame = cap.read()
            if ok:
                found.append((i, frame))
        cap.release()
    return found


def ask_choice(prompt, options):
    """Ask until the user types one of the options."""
    while True:
        choice = input(f"{prompt} {options}: ").strip()
        if choice in [str(o) for o in options]:
            return type(options[0])(choice)
        print("Not one of the options, try again.")


def pick_camera():
    cameras = find_cameras()
    if not cameras:
        raise RuntimeError("No cameras found. Check that the camera is plugged in.")
    if len(cameras) == 1:
        print(f"Found one camera at index {cameras[0][0]}.")
        return cameras[0][0]

    # Several cameras: show a frame from each so the user can tell them apart
    print("Several cameras found. Look at the preview windows, then press any key in one of them.")
    for i, frame in cameras:
        cv2.imshow(f"Camera index {i}", frame)
    cv2.waitKey(0)
    cv2.destroyAllWindows()
    return ask_choice("Which camera index should the turret use?", [i for i, _ in cameras])


def pick_com_port():
    ports = list(serial.tools.list_ports.comports())
    if not ports:
        raise RuntimeError("No serial ports found. Check that the USB-to-TTL cable is plugged in.")

    ftdi = [p for p in ports if p.vid == FTDI_VENDOR_ID]
    if len(ftdi) == 1:
        print(f"Found FTDI cable on {ftdi[0].device}.")
        return ftdi[0].device

    print("Could not identify the FTDI cable automatically. Available ports:")
    for p in ports:
        print(f"  {p.device}: {p.description}")
    return ask_choice("Which port should the turret use?", [p.device for p in ports])


if __name__ == "__main__":
    print("Cameras:")
    for i, frame in find_cameras():
        h, w = frame.shape[:2]
        print(f"  index {i}: {w}x{h}")
    print("Serial ports:")
    for p in serial.tools.list_ports.comports():
        tag = "  <- FTDI" if p.vid == FTDI_VENDOR_ID else ""
        print(f"  {p.device}: {p.description}{tag}")
