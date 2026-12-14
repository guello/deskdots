#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>

typedef int CGSConnectionID;

extern CGSConnectionID CGSMainConnectionID(void);
extern CFArrayRef CGSCopyManagedDisplaySpaces(CGSConnectionID connection) CF_RETURNS_RETAINED;
extern CFStringRef SLSCopyActiveMenuBarDisplayIdentifier(CGSConnectionID connection) CF_RETURNS_RETAINED;
extern uint64_t SLSSpaceCreate(CGSConnectionID connection, int flags, int options);
extern CGError SLSSpaceSetAbsoluteLevel(CGSConnectionID connection, uint64_t space, int level);
extern CGError SLSShowSpaces(CGSConnectionID connection, CFArrayRef spaces);
extern CGError SLSAddWindowsToSpaces(CGSConnectionID connection, CFArrayRef windows, CFArrayRef spaces);
