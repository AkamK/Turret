# Turret

A camera-guided turret. The vision code finds a target in the camera feed and sends its position error over serial to the motor controller (FPGA, in progress), which drives the stepper motors.

**Current state:** tracks faces with MediaPipe. Drone tracking with a trained YOLO model is planned later.

## Repo layout

```
Turret/
  vision/
    turret.py          Face tracker: detects faces, sends X/Y error over serial
    find_camera.py     Finds the camera and serial port (used by turret.py)
    requirements.txt   Python libraries
    setup.bat          Creates the virtual environment and installs libraries
  README.md
  .gitignore
```

An `fpga/` folder for the Verilog will be added later.

## First-time setup (once per computer)

Requirements: Windows, VS Code with the Python extension, Python 3.11 (must match on both computers, since MediaPipe only supports certain Python versions).

1. Clone the repo in VS Code: Ctrl+Shift+P > "Git: Clone".
2. Run `vision\setup.bat` (double-click it or run it in a terminal). This creates a virtual environment in `vision\.venv` and installs everything in `requirements.txt`.
3. In VS Code: Ctrl+Shift+P > "Python: Select Interpreter" > choose the one with `.venv` in its path.

### What the virtual environment is

A virtual environment (venv) is a private copy of Python just for this project. Libraries installed for the project go into `vision\.venv` instead of your system-wide Python, so the two of you end up with the same library versions and nothing clashes with other projects.

- `.venv` is **not** committed (it's in `.gitignore`). Each person makes their own with `setup.bat`.
- `requirements.txt` **is** committed. It's what keeps both venvs identical.

### Activating the venv

After step 3 above, VS Code activates the venv automatically in new terminals and when you press Run. You'll see `(.venv)` at the start of the terminal prompt.

To activate it manually (from the repo root):

| Terminal | Command |
|---|---|
| PowerShell (VS Code default) | `vision\.venv\Scripts\Activate.ps1` |
| Command Prompt | `vision\.venv\Scripts\activate` |

If PowerShell gives an "execution policy" error, run this once: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`

Type `deactivate` to leave the venv.

### When to rerun setup.bat

Only after `requirements.txt` changes, for example when the other person adds a library. Running it again is safe; it skips anything already installed.

## Running the tracker

Plug in the camera and the USB-to-TTL cable, then run:

```
python vision\turret.py
```

Press `q` to quit.

**First run on a computer:** it scans for cameras and serial ports.
- One camera found: used automatically. Several found: a preview window opens for each; press any key, then type the index you want.
- The FTDI cable is detected automatically. If it can't be identified, you get a list of ports to pick from.

The choice is saved to `vision\local_config.json`. Later runs read that file and skip the scan. The file is not committed, so each computer keeps its own.

**Redo the scan** (new camera, COM port changed): `python vision\turret.py --setup`

To just list cameras and ports without running the tracker: `python vision\find_camera.py`

The face model (`blaze_face_short_range.tflite`) downloads automatically on the first run.

## Serial protocol

ASCII at 115200 baud, one line per frame:

```
err_x,err_y\n
```

Both values are pixel offsets of the target's center from the frame center. Positive `err_x` means the target is right of center; positive `err_y` means below. Nothing is sent when no face is detected. The FPGA side must parse this exact format.

## Working together

- `git pull` before you start working.
- If you add a library, add it to `requirements.txt` with its version pinned (e.g. `mediapipe==X.Y.Z`) in the same commit, and tell the other person to rerun `setup.bat`.
- Don't commit datasets, model files (`*.tflite`, `*.pt`), `.venv`, or `local_config.json`.
