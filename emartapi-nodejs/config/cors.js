// Decides whether a request's Origin may call the API.
//
// A browser sends an Origin header on every POST/PUT/DELETE, even to its own
// site. The gateway passes the browser's Host through unchanged, so a request
// whose Origin host equals its Host is same-origin and always allowed: the
// site works at whatever address it is opened with (localhost, 127.0.0.1, a
// LAN IP). A cross-site request has a different Origin and must be listed in
// CORS_ORIGINS.
function isAllowedOrigin(origin, host, corsOrigins) {
  if (!origin) return true; // not sent by a browser, or a same-origin GET
  if (corsOrigins.includes(origin)) return true;
  try {
    return Boolean(host) && new URL(origin).host === host;
  } catch {
    return false;
  }
}

module.exports = { isAllowedOrigin };
