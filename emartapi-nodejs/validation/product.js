const Validator = require("validator");
const isEmpty = require("./is-empty");

// Names are shown in the UI. Angular escapes them, but rejecting markup here
// keeps HTML out of the database for any other client.
const NAME_PATTERN = /^[^<>]*$/;

function checkName(name) {
  if (typeof name !== "string") return null;
  if (!NAME_PATTERN.test(name)) return "Name must not contain < or >";
  if (!Validator.isLength(name, { min: 2, max: 30 })) return "Product name must be between 2 and 30 characters";
  return null;
}

function checkPrice(price) {
  const text = typeof price === "number" ? String(price) : price;
  if (typeof text !== "string" || !Validator.isNumeric(text)) return "Price must be a number";
  if (!(Number(text) > 0)) return "Price must be greater than 0";
  return null;
}

module.exports = function validateProductInput(data) {
  let errors = {};

  data.prod_name = !isEmpty(data.prod_name) ? data.prod_name : "";
  data.price = !isEmpty(data.price) ? data.price : "";
  data.category = !isEmpty(data.category) ? data.category : "";

  if (!Validator.isLength(data.prod_name, { min: 2, max: 30 })) {
    errors.prod_name = "Product name must be between 2 and 30 characters";
  }

  if (!NAME_PATTERN.test(data.prod_name)) {
    errors.prod_name = "Product name must not contain < or >";
  }

  if (!Validator.isLength(data.category, { min: 2, max: 30 })) {
    errors.category = "Category must be between 2 and 30 characters";
  }

  if (!NAME_PATTERN.test(data.category)) {
    errors.category = "Category must not contain < or >";
  }

  const priceError = checkPrice(data.price);
  if (priceError) {
    errors.price = priceError;
  }

  if (Validator.isEmpty(data.prod_name)) {
    errors.prod_name = "Product name field is required";
  }

  if (Validator.isEmpty(data.category)) {
    errors.category = "Category field is required";
  }

  if (Validator.isEmpty(data.price)) {
    errors.price = "Price field is required";
  }

  return {
    errors,
    isValid: isEmpty(errors)
  };
};

module.exports.checkName = checkName;
module.exports.checkPrice = checkPrice;
