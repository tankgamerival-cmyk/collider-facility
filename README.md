# Collider Facility

Roblox import/controller handoff for the textured collider facility.

## Included in this repository
- [`assets/FacilityMeshController.server.lua`](assets/FacilityMeshController.server.lua): server-owned visual rotor/lid motion and proximity controls.
- [`assets/FacilityMeshController_SETUP.txt`](assets/FacilityMeshController_SETUP.txt): Studio hierarchy, pivot, safety, and integration notes.
- [`assets/Facility_Textured_SETUP.txt`](assets/Facility_Textured_SETUP.txt): textured build hierarchy and import notes.

## Important limits
The controller animates imported models and exposes visual Running/Grinding/LidOpen/RPM state only. It does not create reactor power, process blood bags, create pickups, or migrate the legacy ColliderSurvival gameplay. Do not run it alongside the old builder unchanged; that creates a second facility and separate controls. Roblox Studio texture import and runtime pivots still need validation.

The binary model package (FBX, editable Blender file, texture atlas, and renders) is not included in this repository upload yet.
