# LWDAQ Makefile for MacOS, Linux, and Windows. 
# =============================================

# This Makefile requires the Free Pascal Compiler (FPC).
# (C) 2004-2020, Kevan Hashemi, Brandeis University
# (C) 2021-2026, Kevan Hashemi, Open Source Instruments Inc.

# Use the bundled TclTk on MacOS, Windows, and x86_64 Linux.
SYSTEM := $(shell uname -s)
OS = Other
ifeq ($(SYSTEM),Darwin)
	OS = MacOS
endif
ifneq ($(filter MINGW% MSYS% CYGWIN% Windows%,$(SYSTEM)),)
	OS = Windows
endif
ifeq ($(SYSTEM),Linux)
	ifeq ($(shell uname -m),x86_64)
		OS = Linux
	endif
endif

# On Raspbian and other systems without a bundled interpreter, use the
# system TclTk and let FPC select the native architecture. Compile the
# shared library with position-independent code and install it in Other.
TCL_FLAGS =
FPC_FLAGS = -O3 -Cg
LWDAQ_DIR = ../Other
LWDAQ = lwdaq.so

# On MacOS, we tell FPC compiler where it can find the TclTk libraries, so
# that it can embed a path to these libraries in the compiled object. At
# run-time, the dynamic linker will check to see if the libraries with the
# specified path are loaded, and if so, link to them. If the libraries are not
# loaded, the dynamic linker will load them from disk. The TclTk libraries are
# in a Framework directory structure that FPC understands. We specify the
# framework directory with the -Ff flag.
ifeq ($(OS),MacOS)
	TCL_FLAGS = -Ff../LWDAQ.app/Contents/Frameworks
	FPC_FLAGS = -Px86_64 -O3 -WM10.15
	LWDAQ_DIR = ../LWDAQ.app/Contents/MacOS
endif

# On Windows, we tell FPC where it can find the TclTk libraries, so that it can
# embed a path to these libraries in the compiled object. At run-time, the
# dynamic linker will check to see if the libraries with the specified path are
# loaded, and if so, link to them. If the libraries are not loaded, the dynamic
# linker will load them from disk. The TclTk libraries are in a particular place
# in our LWDAQ bundle, and must be named X.dll, where X is the library root name
# we specify in our Pascal code. 
ifeq ($(OS),Windows)
	TCL_FLAGS = -k-L../Windows/bin
	FPC_FLAGS = -Px86_64 -O3
	LWDAQ_DIR = ../Windows
endif

# On Linux, weak linking is the default, so we don't have to tell the Pascal
# compiler the location of the TclTk libraries at compile time. At run-time, 
# the dynamic linker will try to resolve undefined symbols by looking at those
# libraries already loaded by the process and the operating syste. The Pascal
# routines that call TclTk routines will be linked to the TclTk libraries loaded
# by the LWDAQ process, which is itself a TclTk interpreter. The -Cg option
# tells FPC to generate position-independent code (PIC), which is necessary for
# the ultimate creation of a dynamic link library.
ifeq ($(OS),Linux)
	TCL_FLAGS = 
	FPC_FLAGS = -Px86_64 -O3 -Cg
	LWDAQ_DIR = ../Linux
endif

# Location of the Pascal sources for units and libraries.
SRC_DIR = ../Sources

# Objects required to create LWDAQ, ANALYSIS, and p targets.
OBJA = utils.o images.o transforms.o image_manip.o rasnik.o spot.o bcam.o \
	shadow.o wps.o scam.o electronics.o metrics.o

# Objects required by LWDAQ only.
OBJB = tcltk.o

# Our default product is the LWDAQ shared library.
products: $(LWDAQ)

# The p target is an executable that uses all the analysis units, but does not
# need the wrapper provided by analysis.a. When we call fpc, we don't list all
# the objects it needs to link the executable, because it looks for those
# automatically, by consulting the main program source code.
p: p.pas $(OBJA)
	fpc $< -op.exe $(FPC_FLAGS) 

# The test target is an executable that runs a suit of tests of our analysis
# library routines.
test: test.pas $(OBJA)
	fpc $< -otest.exe $(FPC_FLAGS)

# Compile the LWDAQ shared library. We don't list all the required objects in
# the fpc command line because fpc will look for them as it compiles the dynamic
# library. On MacOS when compiling our library with reference to our Tcl
# framework, we find that the Tcl library self-reference is an absolute path to
# the Tcl library in a /Library subdirectory, as if it had been installed in the
# operating system, so our lwdaq library will try to find the Tcl library in the
# /Library location, where it may not exist, and even if it does exist, we don't
# want to use it. We change the path to the Tcl library used by our lwdaq
# library using the install_name_tool command.
$(LWDAQ): $(SRC_DIR)/lwdaq.pas $(OBJA) $(OBJB)
	fpc $< -o./$@ $(FPC_FLAGS) $(TCL_FLAGS)
ifeq ($(LWDAQ_DIR),../Other)
	mkdir -p $(LWDAQ_DIR)
endif
	cp -f $@ $(LWDAQ_DIR)/$@
ifeq ($(OS),MacOS)
	install_name_tool -change \
	  /Library/Frameworks/Tcl.framework/Versions/8.6/Tcl \
	  @executable_path/../Frameworks/Tcl.framework/Versions/8.6/Tcl \
	  $(LWDAQ_DIR)/$@
	install_name_tool -change \
	  /Library/Frameworks/Tk.framework/Versions/8.6/Tk \
	  @executable_path/../Frameworks/Tk.framework/Versions/8.6/Tk \
	  $(LWDAQ_DIR)/$@
endif

# Compile the analysis dynamic library as target "analysis".
analysis: $(SRC_DIR)/analysis.pas $(OBJA)
	fpc $< -FE./ $(FPC_FLAGS)
		
# Compile pascal source files into objects in the local directory. 
%.o: $(SRC_DIR)/%.pas
	fpc $< -o./$*.o $(FPC_FLAGS)
	
# We have some phony targets we use to invoke maintenance operations.
.PHONY: clean sign
	
# Clean up all intermediate and product files.
clean: 
	rm -f *.o *.ppu *.res *.so* *.a *.exe *.dylib *.dll
	
# Sign all MacOS libraries.
sign:
	codesign --force --sign - ../LWDAQ.app/Contents/Frameworks/Tcl.framework
	codesign --force --sign - ../LWDAQ.app/Contents/Frameworks/Tk.framework
	codesign --force --sign - ../LWDAQ.app/Contents/MacOS/tclsh
	codesign --force --sign - ../LWDAQ.app/Contents/MacOS/lwdaq.so
	codesign --force --sign - ../LWDAQ.app/Contents/MacOS/Wish
	codesign --force --sign - ../LWDAQ.app
	codesign --verify --deep --strict --verbose=2 ../LWDAQ.app
