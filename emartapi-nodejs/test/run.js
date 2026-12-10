const assert = require("assert");
const validateLoginInput = require("../validation/login");
const validateRegisterInput = require("../validation/register");
const validateProductInput = require("../validation/product");
const validateCategoryInput = require("../validation/category");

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

// Product and category names must not carry markup (stored XSS).
assert.strictEqual(validateProductInput({ prod_name: "Green tea", price: "4", category: "Drinks" }).isValid, true);
const htmlProduct = validateProductInput({ prod_name: "<svg/onload=x()>", price: "4", category: "Drinks" });
assert.strictEqual(htmlProduct.isValid, false);
assert.ok(htmlProduct.errors.prod_name);
assert.strictEqual(validateProductInput({ prod_name: "Tea", price: "4", category: "<b>x</b>" }).isValid, false);
assert.strictEqual(validateProductInput.checkName("<img src=x>"), "Name must not contain < or >");
assert.strictEqual(validateProductInput.checkName("Green tea"), null);
assert.strictEqual(validateCategoryInput({ cat_name: "<i>x</i>" }).isValid, false);
assert.strictEqual(validateCategoryInput({ cat_name: "Drinks" }).isValid, true);

// Product price
assert.strictEqual(validateProductInput.checkPrice("4.5"), null);
assert.strictEqual(validateProductInput.checkPrice("abc"), "Price must be a number");
assert.strictEqual(validateProductInput.checkPrice("-5"), "Price must be greater than 0");
assert.strictEqual(validateProductInput.checkPrice("0"), "Price must be greater than 0");
assert.strictEqual(validateProductInput({ prod_name: "Tea", price: "-1", category: "Drinks" }).isValid, false);

// CORS: same-origin requests are allowed at any address, cross-site ones only if listed
const { isAllowedOrigin } = require("../config/cors");
const listed = ["http://localhost"];
assert.strictEqual(isAllowedOrigin(undefined, "localhost", listed), true);
assert.strictEqual(isAllowedOrigin("http://localhost", "localhost", listed), true);
assert.strictEqual(isAllowedOrigin("http://127.0.0.1", "127.0.0.1", listed), true);
assert.strictEqual(isAllowedOrigin("http://192.168.1.5:8080", "192.168.1.5:8080", listed), true);
assert.strictEqual(isAllowedOrigin("http://evil.example", "localhost", listed), false);
assert.strictEqual(isAllowedOrigin("http://evil.example", undefined, listed), false);
assert.strictEqual(isAllowedOrigin("null", "localhost", listed), false);

console.log("Node.js validation tests passed.");
