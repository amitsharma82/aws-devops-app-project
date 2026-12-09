const express = require("express");
const router = express.Router();
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");

const secretOrKey = require("../config/keys").secretOrKey;
const { sendNotificationEmail } = require("../config/mailer");
const User = require("../models/User"); // User model

const validateRegisterInput = require("../validation/register"); // register validation
const validateLoginInput = require("../validation/login"); // login validation

//----------------------------------Routes----------------------------------//

// @route   POST /user/register
// @desc    Register user
// @access  Public
router.post("/register", (req, res) => {
  const { errors, isValid } = validateRegisterInput(req.body);
  if (!isValid) return res.status(400).json({ success: false, message: errors });
  User.findOne({ email: req.body.email }).then(user => {
    if (user) {
      errors.email = "Email already exists";
      return res.status(400).json({ success: false, message: errors.email });
    } else {
      User.findOne({ cardId: req.body.cardId }).then(user => {
        if (user) {
          errors.cardId = "Personal ID already exists";
          return res.status(400).json({ success: false, message: errors.cardId });
        } else {

          const newUser = new User({
            role: 0,
            cardId: req.body.cardId,
            fname: req.body.fname,
            lname: req.body.lname,
            email: req.body.email,
            password: req.body.password,
            city: req.body.city,
            street: req.body.street
          });
          bcrypt.genSalt(10, (err, salt) => {
            if (err) {
              console.error("Password salt generation failed:", err);
              return res.status(500).json({ success: false, message: "Could not register user" });
            }
            bcrypt.hash(newUser.password, salt, (err, hash) => {
              if (err) {
                console.error("Password hashing failed:", err);
                return res.status(500).json({ success: false, message: "Could not register user" });
              }
              newUser.password = hash;
              newUser
                .save()
                .then(user => {
                  const safeUser = user.toObject();
                  delete safeUser.password;
                  sendNotificationEmail({
                    to: user.email,
                    subject: "E-Mart registration successful",
                    text: `Dear ${user.fname}, your registration is complete. Welcome to E-Mart.`
                  }).catch(error => {
                    console.error("Registration notification email failed:", error);
                  });
                  return res.status(201).json({ success: true, user: safeUser });
                })
                .catch(error => {
                  console.error("User registration failed:", error);
                  return res.status(500).json({ success: false, message: "Could not register user" });
                });
            });
          });
        }
      });
    }
  });
});

// @route   POST /user/login
// @desc    Login user | Returning JWT Token
// @access  Public
router.post("/login", (req, res) => {
  const { errors, isValid } = validateLoginInput(req.body);
  if (!isValid) return res.status(400).json({ success: false, message: errors });
  const email = req.body.email;
  const password = req.body.password;
  User.findOne({ email }).then(user => {
    if (!user) {
      errors.email = "User not found";
      return res.status(400).json({ success: false, message: errors.email });
    }
    bcrypt.compare(password, user.password).then(isMatch => {
      if (isMatch) {
        // Create JWT payload
        const payload = {
          id: user.id,
          fname: user.fname,
          lname: user.lname
        };
        // Sign token
        jwt.sign(payload, secretOrKey, { algorithm: "HS256", expiresIn: "1h" }, (err, token) => {
          if (err) {
            console.error("JWT signing failed:", err);
            return res.status(500).json({ success: false, message: "Could not create session" });
          }
          const safeUser = user.toObject();
          delete safeUser.password;
          sendNotificationEmail({
            to: user.email,
            subject: "E-Mart login notification",
            text: `A login to your E-Mart account occurred at ${new Date().toISOString()}.`
          }).catch(error => {
            console.error("Login notification email failed:", error);
          });
          return res.json({ success: true, message: "Token was assigned", token, user: safeUser });
        });
      } else {
        errors.password = "Password is incorrect";
        return res.status(400).json({ success: false, message: errors.password });
      }
    }).catch(error => {
      console.error("Login failed:", error);
      return res.status(500).json({ success: false, message: "Could not log in" });
    });
  }).catch(error => {
    console.error("User lookup during login failed:", error);
    return res.status(500).json({ success: false, message: "Could not log in" });
  });
});

module.exports = router;
