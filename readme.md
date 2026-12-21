# Long-Wire Data Acquisition (LWDAQ)

Copyright (C) 2003-2021, Kevan Hashemi, Brandeis University  
Copyright (C) 2006-2026, Kevan Hashemi, Open Source Instruments Inc.  

### Description

The Long-Wire Data Acquisition ([LWDAQ](http://www.bndhep.net/Electronics/LWDAQ/Manual.html)) software acquires, displays, analyzes and records measurements, images, and signals acquired from LWDAQ devices embedded in LWDAQ systems. Examples of LWDAQ devices are Boston CCD Angle Monitors ([BCAM](http://www.bndhep.net/Devices/BCAM/User_Manual.html)), Telemetry Control Boxes ([TCB](http://www.opensourceinstruments.com/SCT/TCP.php)), Animal Location Trackers ([ALT](https://www.opensourceinstruments.com/ALT/)), and Direct Fiber Positioning Systems ([DFPS](http://www.opensourceinstruments.com/DFPS)). Communication with a LWDAQ system takes place over TCP/IP with the LWDAQ system acting as a server. The software manages communication with the server and the LWDAQ devices on the far side of the server from the computer running the software. The software is twenty-three years old and includes support for many diverse instruments and several forms of LWDAQ systems, from the orignal rack-based form deployed in the ATLAS experiment at CERN, to the lateset power-over-ethernet single-enclosure systems in which devices and drivers are combined in one enclosure.

The LWDAQ software runs on Windows, Linux, MacOS, and Raspberry Pi. You can download the zip-archive, multi-platform distribution of the latest version of LWDAQ from our [Software Downlod](http://www.bndhep.net/Software/Download/) page. We distribute the LWDAQ development repository for free on GitHub under the [GNU Puplic License](https://www.gnu.org/licenses/gpl-3.0.txt). At each release, we tag the master branch with the program version number. If you want to contribute an improvement, send us a pull request. You will find documentation at the links below. The LWDAQ software is currently maintained by Open Source Instruments, but was originally developed at the Brandeis University Physics Department.

### Documentation

[GitHub Repository](https://github.com/OSI-INC/LWDAQ): Development repository on GitHub.  
[Software Downlod](https://www.opensourceinstruments.com/Software/Download/): LWDAQ Software manual, command reference, source files.  
[Open Source Instruments](https://www.opensourceinstruments.com/index.php): Open Source Instruments home page.  
[LWDAQ Manual](https://www.opensourceinstruments.com/Software/LWDAQ/Manual.html): LWDAQ hardware specification.  
[LWDAQ Specification](https://www.opensourceinstruments.com/bndhep/Electronics/LWDAQ/LWDAQ.html): LWDAQ hardware specification.

### MacOS Installation

1. Download the LWDAQ ZIP archive.
2. Move the ZIP archive to your Desktop or another convenient location.
3. Double-click the ZIP archive to extract the LWDAQ distribution folder.
4. Open the distribution folder. Using Finder, drag `LWDAQ.app` out of the distribution folder onto the Desktop, then drag it back into the distribution folder. This step prevents macOS from attempting to run LWDAQ from a temporary location.
5. Double-click `LWDAQ.app`.
6. If macOS refuses to open LWDAQ, dismiss the warning and open System Settings → Privacy & Security. Scroll down to the Security section and click Open Anyway.
7. Confirm that you wish to open LWDAQ and authenticate if requested.
8. Quit LWDAQ and launch again by double-clicking. The application should launch without any further warnings.


