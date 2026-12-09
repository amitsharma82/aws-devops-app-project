function required(name) {
  const value = process.env[name];
  if (!value) {
    throw new Error(`Missing required environment variable: ${name}`);
  }
  return value;
}

const port = Number(process.env.PORT || 5000);
if (!Number.isInteger(port) || port < 1 || port > 65535) {
  throw new Error("PORT must be an integer between 1 and 65535");
}

const secretOrKey = required("JWT_SECRET");
if (secretOrKey.length < 32) {
  throw new Error("JWT_SECRET must be at least 32 characters long");
}

const corsOrigins = (process.env.CORS_ORIGINS || "http://localhost:4200")
  .split(",")
  .map(origin => origin.trim())
  .filter(Boolean);

module.exports = {
  mongoURI: required("MONGO_URI"),
  secretOrKey,
  port,
  corsOrigins
};
