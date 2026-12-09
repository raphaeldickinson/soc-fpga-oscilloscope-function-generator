# build_vitis_lab06.py - EENG 484 Lab 6: Vitis platform + application
# Run with:  C:/Xilinx/2026.1/Vitis/bin/vitis.bat -s build_vitis_lab06.py
import os, shutil, vitis

ROOT = "C:/Users/maitr/Documents/EENG484"
WS = ROOT + "/Vitis_lab06"
XSA = ROOT + "/lab06/lab06_wrapper.xsa"

client = vitis.create_client()
client.set_workspace(path=WS)

print("### platform")
platform = client.create_platform_component(name="scopeFg_platform", hw_design=XSA,
        os="standalone", cpu="ps7_cortexa9_0", domain_name="standalone_ps7_cortexa9_0",
        no_boot_bsp=True, compiler="gcc")
status = platform.build()
print("platform build:", status)

print("### application")
comp = client.create_app_component(name="scopeFg_application",
        platform="$COMPONENT_LOCATION/../scopeFg_platform/export/scopeFg_platform/scopeFg_platform.xpfm",
        domain="standalone_ps7_cortexa9_0", template="hello_world")
shutil.copyfile(ROOT + "/lab06/files/vitis/helloworld.c", WS + "/scopeFg_application/src/helloworld.c")
status = comp.build()
print("application build:", status)
print("### DONE")
vitis.dispose()
