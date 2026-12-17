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

# On MacOS, the universal LWDAQ library requires both Darwin targets in FPC
# and universal TclTk frameworks. The framework path is relative to each
# architecture's build directory. Keep the other targets on x86_64.
ifeq ($(OS),MacOS)
	TCL_FLAGS = -Ff../../LWDAQ.app/Contents/Frameworks
	FPC_FLAGS_X86 = -Px86_64 -O3 -WM10.15
	FPC_FLAGS_ARM = -Paarch64 -O3 -WM11.0
	FPC_FLAGS = $(FPC_FLAGS_X86)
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

# Compile each MacOS library in its own directory so that FPC keeps the units,
# objects, and linker files separate even when building in parallel. FPC finds
# the unit sources with -Fu and writes compiled units with -FU. Combine the
# libraries and make the library identifier and any absolute TclTk framework
# references relative to the bundled Wish or tclsh.
ifeq ($(OS),MacOS)
LWDAQ_SOURCES = $(SRC_DIR)/lwdaq.pas \
	$(addprefix $(SRC_DIR)/,$(OBJA:.o=.pas) $(OBJB:.o=.pas))
x86_64/$(LWDAQ): $(LWDAQ_SOURCES) Makefile
	mkdir -p x86_64
	cd x86_64 && fpc ../$< -o./$(LWDAQ) -Fu../$(SRC_DIR) -FU. \
	  $(FPC_FLAGS_X86) $(TCL_FLAGS)
arm64/$(LWDAQ): $(LWDAQ_SOURCES) Makefile
	mkdir -p arm64
	cd arm64 && fpc ../$< -o./$(LWDAQ) -Fu../$(SRC_DIR) -FU. \
	  $(FPC_FLAGS_ARM) $(TCL_FLAGS)
$(LWDAQ): x86_64/$(LWDAQ) arm64/$(LWDAQ)
	lipo -create $^ -output $@
	install_name_tool -id @executable_path/$@ \
	  -change /Library/Frameworks/Tcl.framework/Versions/8.6/Tcl \
	    @executable_path/../Frameworks/Tcl.framework/Versions/8.6/Tcl \
	  -change /Library/Frameworks/Tk.framework/Versions/8.6/Tk \
	    @executable_path/../Frameworks/Tk.framework/Versions/8.6/Tk \
	  $@
	cp -f $@ $(LWDAQ_DIR)/$@
	
# On all other platforms, compile and install a single library. In the case of a
# platform other than Linux or Windows, we create the Other directory and put
# the library in there.
else
$(LWDAQ): $(SRC_DIR)/lwdaq.pas $(OBJA) $(OBJB)
	fpc $< -o./$@ $(FPC_FLAGS) $(TCL_FLAGS)
ifeq ($(LWDAQ_DIR),../Other)
	mkdir -p $(LWDAQ_DIR)
endif
	cp -f $@ $(LWDAQ_DIR)/$@
endif

# Compile the analysis dynamic library as target "analysis".
analysis: $(SRC_DIR)/analysis.pas $(OBJA)
	fpc $< -FE./ $(FPC_FLAGS)
		
# Compile pascal source files into objects in the local directory. 
%.o: $(SRC_DIR)/%.pas
	fpc $< -o./$*.o $(FPC_FLAGS)
	
# We have some phony targets we use to invoke maintenance operations.
.PHONY: clean sign
	
# Leave the installed libraries in place for the distribution archive.
clean: 
	rm -f *.o *.ppu *.res *.so* *.a *.exe *.dylib *.dll
ifeq ($(OS),MacOS)
	rm -rf x86_64 arm64
endif
	
# Sign all MacOS libraries and report on the state of the signature afterwards.
# This phony target works only on MacOS.
sign:
	codesign --force --sign - ../LWDAQ.app/Contents/Frameworks/Tcl.framework
	codesign --force --sign - ../LWDAQ.app/Contents/Frameworks/Tk.framework
	codesign --force --sign - ../LWDAQ.app/Contents/MacOS/tclsh
	codesign --force --sign - ../LWDAQ.app/Contents/MacOS/lwdaq.so
	codesign --force --sign - ../LWDAQ.app/Contents/MacOS/Wish
	codesign --force --sign - ../LWDAQ.app
	codesign --verify --deep --strict --verbose=2 ../LWDAQ.app
