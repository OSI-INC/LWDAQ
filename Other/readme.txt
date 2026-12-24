On Raspbian and other systems for which we supply no precompiled LWDAQ
library, we compile the Pascal sources on the machine that will run LWDAQ.
The Makefile installs the resulting shared library, lwdaq.so, in this
directory. LWDAQ uses the system's Tcl and Tk interpreters (tclsh and wish)
and loads Other/lwdaq.so at startup.

You will need GNU Make, the Free Pascal Compiler (FPC), Tcl and Tk. On
Raspbian or Debian on ARM, you can install them with these commands.

    sudo apt update
    sudo apt install make fpc tcl tk

Open a terminal in the main LWDAQ directory, the one containing Build,
Other and Scripts. Use a directory path without spaces. To compile and
install the library, enter the following commands.

    cd Build
    make clean
    make

The clean step removes files left by previous builds, which is important
if you have used the same directory on another platform. Once the build
succeeds, return to the main directory and start LWDAQ.

    cd ..
    ./lwdaq

For a terminal session without graphics, use ./lwdaq --no-gui instead.

The LWDAQ Manual reports that LWDAQ runs on Raspbian Stretch but fails
to load the library on Bullseye. The same build procedure can be tried on
other ARM Linux systems, but compatibility has not been verified.
