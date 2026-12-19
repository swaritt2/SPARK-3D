# 
# Usage: To re-create this platform project launch xsct with below options.
# xsct C:\spark3d\spark3d_keyboard_recovery_ws\spark3d_hw\platform.tcl
# 
# OR launch xsct and run below command.
# source C:\spark3d\spark3d_keyboard_recovery_ws\spark3d_hw\platform.tcl
# 
# To create the platform in a different location, modify the -out option of "platform create" command.
# -out option specifies the output directory of the platform project.

platform create -name {spark3d_hw}\
-hw {C:\spark3d\7_1\mb_hdmi_top.xsa}\
-out {C:/spark3d/spark3d_keyboard_recovery_ws}

platform write
domain create -name {standalone_microblaze_0} -display-name {standalone_microblaze_0} -os {standalone} -proc {microblaze_0} -runtime {cpp} -arch {32-bit} -support-app {hello_world}
platform generate -domains 
platform active {spark3d_hw}
platform generate -quick
platform generate
platform clean
platform generate
platform clean
platform generate
platform clean
platform generate
platform generate
platform generate
