// SPDX-License-Identifier: GPL-3.0-or-later
#include "k380_hid.h"
#include <IOKit/hid/IOHIDManager.h>
#include <IOKit/hidsystem/IOHIDLib.h>
#include <stdlib.h>
#include <string.h>

static CFDictionaryRef k380_matching(void)
{
	const int vendor = 0x046d, product = 0xb342;
	const void *keys[] = { CFSTR(kIOHIDVendorIDKey), CFSTR(kIOHIDProductIDKey) };
	const void *values[] = {
		CFNumberCreate(NULL, kCFNumberIntType, &vendor),
		CFNumberCreate(NULL, kCFNumberIntType, &product)
	};
	CFDictionaryRef match = CFDictionaryCreate(NULL, keys, values, 2,
		&kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
	CFRelease(values[0]);
	CFRelease(values[1]);
	return match;
}

struct mode_request {
	uint8_t report[7];
	IOReturn result;
};

static void send_report(const void *value, void *context)
{
	IOHIDDeviceRef device = (IOHIDDeviceRef)value;
	struct mode_request *request = context;
	const uint8_t *report = request->report;
	IOReturn result = IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, report[0], report, 7);
	if (result != kIOReturnSuccess)
		result = IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, report[0], report + 1, 6);
	// A successful write on any matching collection is sufficient.
	if (request->result != kIOReturnSuccess)
		request->result = result;
}

IOReturn k380_set_media(bool media)
{
	struct mode_request request = {
		.report = { 0x10, 0xff, 0x0b, 0x1e, media ? 0x01 : 0x00, 0, 0 },
		.result = kIOReturnNoDevice
	};
	IOHIDManagerRef manager = IOHIDManagerCreate(NULL, kIOHIDOptionsTypeNone);
	if (!manager)
		return kIOReturnNoMemory;

	// IOHIDManagerOpen opens every matching device. Filter before opening.
	CFDictionaryRef match = k380_matching();
	if (!match) {
		CFRelease(manager);
		return kIOReturnNoMemory;
	}
	IOHIDManagerSetDeviceMatching(manager, match);
	CFRelease(match);
	IOReturn result = IOHIDManagerOpen(manager, kIOHIDOptionsTypeNone);
	if (result == kIOReturnSuccess) {
		CFSetRef devices = IOHIDManagerCopyDevices(manager);
		if (devices) {
			CFSetApplyFunction(devices, send_report, &request);
			CFRelease(devices);
		}
		result = request.result;
		IOHIDManagerClose(manager, kIOHIDOptionsTypeNone);
	}
	CFRelease(manager);
	return result;
}

struct battery_request {
	uint8_t feature, function, data[3];
	bool received;
};

static void battery_reply(void *context, IOReturn result, void *sender,
	IOHIDReportType type, uint32_t id, uint8_t *bytes, CFIndex length)
{
	(void)sender;
	if (result || type != kIOHIDReportTypeInput || (id != 0x10 && id != 0x11)) return;
	struct battery_request *request = context;
	if (length < 7 || bytes[0] != id || bytes[1] != 0xff ||
	    bytes[2] != request->feature || bytes[3] != request->function) return;
	memcpy(request->data, bytes + 4, 3);
	request->received = true;
}

static bool query(IOHIDDeviceRef device, struct battery_request *request,
	uint8_t feature, uint8_t function, uint8_t first, uint8_t second)
{
	*request = (struct battery_request){ .feature = feature, .function = function };
	const uint8_t report[] = { 0x10, 0xff, feature, function, first, second, 0 };
	if (IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0x10, report, sizeof(report)))
		return false;
	CFAbsoluteTime end = CFAbsoluteTimeGetCurrent() + 0.6;
	while (!request->received && CFAbsoluteTimeGetCurrent() < end)
		CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.05, true);
	return request->received;
}

// Only called from a worker thread with existing Input Monitoring permission.
static int battery_status(IOHIDDeviceRef device)
{
	if (IOHIDDeviceOpen(device, kIOHIDOptionsTypeNone)) return -1;
	struct battery_request request = {0};
	uint8_t buffer[64];
	CFRunLoopRef loop = CFRunLoopGetCurrent();
	IOHIDDeviceRegisterInputReportCallback(device, buffer, sizeof(buffer), battery_reply, &request);
	IOHIDDeviceScheduleWithRunLoop(device, loop, kCFRunLoopDefaultMode);
	int percent = -1;
	// HID++ ROOT.GetFeature(0x1000), BATTERY STATUS.GetBatteryLevelAndStatus.
	if (query(device, &request, 0, 0x0d, 0x10, 0) && request.data[0] &&
	    query(device, &request, request.data[0], 0x0d, 0, 0) && request.data[0] <= 100)
		percent = request.data[0];
	IOHIDDeviceUnscheduleFromRunLoop(device, loop, kCFRunLoopDefaultMode);
	IOHIDDeviceRegisterInputReportCallback(device, buffer, sizeof(buffer), NULL, NULL);
	IOHIDDeviceClose(device, kIOHIDOptionsTypeNone);
	return percent;
}

static int number_property(IOHIDDeviceRef device, CFStringRef key, int fallback)
{
	CFTypeRef value = IOHIDDeviceGetProperty(device, key);
	int number;
	if (value && CFGetTypeID(value) == CFNumberGetTypeID() &&
	    CFNumberGetValue((CFNumberRef)value, kCFNumberIntType, &number)) return number;
	return fallback;
}

struct k380_info k380_get_info(bool query_battery)
{
	struct k380_info info = { .battery_percent = -1 };
	IOHIDManagerRef manager = IOHIDManagerCreate(NULL, kIOHIDOptionsTypeNone);
	if (!manager) return info;
	CFDictionaryRef match = k380_matching();
	if (match) {
		IOHIDManagerSetDeviceMatching(manager, match);
		CFRelease(match);
		CFSetRef devices = IOHIDManagerCopyDevices(manager);
		if (devices && CFSetGetCount(devices)) {
			CFIndex count = CFSetGetCount(devices);
			IOHIDDeviceRef *list = calloc((size_t)count, sizeof(*list));
			if (list) {
				CFSetGetValues(devices, (const void **)list);
				IOHIDDeviceRef device = list[0];
				info.connected = true;
				int rawVersion = number_property(device, CFSTR(kIOHIDVersionNumberKey), 0);
				// macOS exposes the K380 firmware as 0x4201; Bluetooth reports it as 66.0.1.
				info.version = rawVersion;
				info.battery_percent = number_property(device, CFSTR("BatteryPercent"), -1);
				if (query_battery && info.battery_percent < 0 &&
				    IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted)
					info.battery_percent = battery_status(device);
				free(list);
			}
		}
		if (devices) CFRelease(devices);
	}
	CFRelease(manager);
	return info;
}
