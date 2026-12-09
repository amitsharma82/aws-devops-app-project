const bcrypt = require("bcryptjs");
const mongoose = require("mongoose");
const Validator = require("validator");
const User = require("../models/User");

function required(name) {
  const value = process.env[name];
  if (!value) {
    throw new Error(`Missing required environment variable: ${name}`);
  }
  return value;
}

async function createAdmin() {
  await mongoose.connect(required("MONGO_URI"));

  const email = required("ADMIN_EMAIL");
  const password = required("ADMIN_PASSWORD");
  const cardId = required("ADMIN_CARD_ID");
  const fname = required("ADMIN_FIRST_NAME");
  const lname = required("ADMIN_LAST_NAME");
  const city = required("ADMIN_CITY");
  const street = required("ADMIN_STREET");

  if (!Validator.isEmail(email)) {
    throw new Error("ADMIN_EMAIL must be a valid email address");
  }
  if (password.length < 12 || password.length > 72) {
    throw new Error("ADMIN_PASSWORD must be between 12 and 72 characters");
  }
  if (!Validator.isLength(cardId, { min: 9, max: 9 }) || !Validator.isNumeric(cardId)) {
    throw new Error("ADMIN_CARD_ID must contain exactly 9 digits");
  }

  const existingUser = await User.findOne({ $or: [{ email }, { cardId }] });
  if (existingUser) {
    throw new Error("An account already uses ADMIN_EMAIL or ADMIN_CARD_ID");
  }

  const user = new User({
    role: 1,
    cardId,
    fname,
    lname,
    email,
    password: await bcrypt.hash(password, 10),
    city,
    street
  });
  await user.save();
}

async function main() {
  try {
    await createAdmin();
    console.log("Admin account created.");
  } catch (error) {
    console.error("Admin account creation failed:", error.message);
    process.exitCode = 1;
  } finally {
    try {
      await mongoose.disconnect();
    } catch (error) {
      console.error("MongoDB disconnect failed:", error.message);
      process.exitCode = 1;
    }
  }
}

main();
