# Turret

A two-axis camera turret that finds a face and keeps it centered. A Python vision pipeline detects the target and streams its position error over UART to an FPGA, where a PID controller written in Verilog drives two stepper motors.

<!-- TODO: add a GIF or short clip of the turret following someone: ![Turret tracking a face](docs/images/demo.gif) -->

**Current state:** face tracking with MediaPipe and full PID control on the FPGA. Drone tracking with a custom-trained YOLO model is planned next.

## How it works

```mermaid
flowchart LR
    A[Camera] --> B[Python + MediaPipe<br/>face detection]
    B -- "UART 115200<br/>'x,y\n'" --> C[UART receiver]
    subgraph FPGA [DE10-Lite FPGA]
        C --> D[Decoder]
        D --> W[Watchdog]
        D --> P[P] & I[I] & DD[D]
        W -. target lost .-> P & I & DD
        P & I & DD --> S[Summer + saturation]
        S --> M[Phase-accumulator<br/>step generator]
    end
    M --> N[ULN2003 drivers] --> O[28BYJ-48 steppers<br/>pan + tilt]
```

1. **Vision (PC):** each camera frame goes through MediaPipe's face detector. The largest face is taken as the target, and its offset from the frame center (in pixels) is sent as an ASCII line like `120,-45\n`.
2. **Receive and decode (FPGA):** a UART receiver turns the serial bits into bytes, and a small state machine parses them into signed X and Y errors, with a one-cycle `valid` pulse per complete message. Malformed messages are dropped and the parser resynchronizes on the next newline.
3. **Control (FPGA):** each axis has its own P, I and D blocks. Their outputs are clamped, summed, and clamped again.
4. **Motion (FPGA):** the controller output sets a step *rate*, not a position. A phase accumulator turns that rate into step pulses without any division, and the steps drive a half-step coil sequence through ULN2003 drivers.

## Hardware

| Part | Use |
|---|---|
| Terasic DE10-Lite (Intel MAX 10, 10M50DAF484C7G) | Runs the receiver, controller and step generation |
| 2x 28BYJ-48 stepper motor + ULN2003 driver board | Pan and tilt axes |
| USB-to-UART adapter (3.3 V logic) | PC to FPGA link |
| USB webcam | Vision input |
| 5 V supply | Motor power (shared ground with the FPGA) |

<!-- TODO: add a photo of the assembled turret and wiring: ![Hardware](docs/images/hardware.jpg) -->

## FPGA design

All modules are in `fpga/src/`.

| Module | What it does |
|---|---|
| `reciever`, `baudClkGenl`, `synchroniser`, `edgeDetector`, `shiftRegister` | UART receiver (8N1, 115200 baud) |
| `decoder` | 3-state FSM that parses `x,y\n` into signed 11-bit X/Y plus a `valid` pulse; resyncs after bad data |
| `watchdog` | Raises `target_lost` if no message arrives within a timeout |
| `p_controller` | `Kp * error`, with a deadzone that ramps smoothly from zero |
| `i_controller` | Accumulates error once per message; clamped sum (anti-windup), cleared on target loss |
| `d_controller` | `Kd * (error - previous error)`, latched per message; skips the first sample after a loss to avoid derivative kick |
| `summer` | Clamps each term, adds them, clamps the total to the motor's maximum step rate |
| `driver` | Phase-accumulator step generator and half-step coil sequence |
| `topLevel` | Wires everything together for both axes; all gains and limits are parameters |

Some design decisions worth noting:

- **Rate control, not position control.** The motor integrates step rate into position, so P alone centers a still target with no steady-state error. The I term is only needed to remove lag on a moving target.
- **Phase accumulator for speed.** Step rate = `f_clk * increment / 2^32`, so speed is directly proportional to the controller output and needs only an adder.
- **Fixed-point gains.** Fractional `Ki` and `Kd` are an integer multiply followed by an arithmetic shift.
- **Everything updates once per camera frame.** The controllers act on each `valid` pulse and hold their outputs between frames, while the step generator runs continuously at 50 MHz.

### Tuned gains

| Gain | Value |
|---|---|
| Kp | 450 |
| Kd | 150 |
| Ki | 1/16 (`KI = 1`, `KI_SHIFT = 4`) |
| Deadzone | 5 px |
| Max step rate | 700 steps/s |

Tuned by hand on the hardware: Kp was raised until the turret oscillated (around 650) and backed off, Kd was added to damp the overshoot and allow a higher Kp, and a small Ki was added to reduce lag on a target walking across the frame. The vision pipeline runs at 640x480, at about 9 FPS indoors and up to 22 FPS in brighter light (the webcam lowers its frame rate in dim light). Camera latency is the main limit on how aggressive the gains can be.

### Simulation

Testbenches are in `fpga/sim/` and run in ModelSim (Intel FPGA Starter Edition) or Icarus Verilog. For example, with Icarus from the `fpga` folder:

```
iverilog -o sim/tb sim/decoder_tb.v src/decoder.v
vvp sim/tb
```

<!-- TODO (optional): a ModelSim waveform screenshot: docs/images/waveform.png -->

## Serial protocol

ASCII at 115200 baud, 8N1, one line per frame:

```
err_x,err_y\n
```

Both values are the pixel offset of the target's center from the frame center. Positive `err_x` means right of center, positive `err_y` means below center. Nothing is sent when no face is detected; the FPGA treats a gap longer than the watchdog timeout as a lost target and stops.

## Repo layout

```
Turret/
  vision/
    turret.py          Face detection, sends X/Y error over serial
    find_camera.py     Finds the camera index and serial port
    requirements.txt   Pinned Python dependencies
    setup.bat          Creates the virtual environment and installs dependencies
  fpga/
    src/               Verilog design
    sim/               Testbenches
    *.qpf, *.qsf       Quartus project
  README.md
```

## Getting started

### Vision (Windows, Python 3.11)

1. Clone the repo.
2. Run `vision\setup.bat`. It creates a virtual environment in `vision\.venv` and installs the pinned dependencies.
3. Activate it (`vision\.venv\Scripts\Activate.ps1` in PowerShell), or select the `.venv` interpreter in VS Code.
4. Plug in the camera and the USB-to-UART adapter, then run `python vision\turret.py`. Press `q` to quit.

On the first run the script scans for cameras and serial ports, asks if there is more than one, and saves the choice to `vision\local_config.json`. Run with `--setup` to scan again. The face model downloads automatically.

### FPGA (Quartus Prime Lite 18.1)

1. Open the `.qpf` in `fpga/`. The top-level entity is `topLevel`.
2. Compile, then program the DE10-Lite with the `.sof` from `output_files/`.
3. Pin assignments used:

| Signal | Pin | Connects to |
|---|---|---|
| `clk` | PIN_P11 | 50 MHz onboard clock |
| `rst_n` | PIN_B8 | KEY0 (active low) |
| `uart_rx` | PIN_AB2 | Adapter TX (3.3 V) |
| `GPIO[0..3]` | V7, V8, V9, V10 | Pan driver IN1-IN4 |
| `GPIO[4..7]` | W7, W8, W9, W10 | Tilt driver IN1-IN4 |

The adapter must use 3.3 V logic; 5 V on a GPIO pin can damage the MAX 10.

## Roadmap

- Track drones instead of faces with a custom-trained YOLOv8 model
- Self-contained unit: onboard computer for vision, a carrier board for the FPGA and drivers, a single power input, and a slip ring on the pan axis
- Feedforward from the target's estimated velocity to reduce lag on fast targets

## Authors

- [Akam](https://github.com/AkamK)
- Noah
