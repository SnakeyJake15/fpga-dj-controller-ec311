FPGA DJ
Jake Carbone, Matthew Dipoppo, Herbert Bonds, Marco Gonzalez;

Demo Link: https://youtu.be/C38gkGwimcw

This project was designed so that an FPGA could emulate the functions of a real DJ system.  It works with
Mixxx, allowing you to play and edit tracks, add stems, audio effects, EQs, and more.  It works by sending
3-byte MIDI signals across a serial port to the software.

Instructions to run project:
1. Install Mixxx
2. Map FPGA inputs to DJ functions via Mixxx Controllers tab
3. Program all .v files from code directory onto FPGA device
4. Hook up FPGA to PC via USB cable (note which COM port is used)
5. Turn on FPGA
6. Run "./fpga_midi_bridge.exe [COM port] FPGA_DJ" in code directory

Bridge should be active!  Play a track and test some functions on the FPGA

Code Structure:
1) dj_state_controller.v - 
Central component of the project.  Takes FPGA inputs and composes MIDI signals to be sent to software.
2) uart_tx.v - 
UART serialization.  Takes in a byte, sends a start bit, all 8 data bits, and a stop bit.
3) midi_fsm.v -
Controls the timing of the serialization.  Loads 1 byte at a time into the serializer, and communicates
when it is busy to the state controller.
4) input_conditioner.v -
Debounces inputs and manages resets across the project
5) sev_seg_display.v -
When a DJ function is triggered, its new value is shown on the 7-segment display.
6) top_fpga_dj.v -
Instantiates all modules and wires them together.  Main reference for the black box diagram.
7) fpga_midi_bridge.cpp
Receives serialized bytes and sends out MIDI signals to Mixxx.
