/// The web build does not subscribe to motion sensors (requires secure
/// context and browser permission); shake-to-roll is mobile-only.
bool get isMobileSensorPlatform => false;
