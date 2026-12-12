#ifndef UVC_SETTINGS_BRIDGE_H
#define UVC_SETTINGS_BRIDGE_H
#include <stdbool.h>
// 0/1 are the global feature state; -1 means unavailable or failed.
int UVCReadEnabled(void);
int UVCWriteEnabled(bool enabled);
const char *UVCLastError(void);
#endif
