# DLLs with the C++ runtime linked into each of them (like LucidViewer.exe itself), so the program also starts on a PC
# without the Visual C++ Redistributable. The runtime DLLs can not be shipped with a GPL program,
# see extras/third_party/README.md.
set(VCPKG_TARGET_ARCHITECTURE arm64)
set(VCPKG_CRT_LINKAGE static)
set(VCPKG_LIBRARY_LINKAGE dynamic)
# only the release files are used
set(VCPKG_BUILD_TYPE release)
