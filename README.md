# FPGA DJ

**Team Members:** Jake Carbone, Matthew DiPoppo, Herbert Bonds, Marco Gonzales
**Project Demo Video:** [Watch Demo on YouTube](https://youtu.be/C38gkGwimcw)
**Drive Link:** [here](https://drive.google.com/file/d/1Inb-x9R94VZfJTRM17g_-RkElrEl9t9D/view?t=520.899)
---

## Overview of the Project
This project turns a Digilent Nexys A7-100T FPGA into a hardware DJ controller for **Mixxx**. Using the onboard switches and pushbuttons, you can play/pause tracks, toggle audio stems, adjust 3-band EQs, apply filters/effects, trigger cue points, and shift BPM or musical key. 

Because the board has a limited number of physical switches, `SW[15:14]` acts as a 2-bit mode selector to switch between four control modes. Whenever a control is adjusted, the FPGA packages the command into a standard 3-byte MIDI Control Change (CC) packet (`0xB0`, `Controller ID`, `Value`) and transmits it over USB UART at 115,200 baud to a C++ bridge program on the PC, which forwards the MIDI messages to Mixxx. The onboard 7-segment display shows the active mode on the right and the current setting's value on the left.

---

## Hardware & Software Requirements
* **Hardware:** Digilent Nexys A7-100T FPGA board & Micro-USB cable
* **FPGA Tools:** Xilinx Vivado
* **PC Software (Windows):**
  * [Mixxx](https://mixxx.org/) (DJ Software)
  * [loopMIDI](https://www.tobias-erichsen.de/software/loopmidi.html) (Virtual MIDI loopback driver)
  * C++ Compiler (e.g., MinGW `g++` or MSVC, if recompiling the bridge)

---

## How to Run the Project

### 1. Hardware & Virtual MIDI Setup
1. Install **Mixxx** and **loopMIDI** on your PC.
2. Open **loopMIDI**, type `FPGA_DJ` as the port name, and click **`+`** to create the virtual MIDI port. Leave loopMIDI running in the background.
3. Open Xilinx Vivado, add all `.v` files and the `nexys_a7.xdc` constraints file from the code directory, generate the bitstream, and program the Nexys A7 board.
4. Connect the FPGA to your PC via USB and turn the board on. Check **Device Manager > Ports (COM & LPT)** to find the board's COM port (e.g., `COM4`).

### 2. Start the Serial-to-MIDI Bridge
1. Open a terminal in the project's code directory. (If `fpga_midi_bridge.exe` is not yet compiled, compile it with `g++ -O2 fpga_midi_bridge.cpp -o fpga_midi_bridge.exe -lwinmm`).
2. Run the bridge executable using your FPGA's COM port:
   ```bash
   ./fpga_midi_bridge.exe COM4 FPGA_DJ
   ```
   *(Replace `COM4` with your actual COM port).*

### 3. Configure Mixxx
1. Open **Mixxx** and go to **Options > Preferences > Controllers**.
2. Select **`FPGA_DJ`** from the list, check **Enabled**, and use the **Learning Wizard** (or load the included MIDI mapping) to map the FPGA controls to Mixxx functions.
3. Load a track into Mixxx and use the switches and buttons on the FPGA to control playback and effects.

---

## Code Structure

### Verilog HDL (FPGA Hardware)
* **`top_fpga_dj.v`** – Top-level module that instantiates all submodules and wires them together to the physical board pins.
* **`input_conditioner.v`** – Filters out mechanical switch/button bounce (10 ms debounce) and generates clean steady levels and 1-cycle edge pulses. Also handles system resets via `CPU_RESETN`.
* **`dj_state_controller.v`** – Core control logic. Decodes the 4 modes (`SW[15:14]`), stores saved parameter values across mode switches, scales 4-bit inputs to 7-bit MIDI values (`0–127`), and manages the Mode `10` global "Reset All" sequence.
* **`midi_fsm.v`** – 7-state Finite State Machine that latches the MIDI ID and value, assembles the 3-byte MIDI packet, and handshakes with the UART transmitter one byte at a time.
* **`uart_tx.v`** – UART serial transmitter configured for 115,200 baud. Takes each byte from the FSM and sends a start bit, 8 data bits (LSB first), and a stop bit out pin `D4`.
* **`sev_seg_display.v`** *(or `seven_seg_controller.v`)* – Drives the 8-digit multiplexed 7-segment display, showing the current mode (`00`–`11`) on the rightmost digits and the active parameter value on the leftmost digits.
* **`nexys_a7.xdc`** – Vivado constraints file mapping top-level ports to physical pins on the Nexys A7-100T.

### PC Bridge Software
* **`fpga_midi_bridge.cpp`** – Reads incoming 3-byte serial packets from the FPGA's COM port at 115,200 baud and forwards them as standard Windows MIDI messages into the `FPGA_DJ` virtual MIDI port for Mixxx.

---

## Quick Control Reference (`SW[15:14]` Mode Selector)

| Mode (`SW[15:14]`) | Controls | Function | MIDI CC ID |
| :--- | :--- | :--- | :--- |
| **`00` (Stems & Cues)** | `SW[0]` – `SW[3]`<br>`BTNC`, `BTNU`, `BTND` | Vocals, Drums, Bass, Melodic Mute/Unmute<br>Cue Points 1, 2, 3 | `16` – `19`<br>`20` – `22` |
| **`01` (EQ & Volume)** | `SW[3:0]`, `SW[7:4]`, `SW[11:8]`<br>`BTNU` / `BTND` | High EQ, Mid EQ, Low EQ<br>Volume ±5% | `23` – `25`<br>`26` |
| **`10` (Filters & FX)** | `SW[3:0]`, `SW[7:4]`, `SW[11:8]`<br>`BTNC` | Echo, Fader Cuts, Reverb<br>Reset All Controls to Default | `27` – `29`<br>All (`16`–`31`) |
| **`11` (Tempo & Key)** | `BTNC`<br>`BTNU` / `BTND`<br>`BTNL` / `BTNR` | Play / Pause Toggle<br>BPM Increase / Decrease<br>Key / Pitch Shift Down / Up | `30`<br>`31`<br>`32` / `33` |
