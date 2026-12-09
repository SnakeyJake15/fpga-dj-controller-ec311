FPGA DJ
Jake Carbone, Matthew Dipoppo, Herbert Bonds, Marco Gonzalez
[link to video]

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
