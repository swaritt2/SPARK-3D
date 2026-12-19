// Lab 6.2 recovery: original USB flow, AI-generated GPU key mapping only.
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
#include "xil_io.h"
#include "xil_printf.h"

extern HID_DEVICE hid_device;

static BYTE addr = 1; 				//hard-wired USB address
const char* const devclasses[] = { " Uninitialized", " HID Keyboard", " HID Mouse", " Mass storage" };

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
	//Query rate and protocol
	rcode = XferGetIdle(addr, 0, hid_device.interface, 0, &tmpbyte);
	if (rcode) {   //error handling
		xil_printf("GetIdle Error. Error code: ");
		xil_printf("%x \n", rcode);
	} else {
		xil_printf("Update rate: ");
		xil_printf("%x \n", tmpbyte);
	}
	xil_printf("Protocol: ");
	rcode = XferGetProto(addr, 0, hid_device.interface, &tmpbyte);
	if (rcode) {   //error handling
		xil_printf("GetProto Error. Error code ");
		xil_printf("%x \n", rcode);
	} else {
		xil_printf("%d \n", tmpbyte);
	}
	return device;
}

// AI-generated GPU control mapping; USB enumeration and polling below
// are retained from the original Lab 6.2 application.
#define GPU_CTRL_ADDR \
    (XPAR_HDMI_TEXT_CONTROLLER_0_AXI_BASEADDR + 0x202CU)

#define HELD_MASK   0x000000FFU
#define PAUSE_BIT   (1U << 14)
#define RESET_BIT   (1U << 15)

// Held movement and zoom keys
#define KEY_W       (1U << 0)
#define KEY_S       (1U << 1)
#define KEY_A       (1U << 2)
#define KEY_D       (1U << 3)
#define KEY_SPACE   (1U << 4)
#define KEY_SHIFT   (1U << 5)
#define KEY_C       (1U << 6)
#define KEY_V       (1U << 7)

// Rotation and control keys
#define KEY_UP      (1U << 8)
#define KEY_DOWN    (1U << 9)
#define KEY_LEFT    (1U << 10)
#define KEY_RIGHT   (1U << 11)
#define KEY_Z       (1U << 12)
#define KEY_X       (1U << 13)
#define KEY_ESC     (1U << 14)
#define KEY_R       (1U << 15)

#define ROT_STOP    0U
#define ROT_POS     1U
#define ROT_NEG     2U

static u32 control_word = 0x00000400U;
static u32 previous_keys = 0;

// Write only when the control word changes.
static void publish_control(u32 next)
{
    if (next != control_word) {

        control_word = next;

        Xil_Out32(GPU_CTRL_ADDR, control_word);

        xil_printf("GPU control: %x\r\n", control_word);
    }
}

// Convert the six HID keycodes into a key-state mask.
static u32 decode_keys(const BOOT_KBD_REPORT *report)
{
    u32 keys = 0;

    // Left Shift or Right Shift.
    if (report->mod & 0x22)
        keys |= KEY_SHIFT;

    for (int i = 0; i < 6; i++) {

        switch (report->keycode[i]) {

            case 0x1A: keys |= KEY_W;     break;
            case 0x16: keys |= KEY_S;     break;
            case 0x04: keys |= KEY_A;     break;
            case 0x07: keys |= KEY_D;     break;

            case 0x2C: keys |= KEY_SPACE; break;

            case 0x06: keys |= KEY_C;     break;
            case 0x19: keys |= KEY_V;     break;

            case 0x52: keys |= KEY_UP;    break;
            case 0x51: keys |= KEY_DOWN;  break;
            case 0x50: keys |= KEY_LEFT;  break;
            case 0x4F: keys |= KEY_RIGHT; break;

            case 0x1D: keys |= KEY_Z;     break;
            case 0x1B: keys |= KEY_X;     break;

            case 0x29: keys |= KEY_ESC;   break;
            case 0x15: keys |= KEY_R;     break;

            default: break;
        }
    }

    return keys;
}

// Tap the same rotation direction again to stop.
// Tap the opposite direction to reverse.
static u32 toggle_rotation(
    u32 word,
    unsigned shift,
    u32 direction
)
{
    u32 mode = (word >> shift) & 3U;

    if (mode == direction)
        mode = ROT_STOP;
    else
        mode = direction;

    word &= ~(3U << shift);
    word |= mode << shift;

    return word;
}

// Process one successful HID keyboard report.
static void process_keyboard(
    const BOOT_KBD_REPORT *report
)
{
    // HID rollover/error reports are not normal key states.
    for (int i = 0; i < 6; i++) {

        if (report->keycode[i] >= 1 &&
            report->keycode[i] <= 3) {

            publish_control(control_word & ~HELD_MASK);
            return;
        }
    }

    u32 keys = decode_keys(report);

    // Detect only newly pressed keys.
    u32 pressed = keys & ~previous_keys;

    previous_keys = keys;

    // Update held movement and zoom keys.
    // Preserve persistent rotation and pause modes.
    u32 next = (control_word & ~HELD_MASK) |
               (keys & HELD_MASK);

    // Reset has priority over toggle commands.
    if (pressed & KEY_R) {

        // Toggle reset request, clear rotation modes
        // and clear global rotation pause.
        next = ((control_word ^ RESET_BIT) & RESET_BIT)
               | (keys & HELD_MASK);

        publish_control(next);
        return;
    }

    // X-axis rotation
    if ((pressed & KEY_UP) &&
        !(pressed & KEY_DOWN)) {

        next = toggle_rotation(next, 8, ROT_NEG);
    }
    else if ((pressed & KEY_DOWN) &&
             !(pressed & KEY_UP)) {

        next = toggle_rotation(next, 8, ROT_POS);
    }

    // Y-axis rotation
    if ((pressed & KEY_LEFT) &&
        !(pressed & KEY_RIGHT)) {

        next = toggle_rotation(next, 10, ROT_NEG);
    }
    else if ((pressed & KEY_RIGHT) &&
             !(pressed & KEY_LEFT)) {

        next = toggle_rotation(next, 10, ROT_POS);
    }

    // Z-axis rotation
    if ((pressed & KEY_Z) &&
        !(pressed & KEY_X)) {

        next = toggle_rotation(next, 12, ROT_POS);
    }
    else if ((pressed & KEY_X) &&
             !(pressed & KEY_Z)) {

        next = toggle_rotation(next, 12, ROT_NEG);
    }

    // ESC toggles global rotation pause.
    if (pressed & KEY_ESC)
        next ^= PAUSE_BIT;

    publish_control(next);
}

int main() {
    init_platform();
    // The GPIO used by Lab 6.2 for keycode display is not in SPARK-3D.
    // Publish the existing default Y-rotation mode to the GPU instead.
    Xil_Out32(GPU_CTRL_ADDR, control_word);
    xil_printf("SPARK-3D Lab 6.2 USB recovery\r\n");
    xil_printf("GPU control readback: %x\r\n", Xil_In32(GPU_CTRL_ADDR));

    BYTE rcode;
	BOOT_MOUSE_REPORT buf;		//USB mouse report
	BOOT_KBD_REPORT kbdbuf = {0};

	BYTE runningdebugflag = 0;//flag to dump out a bunch of information when we first get to USB_STATE_RUNNING
	BYTE errorflag = 0; //flag once we get an error device so we don't keep dumping out state info
	BYTE device = 0xFF;

	xil_printf("initializing MAX3421E...\n");
	MAX3421E_init();
	xil_printf("initializing USB...\n");
	USB_init();
	while (1) {
		xil_printf("."); //A tick here means one loop through the USB main handler
		MAX3421E_Task();
		USB_Task();
		if (GetUsbTaskState() == USB_STATE_RUNNING) {
			if (!runningdebugflag) {
				runningdebugflag = 1;
				device = GetDriverandReport();
			} else if (device == 1) {
				//run keyboard debug polling
				rcode = kbdPoll(&kbdbuf);
				if (rcode == hrNAK) {
					continue; //NAK means no new data
				} else if (rcode) {
					xil_printf("Rcode: ");
					xil_printf("%x \n", rcode);
                    publish_control(control_word & ~HELD_MASK);
					continue;
				}
				xil_printf("keycodes: ");
				for (int i = 0; i < 6; i++) {
					xil_printf("%x ", kbdbuf.keycode[i]);
				}
                xil_printf("mod: %x\n", kbdbuf.mod);
                // Only this application-level action replaces Lab 6.2's GPIO display.
                process_keyboard(&kbdbuf);
			}

			else if (device == 2) {
				rcode = mousePoll(&buf);
				if (rcode == hrNAK) {
					//NAK means no new data
					continue;
				} else if (rcode) {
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
		} else if (GetUsbTaskState() == USB_STATE_ERROR) {
            publish_control(control_word & ~HELD_MASK);
            previous_keys = 0;
			if (!errorflag) {
				errorflag = 1;
				xil_printf("USB Error State\n");
				//print out string descriptor here
			}
		} else //not in USB running state
		{

			xil_printf("USB task state: ");
			xil_printf("%x\n", GetUsbTaskState());
			if (runningdebugflag) {	//previously running, reset USB hardware just to clear out any funky state, HS/FS etc
                publish_control(control_word & ~HELD_MASK);
                previous_keys = 0;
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
