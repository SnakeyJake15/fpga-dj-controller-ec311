#include <windows.h>
#include <iostream>
#include <string>
#include <vector>
#include <sstream>
#include <cstdint>
#include <sstream>
#include <stdexcept>

#pragma comment(lib, "winmm.lib")

// Opens up the MIDI port
HMIDIOUT openMidiOutput(std::string& targetName) {
    int numDevs = midiOutGetNumDevs(); //finds # of ports
    MIDIOUTCAPSA caps; //fill with port specifications

    std::cout << "Available MIDI output ports:\n";
    int chosenId = -1;
    for(int i = 0; i < numDevs; i++) {
        //fill port with specifications (we need their names)
        if(midiOutGetDevCapsA(i, &caps, sizeof(caps)) == MMSYSERR_NOERROR) {
            std::cout << " [" << i << "] " << caps.szPname << '\n';
            if(std::string(caps.szPname).find(targetName) != std::string::npos) {
                chosenId = i; //if port name (from caps) = targetName, choose this port
            }
        }
    }
    if(chosenId == -1) {
        //If no port name = targetName, throw a runtime error
        throw std::runtime_error("Couldn't find a MIDI port by the given name.\n");
    }
    HMIDIOUT hMidiOut = nullptr;
    //opens chosen port
    if(midiOutOpen(&hMidiOut, chosenId, 0, 0, CALLBACK_NULL) != MMSYSERR_NOERROR) {
        throw std::runtime_error("Couldn't open MIDI port.\n");
    }

    std::cout << "Connected to MIDI port [" << chosenId << "]\n";
    //Note that if an error occurs, sequence is terminated and nothing is returned
    return hMidiOut;
}


HANDLE openSerialPort(std::string& comPort) {
    std::string fullPath = "\\\\.\\" + comPort; // e.g. "\\.\COM5" designates port
    HANDLE hSerial = CreateFileA(
        fullPath.c_str(), GENERIC_READ, 0, nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr
    );

    if (hSerial == INVALID_HANDLE_VALUE) {
        std::stringstream ss;
        ss << "Error: Cannot open " << comPort << ". Check Device Manager.\n";
        throw std::runtime_error(ss.str());
    }

    DCB dcb = { 0 };
    dcb.DCBlength = sizeof(dcb);
    GetCommState(hSerial, &dcb);
    dcb.BaudRate = CBR_115200; // set baud rate to match uart_tx.v
    dcb.ByteSize = 8;
    dcb.StopBits = ONESTOPBIT;
    dcb.Parity = NOPARITY;
    SetCommState(hSerial, &dcb);

    // Timeouts if 1ms passes
    COMMTIMEOUTS timeouts = { 0 };
    timeouts.ReadIntervalTimeout = 1;
    timeouts.ReadTotalTimeoutConstant = 1;
    timeouts.ReadTotalTimeoutMultiplier = 1;
    SetCommTimeouts(hSerial, &timeouts);

    std::cout << "Listening on " << comPort << " at 115200 baud...\n";
    return hSerial;
}


int main(int argc, char* argv[]) {
    if (argc < 2) {
        std::cout << "Usage: fpga_midi_bridge.exe <COM_PORT> [MIDI_PORT_NAME]\n";
        std::cout << "Example: fpga_midi_bridge.exe COM4 FPGA_DJ\n";
        return 1;
    }

    std::string comPort = argv[1];
    std::string midiName = (argc >= 3) ? argv[2] : "FPGA_DJ";

    HMIDIOUT hMidi = nullptr;
    HANDLE hSerial = INVALID_HANDLE_VALUE;
    
    try {
        hMidi = openMidiOutput(midiName);
        hSerial =openSerialPort(comPort);
    }
    catch(const std::exception& e) {
        std::cerr << e.what();
        if (hMidi) midiOutClose(hMidi);
        return 1;
    }

    uint8_t byteIn = 0;
    DWORD bytesRead = 0;
    uint8_t packet[3] = { 0 };
    int idx = 0;

    std::cout << "Bridge active. Flip switches or press buttons on the FPGA (Ctrl+C to quit).\n\n";
    while(true) {
        //Readfile is reading from serialport and saving to &byteIn continuously
        if (ReadFile(hSerial, &byteIn, 1, &bytesRead, nullptr) && bytesRead == 1) {
            // Byte 1 sync check: MIDI status bytes always have bit 7 == 1 (0xB0)
            if (byteIn & 0x80) {
                packet[0] = byteIn;
                idx = 1;
            }
            else if (idx > 0 && idx < 3) {
                packet[idx++] = byteIn;

                if (idx == 3) {
                    // Pack [Byte3][Byte2][Byte1] into a 32-bit DWORD to be sent out
                    DWORD midiMsg = (static_cast<DWORD>(packet[2]) << 16) |
                        (static_cast<DWORD>(packet[1]) << 8) |
                        static_cast<DWORD>(packet[0]);

                    midiOutShortMsg(hMidi, midiMsg);

                    std::cout << "Sent MIDI -> Status: 0x" << std::hex << (int)packet[0]
                        << " | CC ID: " << std::dec << (int)packet[1]
                        << " | Val: " << (int)packet[2] << "\n";
                    idx = 0;
                }
            }
        }
    }

    return -1;
}