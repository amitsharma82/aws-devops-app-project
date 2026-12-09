const nodemailer = require("nodemailer");

function required(name) {
  const value = process.env[name];
  if (!value) {
    throw new Error(`Missing required environment variable: ${name}`);
  }
  return value;
}

const port = Number(required("SMTP_PORT"));
if (!Number.isInteger(port) || port < 1 || port > 65535) {
  throw new Error("SMTP_PORT must be an integer between 1 and 65535");
}

const secureValue = required("SMTP_SECURE").toLowerCase();
if (secureValue !== "true" && secureValue !== "false") {
  throw new Error("SMTP_SECURE must be either true or false");
}

const sender = required("SMTP_FROM");
const transporter = nodemailer.createTransport({
  host: required("SMTP_HOST"),
  port,
  secure: secureValue === "true",
  auth: {
    user: required("SMTP_USER"),
    pass: required("SMTP_PASSWORD")
  }
});

function sendNotificationEmail({ to, subject, text }) {
  return transporter.sendMail({ from: sender, to, subject, text });
}

module.exports = { sendNotificationEmail };
