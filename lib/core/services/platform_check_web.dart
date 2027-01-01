/// The web build does not subscribe to motion sensors (requires secure
/// context and browser permission); shake-to-roll is mobile-only.
bool get isMobileSensorPlatform => false;

/// The browser cannot call the Ludopedia API because its preflight
/// rejects CORS; integrations are shown disabled on web.
bool get supportsIntegrations => false;
