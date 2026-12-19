<!-- AI GENERATED -->
**AI GENERATED** — Project documentation based on SPARK-3D development and testing.

# SPARK-3D | FPGA 3D Graphics Hardware Accelerator

SPARK-3D is a custom fixed-function 3D graphics accelerator developed for ECE 385 (Digital Systems Laboratory) at the University of Illinois Urbana-Champaign, Fall 2026. The design implements a real-time graphics pipeline in SystemVerilog on a Xilinx Spartan-7 FPGA, with external DDR3L framebuffer storage, HDMI video output, and interactive USB keyboard controls.

The demonstrated application renders a rotating 3D cube with perspective projection, directional lighting, pixel shading, and user-controlled translation, rotation, and zoom. Graphics computation runs in dedicated RTL; a MicroBlaze soft processor handles keyboard input and writes control commands over AXI4-Lite.

## Features and performance

| Feature | Specification |
| --- | --- |
| Target FPGA | Xilinx Spartan-7 XC7S50 (Urbana board) |
| Design tools | Vivado 2022.2, Vitis 2022.2 |
| RTL language | SystemVerilog / Verilog |
| Graphics clock | 100 MHz |
| Framebuffer resolution | 320 × 240 pixels |
| HDMI output | 640 × 480 pixels |
| Pixel format | RGB444, stored in 16-bit framebuffer entries |
| Observed rendering rate | Approximately 30 FPS in the demonstrated cube scene |
| Rotation precision | 256 angular steps per axis (1.40625° per step) |
| Memory subsystem | DDR3L, Xilinx MIG, 64-bit AXI data path |
| Frame buffering | Two external-memory framebuffers |
| Pixel shader | Four-stage pipeline with ready/valid backpressure |
| User interface | USB HID keyboard, MicroBlaze C firmware, on-screen FPS counter |

## Architecture

```mermaid
flowchart TD
    KB[USB HID keyboard] --> USB[MAX3421E USB host / SPI]
    USB --> MB[MicroBlaze C firmware]
    MB --> CTRL[AXI4-Lite control register]
    CTRL --> ANIM[Animation controller]
    ROM[Cube geometry and normal ROM] --> GEO[Geometry pipeline]
    ANIM --> GEO
    GEO --> RAST[Triangle rasterizer / backface culling]
    RAST --> SHADER[Four-stage pixel shader]
    SHADER --> FIFO[Asynchronous write FIFO]
    FIFO --> AXI[AXI framebuffer writer]
    AXI --> DDR[DDR3L / MIG: framebuffers A and B]
    DDR --> READ[AXI burst reader / BRAM line buffers]
    READ --> HDMI[HDMI scanout and FPS overlay]
    HDMI --> DISP[640 × 480 display]
    RAST -. frame completion coordination .-> SWAP[Framebuffer swap control]
    SWAP -. front/back selection .-> DDR
```

### Rendering pipeline

1. **Geometry:** A ROM supplies cube triangles, face normals, and colors. Fixed-point arithmetic and sine/cosine lookup tables implement independent X, Y, and Z rotations.
2. **Projection:** An iterative signed divider performs perspective projection, converting transformed 3D coordinates to screen coordinates. Invalid projections are rejected.
3. **Lighting:** Rotated face normals are used for directional diffuse lighting and flat shading.
4. **Rasterization:** Signed edge functions, incremental edge updates, and backface culling determine triangle coverage. An FSM coordinates triangle processing and framebuffer clearing.
5. **Pixel shading:** A four-stage pipeline applies screen-space light attenuation. Pixel metadata follows the color through the pipeline; ready/valid flow control prevents loss of writes when the memory subsystem stalls. Completion waits for the pipeline to drain.
6. **Memory:** An asynchronous FIFO crosses from the graphics clock domain to the MIG clock domain. A dedicated AXI writer updates the back framebuffer, and burst reads supply scanout. Framebuffer swaps occur at safe frame boundaries after rendering and outstanding writes complete.
7. **Display:** The HDMI subsystem upscales the framebuffer to 640 × 480 and displays a real-time FPS overlay.

The lighting is directional flat shading plus screen-space attenuation, not shadow mapping or physically based rendering. The demonstrated renderer uses a fixed cube mesh; it is not a general-purpose programmable GPU or a fabricated ASIC.

## Hardware and software requirements

- Urbana Spartan-7 FPGA board with DDR3L and HDMI output.
- USB HID keyboard connected to the board's USB host port.
- HDMI monitor and cable.
- USB JTAG/programming connection and USB UART connection to the workstation.
- Xilinx Vivado and Vitis 2022.2 with Spartan-7 device support.

## Project setup

The following paths describe the working lab deployment. If the project is stored on the university network drive (`U:`), copy the complete `spark3d` directory to `C:\spark3d` before opening the tools. Running the Vitis workspace directly from the network drive previously caused launch problems; local execution was verified on a second workstation.

| Item | Working path / name |
| --- | --- |
| Vivado project | `C:/spark3d/7_1/7_1.xpr` |
| Custom HDMI IP repository | `C:/spark3d/ip_repo/hdmi_text_controller_1_0/` |
| FPGA bitstream | `C:/spark3d/7_1/7_1.runs/impl_1/mb_hdmi_top.bit` |
| Vitis workspace | `C:/spark3d/spark3d_keyboard_recovery_ws/` |
| Vitis hardware platform | `spark3d_hw` |
| Vitis application | `spark3d_usb` |
| Vitis system project | `spark3d_usb_system` |
| Application ELF | `C:/spark3d/spark3d_keyboard_recovery_ws/spark3d_usb/Debug/spark3d_usb.elf` |
| Vitis launch configuration | `SPARK3D_portable` |

Keep the Vivado project, custom IP repository, memory initialization files, exported hardware platform (`.xsa`), bitstream (`.bit`), firmware source, and ELF together. Paths may need adjustment if the project is extracted to a different location.

### 1. Program the FPGA

1. Connect the board, HDMI monitor, and USB keyboard.
2. Open the Vivado project.
3. Open **Hardware Manager → Open Target → Auto Connect**.
4. Select the FPGA and program it with the working `mb_hdmi_top.bit`.
5. Confirm that the cube appears and the FPS overlay updates before launching the firmware.

To regenerate the hardware, ensure the custom IP repository and all source files are available, regenerate block-design output products as necessary, then run synthesis, implementation, and bitstream generation. If the hardware design changes, export the matching XSA and update the Vitis platform before rebuilding the firmware. A complete clean rebuild on a second workstation was not independently confirmed in the development notes; the transferred bitstream and ELF were successfully run there.

### 2. Launch the MicroBlaze firmware

The most reliable tested launch procedure is to use the **XSCT console** after programming the FPGA in Vivado:

```tcl
connect
targets
targets -set -filter {name =~ "MicroBlaze #0*"}
stop
dow "C:/spark3d/spark3d_keyboard_recovery_ws/spark3d_usb/Debug/spark3d_usb.elf"
con
```

`dow` downloads the ELF to the selected processor; `con` starts execution. This method avoids reprogramming or resetting the entire FPGA system during application launch.

Alternatively, use the `SPARK3D_portable` Vitis run configuration from the local C: drive. When launching onto an already programmed FPGA, keep application download enabled and disable **Program FPGA**, **Reset entire system**, **Reset processor**, and **Stop at main** for the tested launch procedure.

### 3. Connect the UART terminal

| Setting | Value |
| --- | --- |
| Baud rate | 115200 |
| Data bits | 8 |
| Parity | None |
| Stop bits | 1 |
| Flow control | None |

Select the board's actual COM port in Windows Device Manager. COM23 was used on one workstation but is not universal.

A successful USB initialization should identify the MAX3421E and keyboard, reach `USB_STATE_RUNNING (0x40)`, and print keyboard reports when keys are pressed. With the GPU-enabled firmware, keyboard reports are translated into control-register writes.

## Keyboard controls

| Key | Action |
| --- | --- |
| W / S | Move closer / farther along Z |
| A / D | Move left / right along X |
| Space / Shift | Move up / down along Y |
| C / V | Zoom in / out |
| Up / Down arrows | Toggle X-axis rotation in opposite directions |
| Left / Right arrows | Toggle Y-axis rotation in opposite directions |
| Z / X | Toggle Z-axis rotation in opposite directions |
| Esc | Pause/resume all rotation without discarding axis settings |
| R | Reset position, orientation, and zoom; stop rotation |

Movement and zoom are held-key controls. Rotation is edge-triggered: press the same direction again to stop, or the opposite direction to reverse. Multiple rotation axes and movement commands can be active simultaneously.

## Memory map and GPU control register

| Address | Function |
| --- | --- |
| `0x80000000` | DDR3 framebuffer A |
| `0x80040000` | DDR3 framebuffer B |
| `0x44A00000` | HDMI / GPU AXI4-Lite peripheral base |
| `0x44A0202C` | GPU control register (32-bit) |

Each 320 × 240 framebuffer occupies 153,600 bytes (150 KiB) with 16-bit pixel storage.

| Bits | Function |
| --- | --- |
| 0–3 | W, S, A, D movement |
| 4–5 | Space, Shift movement |
| 6–7 | C, V zoom |
| 9:8 | X-axis rotation mode |
| 11:10 | Y-axis rotation mode |
| 13:12 | Z-axis rotation mode |
| 14 | Global rotation pause |
| 15 | Pose-reset toggle |
| 31:16 | Reserved |

For each rotation field, `00` = stopped, `01` = positive, `10` = negative; `11` is treated as stopped. Bit 15 triggers reset when its value changes rather than remaining asserted. The default control word is `0x00000400` (positive Y-axis rotation).

## Verification and engineering results

Development included self-checking RTL simulations, timing analysis, JTAG-to-AXI memory tests, and physical FPGA bring-up. Reported regression results include:

| Test | Result |
| --- | --- |
| Geometry checks | 3,144 passed |
| Animation transactions (geometry regression) | 128 passed |
| Signed divider | 270 tests passed |
| Perspective projection | 275 tests passed |
| End-to-end rendering regression | 5 frames / 60 triangles passed |
| Framebuffer writes in end-to-end simulation | 478,549 (384,000 background + 94,549 shaded) |
| Stalled write cycles exercised in simulation | 191,033 |
| Observed hardware rendering | Approximately 30 FPS, with interactive cube controls demonstrated |

The write and stall counts are simulation results, not measured hardware throughput. Timing closure was achieved for the pipelined shader implementation; the exact timing and utilization of any newly rebuilt final bitstream should be checked in Vivado reports rather than inferred from earlier builds.

Key challenges addressed:

- **Memory integration and CDC:** Migrated rendering to external DDR3L, coordinated AXI transactions and asynchronous FIFO handshakes, and verified memory access through JTAG readback.
- **Framebuffer tearing:** Implemented double buffering and safe frame swaps to eliminate visible flicker in the tested cube animation.
- **Timing closure:** Replaced a long combinational pixel-shading path with a four-stage pipeline and preserved data through backpressure and drain cycles.
- **USB integration:** Corrected missing top-level USB signal connections and removed an obsolete seven-segment GPIO write that caused the keyboard polling application to stall.
- **Deployment:** Successfully transferred and ran the project on another lab workstation using local storage and the XSCT launch procedure.

## Troubleshooting

### Cube renders, but keyboard input does not affect it

First confirm that the keyboard reports change in the UART terminal. Check that the downloaded ELF is the GPU-enabled `spark3d_usb.elf`, not the original Lab 6.2 keyboard-only firmware. Make sure MicroBlaze is running.

While holding W, read the control register in XSCT, then release W and read it again:

```tcl
mrd 0x44A0202C
```

With default Y rotation enabled and no other controls active, the expected values are `0x00000401` while W is held and `0x00000400` when it is released. Other active rotations, pause state, or reset-toggle state can change the upper bits; bit 0 should still follow W.

To isolate the GPU from firmware, stop MicroBlaze and manually enable Y-axis rotation:

```tcl
stop
mwr 0x44A0202C 0x00000400
mrd 0x44A0202C
con
```

Observe the cube before resuming the CPU, since the firmware can overwrite the manual control word. If the register changes with key presses but the cube does not respond, investigate the loaded hardware design and the control path rather than the USB decoder alone.

### Black screen or 0 FPS after launching Vitis

Reprogram the known-good bitstream using Vivado Hardware Manager, verify that the cube renders, then download and execute the ELF using XSCT. Avoid resetting the entire system from Vitis. A previous black-screen incident was recovered using this method; the underlying reset behavior was not fully diagnosed.

### JTAG target or workspace errors

Copy the project from `U:` to `C:\spark3d`, open the local Vitis workspace, and select the current MicroBlaze target using XSCT instead of relying on a saved cable/device identifier. Confirm that the ELF exists at the specified path.

### USB reports stop after one line

Ensure that the firmware does not call the old Lab 6.2 `printHex()` function or write to an uninitialized `Gpio_hex` peripheral. The GPU project does not use the original USB keycode display GPIO. Keep the tested USB drivers intact unless further investigation establishes a driver-specific fault.

## Limitations and future development

- The demonstrated scene is a fixed cube; arbitrary mesh loading and a programmable shader ISA are not implemented.
- Depth buffering, texture mapping, and general-purpose graphics APIs are potential extensions, not current features.
- Future memory optimizations could include burst/coalesced pixel writes, bounding-box rasterization, and improved scheduling toward 60 FPS. 60 FPS has not been demonstrated.
- A future ASIC implementation or PCIe integration would be a separate development phase; neither is claimed as part of the current FPGA implementation.

## Development context

ECE 385 — Digital Systems Laboratory, Fall 2026, University of Illinois Urbana-Champaign.

Project development included RTL architecture, fixed-point arithmetic, FPGA synthesis and implementation, functional verification, static timing analysis, clock-domain crossing, AXI memory systems, embedded C firmware, and hardware/software debugging. This README is AI-generated from the project development record; the actual submitted RTL, firmware, build artifacts, and board tests remain the authoritative sources for implementation details.
