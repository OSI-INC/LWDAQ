The legacy branch preserves the Intel MacOS build for MacOS 10.9 and later.

When updating from master, bring over the Tcl scripts in Scripts and Tools,
as well as the MacOS startup script at
LWDAQ.app/Contents/Resources/Scripts/AppMain.tcl. Keep the legacy
program_version and program_patchlevel in Scripts/Init.tcl.

Keep the existing Info.plist and bundled binaries. The MacOS application
uses the libraries in LWDAQ.app/Contents/MacOS and Frameworks. The Linux
and Windows interpreters and LWDAQ libraries are in the top-level Linux
and Windows directories.
