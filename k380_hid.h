#pragma once

#include <stdbool.h>
#include <IOKit/IOReturn.h>

// false = -f off (F1–F12), true = -f on (media keys).
IOReturn k380_set_media(bool media);

struct k380_info {
	bool connected;
	int battery_percent;
	int version;
};

struct k380_info k380_get_info(bool query_battery);
