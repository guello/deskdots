#include "SkyLight.h"

bool SkyLightIsAvailable(void) {
  return CGSMainConnectionID && CGSCopyManagedDisplaySpaces && SLSCopyActiveMenuBarDisplayIdentifier && SLSSpaceCreate
    && SLSSpaceSetAbsoluteLevel && SLSShowSpaces && SLSAddWindowsToSpaces && SLSMoveWindowsToManagedSpace;
}
