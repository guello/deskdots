#pragma once

#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <stdbool.h>

typedef int CGSConnectionID;

__attribute__((weak_import)) extern CGSConnectionID CGSMainConnectionID(void);
__attribute__((weak_import)) extern CFArrayRef CGSCopyManagedDisplaySpaces(CGSConnectionID connection) CF_RETURNS_RETAINED;
__attribute__((weak_import)) extern CFStringRef SLSCopyActiveMenuBarDisplayIdentifier(CGSConnectionID connection) CF_RETURNS_RETAINED;
__attribute__((weak_import)) extern uint64_t SLSSpaceCreate(CGSConnectionID connection, int flags, int options);
__attribute__((weak_import)) extern CGError SLSSpaceSetAbsoluteLevel(CGSConnectionID connection, uint64_t space, int level);
__attribute__((weak_import)) extern CGError SLSShowSpaces(CGSConnectionID connection, CFArrayRef spaces);
__attribute__((weak_import)) extern CGError SLSAddWindowsToSpaces(CGSConnectionID connection, CFArrayRef windows, CFArrayRef spaces);
__attribute__((weak_import)) extern void SLSMoveWindowsToManagedSpace(CGSConnectionID connection, CFArrayRef windows, uint64_t space);

bool SkyLightIsAvailable(void);
