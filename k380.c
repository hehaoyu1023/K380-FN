/*
 * based on
 * k480_conf.c by Emir Bucalovic <betoneful@gmail.com> www.betoneful.com
 *          https://betoneful.com/tech/logitech-k480-on-ubuntu-and-fn-buttons-default-behaviour/
 * k810_conf.c by Mario Scholz <mario@expires-2013.mail.trial-n-error.net>
 *          http://www.trial-n-error.de/posts/2012/12/31/logitech-k810-keyboard-configurator/
 * pairing_tool.c from Benjamin Tissoires <benjamin.tissoires@gmail.com>
 *          see also https://lkml.org/lkml/2011/9/22/367
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

#include <fcntl.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <errno.h>
#include <IOKit/hid/IOHIDManager.h>
#include "hidapi.h"

#define HID_VENDOR_ID_LOGITECH          0x46d
#define HID_DEVICE_ID_K380              0xb342

const unsigned char k380_seq_fkeys_on[]  = {0x10, 0xff, 0x0b, 0x1e, 0x00, 0x00, 0x00};
const unsigned char k380_seq_fkeys_off[] = {0x10, 0xff, 0x0b, 0x1e, 0x01, 0x00, 0x00};
const unsigned char k380_seq_fkeys_get[] = {0x10, 0xff, 0x0b, 0x0e, 0x00, 0x00, 0x00};

const char opt_on[]  = "on";
const char opt_off[] = "off";

static int property_matches(IOHIDDeviceRef device, CFStringRef key, int expected)
{
	CFTypeRef value = IOHIDDeviceGetProperty(device, key);
	if (!value || CFGetTypeID(value) != CFNumberGetTypeID())
		return 0;

	int actual = 0;
	return CFNumberGetValue((CFNumberRef)value, kCFNumberIntType, &actual) && actual == expected;
}

static int send_mode_report(const unsigned char *report)
{
	IOHIDManagerRef manager = IOHIDManagerCreate(kCFAllocatorDefault, kIOHIDOptionsTypeNone);
	if (!manager) {
		fprintf(stderr, "Unable to create IOHIDManager\n");
		return 1;
	}

	IOHIDManagerSetDeviceMatching(manager, NULL);
	IOReturn result = IOHIDManagerOpen(manager, kIOHIDOptionsTypeNone);
	if (result != kIOReturnSuccess) {
		fprintf(stderr, "Unable to open IOHIDManager: 0x%08x\n", result);
		CFRelease(manager);
		return 1;
	}

	CFSetRef devices = IOHIDManagerCopyDevices(manager);
	if (!devices) {
		fprintf(stderr, "Unable to enumerate HID devices\n");
		IOHIDManagerClose(manager, kIOHIDOptionsTypeNone);
		CFRelease(manager);
		return 1;
	}

	CFIndex count = CFSetGetCount(devices);
	IOHIDDeviceRef *device_list = calloc((size_t)count, sizeof(IOHIDDeviceRef));
	if (!device_list) {
		CFRelease(devices);
		IOHIDManagerClose(manager, kIOHIDOptionsTypeNone);
		CFRelease(manager);
		return 1;
	}
	CFSetGetValues(devices, (const void **)device_list);

	int matches = 0;
	int succeeded = 0;
	for (CFIndex i = 0; i < count; i++) {
		IOHIDDeviceRef device = device_list[i];
		if (!property_matches(device, CFSTR(kIOHIDVendorIDKey), HID_VENDOR_ID_LOGITECH) ||
		    !property_matches(device, CFSTR(kIOHIDProductIDKey), HID_DEVICE_ID_K380))
			continue;

		matches++;
		result = IOHIDDeviceOpen(device, kIOHIDOptionsTypeNone);
		if (result != kIOReturnSuccess) {
			fprintf(stderr, "Unable to open K380 HID collection %ld: 0x%08x\n", (long)i, result);
			continue;
		}

		result = IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, report[0], report, 7);
		if (result != kIOReturnSuccess)
			result = IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, report[0], report + 1, 6);
		if (result == kIOReturnSuccess) {
			succeeded++;
			printf("HID++ output report accepted by K380 collection %ld\n", (long)i);
		} else {
			fprintf(stderr, "K380 collection %ld rejected output report: 0x%08x\n", (long)i, result);
		}
		IOHIDDeviceClose(device, kIOHIDOptionsTypeNone);
	}

	free(device_list);
	CFRelease(devices);
	IOHIDManagerClose(manager, kIOHIDOptionsTypeNone);
	CFRelease(manager);

	if (matches == 0)
		fprintf(stderr, "No matching K380 HID collections found\n");
	else if (succeeded == 0)
		fprintf(stderr, "No K380 HID collection accepted the mode report\n");
	return succeeded ? 0 : 1;
}


int main(int argc, char **argv)
{
	int flag_fkeys = 1;
	int c,res;
        struct hid_device_info *devs, *cur_dev;

	if (argc < 2)
	{
		printf("Logitech K380 Keyboard Configurator (by faust93)\n\n");
		printf("Usage: %s -f {on|off}:\n\n", argv[0]);
		printf("-f <on|off>\n"
		       "   To enable direct access to F-keys.\n");
		printf("-l\n"
		       "   To list enabled HID devices.\n");
		printf("\n");
		exit(0);
	}

	while ((c = getopt (argc, argv, "lf:")) != -1)
	{
		switch (c)
		{
                        case 'l':
                                printf("list\n");
                                devs = hid_enumerate(0x46d, 0x0);
                                cur_dev = devs;
                                while (cur_dev) {
                                    printf("Device Found\n  type: %04hx %04hx\n  path: %s\n  serial_number: %ls", cur_dev->vendor_id, cur_dev->product_id, cur_dev->path, cur_dev->serial_number);
                                    printf("\n");
                                    printf("  Manufacturer: %ls\n", cur_dev->manufacturer_string);
                                    printf("  Product:      %ls\n", cur_dev->product_string);
                                    printf("  Release:      %hx\n", cur_dev->release_number);
                                    printf("  Interface:    %d\n",  cur_dev->interface_number);
                                    printf("  Usage (page): 0x%hx (0x%hx)\n", cur_dev->usage, cur_dev->usage_page);
                                    printf("\n");
                                    cur_dev = cur_dev->next;
                                }
                                hid_free_enumeration(devs);
                                exit(0);
			case 'f':
				if (strcmp(opt_on, optarg) == 0)
				{
					flag_fkeys = 1;
				}
				else if (strcmp(opt_off, optarg) == 0)
				{
					flag_fkeys = 0;
				}
				else
				{
					fprintf (stderr, "Option -%c requires argument '%s' or '%s'.\n", optopt, opt_on, opt_off);
					return 1;
				}
				break;
			case '?':
				if (optopt == 'f')
				{
					fprintf (stderr, "Option -%c requires an argument.\n", optopt);
				}
				else if (isprint (optopt))
				{
					fprintf (stderr, "Unknown option `-%c'.\n", optopt);
				}
				else
				{
					fprintf (stderr,
							"Unknown option character `\\x%x'.\n",
							optopt);
				}
				return 1;
			default:
				abort ();
		}
	}

	if (hid_init()) {
		perror("Unable to init HID subsystem");
		return -1;
	}

	devs = hid_enumerate(HID_VENDOR_ID_LOGITECH, HID_DEVICE_ID_K380);
	cur_dev = devs;
	while (cur_dev && !(cur_dev->usage_page == 0xff00 && cur_dev->usage == 1))
		cur_dev = cur_dev->next;

	if (!cur_dev) {
		hid_free_enumeration(devs);
		fprintf(stderr, "Unable to find K380 HID++ interface\n");
		hid_exit();
		return 1;
	}

	hid_free_enumeration(devs);
	/* The CLI's -f off means F1–F12 primary; -f on means media primary. */
	res = send_mode_report(flag_fkeys ? k380_seq_fkeys_off : k380_seq_fkeys_on);
	hid_exit();
	if (res == 0)
		printf("F-n keys: %s (report accepted)\n", flag_fkeys ? "ON" : "OFF");
	return res;
}
