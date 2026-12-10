const path = require("path");
const express = require("express");
const mongoose = require("mongoose");
const bodyParser = require("body-parser");
const cors = require("cors");
const colors = require("colors");

const { mongoURI, port, corsOrigins } = require("./config/keys");
const { isAllowedOrigin } = require("./config/cors");

const userRoutes = require("./routes/user");
const shopRoutes = require("./routes/shop");


const app = express();
// The gateway matches paths case-sensitively (its login rate limit is on
// /api/user/), so Express must too: otherwise /api/User/login would be
// served while skipping the limit.
app.set("case sensitive routing", true);

const corsRejected = new Error("Origin is not allowed by CORS");
app.use(cors((req, callback) => {
  if (isAllowedOrigin(req.headers.origin, req.headers.host, corsOrigins)) {
    return callback(null, { origin: true });
  }
  return callback(corsRejected);
}));
// A rejected cross-site request gets a 403, not Express's default 500.
app.use((err, req, res, next) => {
  if (err === corsRejected) return res.status(403).json({ success: false, message: err.message });
  return next(err);
});
app.use(bodyParser.json());
app.use(bodyParser.urlencoded({ extended: false }));
app.use(express.json());
app.use(express.urlencoded({ extended: false }));
app.use("/images", express.static(path.join(__dirname, "images")));

app.get("/health/live", (req, res) => {
  res.status(200).json({ status: "UP" });
});

app.get("/health/ready", (req, res) => {
  if (mongoose.connection.readyState !== 1) {
    return res.status(503).json({ status: "DOWN", dependency: "mongodb" });
  }
  return res.status(200).json({ status: "UP" });
});

app.use("/api/user", userRoutes);
app.use("/api/shop", shopRoutes);

const server = app.listen(port, () => {
  console.log("Server running on port".magenta, colors.yellow(port));
});

mongoose
  .connect(mongoURI)
  .then(() => {
    console.log("\nConnected to".magenta, "E-MART".cyan, "database".magenta);
  })
  .catch(error => {
    console.error("MongoDB connection failed:", error);
    server.close(() => process.exit(1));
  });

process.on("SIGTERM", () => {
  server.close(() => {
    mongoose.disconnect().catch(error => {
      console.error("MongoDB disconnect failed during shutdown:", error);
      process.exitCode = 1;
    });
  });
});
