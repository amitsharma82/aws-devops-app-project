const assert = require("assert");
const validateLoginInput = require("../validation/login");
const validateRegisterInput = require("../validation/register");

const validLogin = validateLoginInput({
  email: "reader@example.test",
  password: "example-password"
});
assert.strictEqual(validLogin.isValid, true);

const invalidLogin = validateLoginInput({ email: "not-an-email", password: "" });
assert.strictEqual(invalidLogin.isValid, false);
assert.ok(invalidLogin.errors.email);
assert.ok(invalidLogin.errors.password);

const validRegistration = validateRegisterInput({
  cardId: "123456789",
  fname: "Example",
  lname: "Reader",
  email: "reader@example.test",
  password: "example-password",
  password2: "example-password",
  street: "Example Street",
  city: "Example City"
});
assert.strictEqual(validRegistration.isValid, true);

const weakPasswordRegistration = validateRegisterInput({
  cardId: "123456789",
  fname: "Example",
  lname: "Reader",
  email: "reader@example.test",
  password: "weak",
  password2: "weak",
  street: "Example Street",
  city: "Example City"
});
assert.strictEqual(weakPasswordRegistration.isValid, false);
assert.ok(weakPasswordRegistration.errors.password);

console.log("Node.js validation tests passed.");
