#ifndef CMultitouch_h
#define CMultitouch_h

#include <stdint.h>

// =============================================================================
// MultitouchSupport.framework — Reverse-Engineered Type Definitions
// =============================================================================
// These types describe the private MultitouchSupport.framework data layout.
// They have been stable across macOS 10.x through macOS 15+.
// The framework is loaded dynamically via dlopen in TouchTracker.swift.
// =============================================================================

/// 2D vector used for normalized and absolute touch positions.
typedef struct {
    float x;
    float y;
} MTVector;

/// Represents a single touch contact on the trackpad.
/// Layout must match the framework's internal struct exactly.
typedef struct {
    int32_t frame;
    double  timestamp;
    int32_t pathIndex;
    int32_t state;       // See MT_TOUCH_STATE_* constants below
    int32_t fingerID;
    int32_t handID;
    MTVector normalized; // Normalized position: (0,0) bottom-left to (1,1) top-right
    float   zTotal;      // Total pressure/force
    int32_t field9;
    float   angle;       // Contact angle in radians
    float   majorAxis;   // Major axis of contact ellipse
    float   minorAxis;   // Minor axis of contact ellipse
    MTVector absolute;   // Absolute position in device units
    int32_t field14;
    int32_t field15;
    float   zDensity;    // Pressure density
} MTTouch;

// Touch state constants
#define MT_TOUCH_STATE_NOT_TRACKING  1
#define MT_TOUCH_STATE_START         2
#define MT_TOUCH_STATE_HOVERING      3
#define MT_TOUCH_STATE_TOUCHING      4
#define MT_TOUCH_STATE_LIFTING       5
#define MT_TOUCH_STATE_INVALID       6

// =============================================================================
// NX Key Type Constants — For simulating media key events
// =============================================================================

#define NX_KEYTYPE_SOUND_UP            0
#define NX_KEYTYPE_SOUND_DOWN          1
#define NX_KEYTYPE_BRIGHTNESS_UP       2
#define NX_KEYTYPE_BRIGHTNESS_DOWN     3
#define NX_KEYTYPE_ILLUMINATION_UP    21
#define NX_KEYTYPE_ILLUMINATION_DOWN  22

// Key event data flags (used in NSEvent.data1 encoding)
#define NX_KEY_DATA_DOWN  0x0A00
#define NX_KEY_DATA_UP    0x0B00

#endif /* CMultitouch_h */
