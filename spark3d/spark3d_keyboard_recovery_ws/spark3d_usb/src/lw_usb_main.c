#include <stdio.h>
#include "platform.h"
#include "lw_usb/GenericMacros.h"
#include "lw_usb/GenericTypeDefs.h"
#include "lw_usb/MAX3421E.h"
#include "lw_usb/USB.h"
#include "lw_usb/usb_ch9.h"
#include "lw_usb/transfer.h"
#include "lw_usb/HID.h"

#include "xparameters.h"
#include <xgpio.h>

extern HID_DEVICE hid_device;

static BYTE addr = 1;

const char* const devclasses[] = {
    " Uninitialized",
    " HID Keyboard",
    " HID Mouse",
    " Mass storage"
};

BYTE GetDriverandReport() {
    BYTE i;
    BYTE rcode;
    BYTE device = 0xFF;
    BYTE tmpbyte;

    DEV_RECORD* tpl_ptr;

    xil_printf("Reached USB_STATE_RUNNING (0x40)\n");

    for (i = 1; i < USB_NUMDEVICES; i++) {
        tpl_ptr = GetDevtable(i);

        if (tpl_ptr->epinfo != NULL) {
            xil_printf("Device: %d", i);
            xil_printf("%s \n", devclasses[tpl_ptr->devclass]);
            device = tpl_ptr->devclass;
        }
    }

    // Query rate and protocol
    rcode = XferGetIdle(
        addr, 0, hid_device.interface, 0, &tmpbyte
    );

    if (rcode) {
        xil_printf("GetIdle Error. Error code: ");
        xil_printf("%x \n", rcode);
    }
    else {
        xil_printf("Update rate: ");
        xil_printf("%x \n", tmpbyte);
    }

    xil_printf("Protocol: ");

    rcode = XferGetProto(
        addr, 0, hid_device.interface, &tmpbyte
    );

    if (rcode) {
        xil_printf("GetProto Error. Error code ");
        xil_printf("%x \n", rcode);
    }
    else {
        xil_printf("%d \n", tmpbyte);
    }

    return device;
}

int main() {

    init_platform();

    BYTE rcode;

    BOOT_MOUSE_REPORT buf;
    BOOT_KBD_REPORT kbdbuf;

    BYTE runningdebugflag = 0;
    BYTE errorflag = 0;
    BYTE device = 0xFF;

    // AI GENERATED GPU CONTROL LOGIC
    // Default: positive Y-axis rotation.
    unsigned int rotation_modes = 0x00000400U;
    unsigned int previous_rotation_keys = 0;
    unsigned int rotation_paused = 0;
    unsigned int reset_toggle = 0;
    xil_printf("initializing MAX3421E...\n");
    MAX3421E_init();

    xil_printf("initializing USB...\n");
    USB_init();

    while (1) {

        xil_printf(".");

        MAX3421E_Task();
        USB_Task();

        if (GetUsbTaskState() == USB_STATE_RUNNING) {

            if (!runningdebugflag) {

                runningdebugflag = 1;
                device = GetDriverandReport();

            }
            else if (device == 1) {

                // Original Lab 6.2 keyboard polling
                rcode = kbdPoll(&kbdbuf);

                if (rcode == hrNAK) {
                    continue;
                }
                else if (rcode) {

                    xil_printf("Rcode: ");
                    xil_printf("%x \n", rcode);

                    continue;
                }

                xil_printf("keycodes: ");

                for (int i = 0; i < 6; i++) {
                    xil_printf("%x ", kbdbuf.keycode[i]);
                }

                // =====================================
                // AI GENERATED GPU CONTROL LOGIC
                // =====================================

                unsigned int control = 0;
                unsigned int rotation_keys = 0;

                for (int i = 0; i < 6; i++) {

                    switch (kbdbuf.keycode[i]) {
						case 0x29:
							rotation_keys |= (1U << 6);
							break; // ESC

						case 0x15:
							rotation_keys |= (1U << 7);
							break; // R
                        // Movement
                        case 0x1A:
                            control |= (1U << 0);
                            break; // W

                        case 0x16:
                            control |= (1U << 1);
                            break; // S

                        case 0x04:
                            control |= (1U << 2);
                            break; // A

                        case 0x07:
                            control |= (1U << 3);
                            break; // D

                        case 0x2C:
                            control |= (1U << 4);
                            break; // Space

                        // Zoom
                        case 0x06:
                            control |= (1U << 6);
                            break; // C

                        case 0x19:
                            control |= (1U << 7);
                            break; // V

                        // X-axis rotation
                        case 0x51:
                            rotation_keys |= (1U << 0);
                            break; // Down

                        case 0x52:
                            rotation_keys |= (1U << 1);
                            break; // Up

                        // Y-axis rotation
                        case 0x4F:
                            rotation_keys |= (1U << 2);
                            break; // Right

                        case 0x50:
                            rotation_keys |= (1U << 3);
                            break; // Left

                        // Z-axis rotation
                        case 0x1D:
                            rotation_keys |= (1U << 4);
                            break; // Z

                        case 0x1B:
                            rotation_keys |= (1U << 5);
                            break; // X

                        default:
                            break;
                    }
                }

                // Left or right Shift
                if (kbdbuf.mod & 0x22) {
                    control |= (1U << 5);
                }

                // Detect newly pressed rotation keys.
                unsigned int pressed =
                    rotation_keys & ~previous_rotation_keys;

                previous_rotation_keys = rotation_keys;

                // Independently update each rotation axis.
                for (int axis = 0; axis < 3; axis++) {

                    unsigned int requested =
                        (pressed >> (axis * 2)) & 3U;

                    unsigned int shift = 8 + axis * 2;

                    if (requested == 1U ||
                        requested == 2U) {

                        unsigned int current =
                            (rotation_modes >> shift) & 3U;

                        unsigned int next =
                            (current == requested)
                            ? 0U : requested;

                        rotation_modes &= ~(3U << shift);

                        rotation_modes |= next << shift;
                    }
                }

                // Combine movement and rotation.
                if (pressed & (1U << 6)) {
                    rotation_paused ^= 1U;
                }

                // Reset the entire cube pose
                if (pressed & (1U << 7)) {
                    rotation_modes = 0;
                    rotation_paused = 0;
                    reset_toggle ^= 1U;
                }

                control |= rotation_paused << 14;
                control |= reset_toggle << 15;
                control |= rotation_modes;

                // Write to GPU AXI control register.
                *(volatile unsigned int *)0x44A0202CU =
                    control;

                xil_printf("| GPU control: %x\n", control);

                // =====================================
                // END GPU CONTROL LOGIC
                // =====================================

            }
            else if (device == 2) {

                // Original Lab 6.2 mouse polling
                rcode = mousePoll(&buf);

                if (rcode == hrNAK) {
                    continue;
                }
                else if (rcode) {

                    xil_printf("Rcode: ");
                    xil_printf("%x \n", rcode);

                    continue;
                }

                xil_printf("X displacement: ");
                xil_printf("%d ", (signed char) buf.Xdispl);

                xil_printf("Y displacement: ");
                xil_printf("%d ", (signed char) buf.Ydispl);

                xil_printf("Buttons: ");
                xil_printf("%x\n", buf.button);
            }
        }
        else if (GetUsbTaskState() == USB_STATE_ERROR) {

            if (!errorflag) {

                errorflag = 1;

                xil_printf("USB Error State\n");
            }
        }
        else {

            xil_printf("USB task state: ");
            xil_printf("%x\n", GetUsbTaskState());

            if (runningdebugflag) {

                runningdebugflag = 0;

                MAX3421E_init();
                USB_init();
            }

            errorflag = 0;
        }
    }

    cleanup_platform();

    return 0;
}
