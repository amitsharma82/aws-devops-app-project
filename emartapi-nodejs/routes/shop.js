const fs = require("fs");
const express = require("express");
const router = express.Router();
const multer = require("multer");
const jwt = require("jsonwebtoken");
const path = require("path");

const secretOrKey = require("../config/keys").secretOrKey;

const User = require("../models/User"); // User model
const Product = require("../models/Product"); // Product model
const Category = require("../models/Category"); // Category model
const Order = require("../models/Order"); // Order model

const validateCategoryInput = require("../validation/category"); // category validation
const validateProductInput = require("../validation/product"); // product validation
const validateOrderInput = require("../validation/order"); // product validation

// Multer configuration
const MIME_TYPE_MAP = { "image/png": "png", "image/jpg": "jpg", "image/jpeg": "jpg" };
const imageDirectory = path.join(__dirname, "..", "images");
const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    const isValidFile = MIME_TYPE_MAP[file.mimetype];
    let error = new Error("Invalid mime type");
    if (isValidFile) error = null;
    cb(error, imageDirectory);
  },
  filename: (req, file, cb) => {
    const name = file.originalname
      .toLowerCase()
      .split(" ")
      .join("-")
      .split(".")
      .slice(0, -1)
      .join(".");
    const ext = MIME_TYPE_MAP[file.mimetype];
    cb(null, name + "-" + Date.now() + "." + ext);
  }
});

//--------------------------------Middleware--------------------------------//

function verifyToken(req, res, next) {
  const authorization = req.headers.authorization || "";
  const [scheme, token] = authorization.split(" ");
  if (scheme !== "Bearer" || !token) {
    return res.status(401).send("Unauthorized request");
  }
  try {
    const payload = jwt.verify(token, secretOrKey, { algorithms: ["HS256"] });
    req.userId = payload.id;
    return next();
  } catch (error) {
    return res.status(401).send("Unauthorized request");
  }
}

// Admin-only routes. The role is read from the database on every request,
// not from the token, so a demoted admin loses access at once.
async function requireAdmin(req, res, next) {
  try {
    const user = await User.findById(req.userId).select("role");
    if (user && user.role === 1) return next();
    return res.status(403).json({ success: false, message: "Admin access required" });
  } catch {
    return res.status(403).json({ success: false, message: "Admin access required" });
  }
}

// Routes with :userId act on that user's cart and orders, so the id in the
// URL must be the logged-in user's own id.
function requireSelf(req, res, next) {
  if (req.params.userId && req.params.userId === String(req.userId)) return next();
  return res.status(403).json({ success: false, message: "Forbidden" });
}

// Escape user text before using it inside a MongoDB regular expression.
function escapeRegex(text) {
  return String(text).replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

// Store a masked card number: the receipt only shows the last 4 digits,
// and the full number is never kept.
function maskCard(credit) {
  const digits = String(credit).replace(/\D/g, "");
  return "*".repeat(Math.max(digits.length - 4, 0)) + digits.slice(-4);
}

// Image URLs are stored as paths, served by the gateway at /images/ on the
// same origin. Building them from the Host header let a client choose the
// host that every other user's browser loads the image from.
const imagePath = filename => "/images/" + filename;

// Delete an uploaded image. A file that is already gone is not an error, and
// no failure here may send a response: the route sends its own.
async function removeImage(imageUrl) {
  if (!imageUrl) return;
  try {
    await fs.promises.unlink(path.join(imageDirectory, path.basename(imageUrl)));
  } catch (err) {
    if (err.code !== "ENOENT") console.error("Failed to delete image file:", err.message);
  }
}

// Cart quantities must be whole numbers in a sane range, since the order
// total is summed from them.
const MAX_QUANTITY = 100;
function parseQuantity(value) {
  const quantity = Number(value);
  return Number.isInteger(quantity) && quantity >= 1 && quantity <= MAX_QUANTITY ? quantity : null;
}

//----------------------------------Routes----------------------------------//

// @route   GET /shop/info
// @desc    Get products and orders info
// @access  Public
router.get("/info", async (req, res) => {
  try {
    const productsTotal = await Product.countDocuments();
    const ordersTotal = await Order.countDocuments();
    res.json({ success: true, productsTotal, ordersTotal });
  } catch {
    res.status(404).json({ success: false, message: "Failed to retrive information" });
  }
});

// @route   GET /shop/products
// @desc    Get products
// @access  Private
router.get("/products", verifyToken, (req, res) => {
  Product.find()
    .populate("category", "cat_name")
    .sort({ updatedAt: -1 })
    .then(products => res.json({ success: true, products }))
    .catch(err => res.status(404).json({ success: false, message: "No products found" }));
});

// @route   GET /shop/products/:id
// @desc    Get product by id
// @access  Private
router.get("/products/:id", verifyToken, (req, res) => {
  Product.findById(req.params.id)
    .then(product => res.json({ success: true, product }))
    .catch(err => res.status(404).json({ success: false, message: "No product found with that ID" }));
});

// @route   GET /shop/category/:category
// @desc    Get products by category
// @access  Private
router.get("/category/:category", verifyToken, (req, res) => {
  Category.find({ cat_name: req.params.category })
    .populate({ path: "products", select: "-category" })
    .sort({ updatedAt: -1 })
    .then(products => res.json({ success: true, products: products[0].products }))
    .catch(err => res.status(404).json({ success: false, message: "No products found for this category" }));
});

// @route   GET /shop/search/:prod_name
// @desc    Get products by product name
// @access  Private
router.get("/search/:prod_name", verifyToken, (req, res) => {
  Product.find({ prod_name: { $regex: escapeRegex(req.params.prod_name).slice(0, 100), $options: "i" } })
    .populate("category")
    .sort({ updatedAt: -1 })
    .then(products => res.json({ success: true, products }))
    .catch(err => res.status(404).json({ success: false, message: "No products found by this name" }));
});

// @route   GET /shop/category
// @desc    Get categories
// @access  Private
router.get("/category", verifyToken, (req, res) => {
  Category.find()
    .then(categories => res.json({ success: true, categories }))
    .catch(err => res.status(404).json({ success: false, message: "No categories found" }));
});

// @route   POST /shop/category
// @desc    Create category
// @access  Private
router.post("/category", verifyToken, requireAdmin, (req, res) => {
  const { errors, isValid } = validateCategoryInput(req.body);
  if (!isValid) return res.status(400).json({ success: false, message: errors.cat_name });
  Category.findOne({ cat_name: req.body.cat_name })
    .then(category => {
      if (category) {
        errors.cat_name = "Category already exists";
        return res.status(400).json({ success: false, message: errors.cat_name });
      } else {
        const newCategory = new Category({ cat_name: req.body.cat_name });
        return newCategory.save().then(category => res.json({ success: true, category }));
      }
    })
    .catch(err => res.status(404).json({ success: false, message: "Could not create new category" }));
});

// @route   POST /shop
// @desc    Create product
// @access  Private
router.post("/", verifyToken, requireAdmin, multer({ storage: storage }).single("imageUrl"), (req, res) => {
  const { errors, isValid } = validateProductInput(req.body);
  if (!isValid) {
    if (req.file) removeImage(req.file.filename);
    return res.status(400).json({ success: false, errors });
  }
  if (!req.file) return res.status(400).json({ success: false, errors: { imageUrl: "Product image is required" } });
  Category.findOne({ cat_name: req.body.category })
    .then(category => {
      if (!category) {
        const newCategory = new Category({ cat_name: req.body.category });
        return newCategory.save();
      } else return category;
    })
    .then(category => {
      const newProduct = new Product({
        prod_name: req.body.prod_name,
        price: req.body.price,
        imageUrl: imagePath(req.file.filename),
        category: category._id
      });
      return newProduct.save();
    })
    .then(product =>
      Category.findById(product.category).then(category => {
        category.products.push(product._id);
        return category.save().then(category => res.json({ success: true, product, category }));
      })
    )
    .catch(err => {
      removeImage(req.file.filename);
      res.status(404).json({ success: false, message: "Could not create new product" });
    });
});

// @route   PUT /shop/:id
// @desc    Update product
// @access  Private
router.put("/:id", verifyToken, requireAdmin, multer({ storage: storage }).single("imageUrl"), async (req, res) => {
  const imageFile = req.file;
  const newProductName = req.body.prod_name;
  const newPrice = req.body.price;
  const newCategoryName = req.body.category;
  // On any failure the new upload is deleted, and the product keeps its old image.
  const fail = (status, body) => {
    if (imageFile) removeImage(imageFile.filename);
    return res.status(status).json({ success: false, ...body });
  };
  const nameError = validateProductInput.checkName(newProductName);
  if (newProductName && nameError) return fail(400, { errors: { prod_name: nameError } });
  const priceError = validateProductInput.checkPrice(newPrice);
  if (newPrice && priceError) return fail(400, { errors: { price: priceError } });
  try {
    const product = await Product.findById(req.params.id);
    if (!product) return fail(404, { message: "Product not found" });
    const oldCategory = await Category.findById(product.category);
    let newCategory = null;
    if (newCategoryName && (!oldCategory || newCategoryName !== oldCategory.cat_name)) {
      newCategory = await Category.findOne({ cat_name: newCategoryName });
      if (!newCategory) return fail(400, { errors: { category: "Category does not exist" } });
    }
    const oldImageUrl = product.imageUrl;
    if (imageFile) product.imageUrl = imagePath(imageFile.filename);
    if (newProductName) product.prod_name = newProductName;
    if (newPrice) product.price = newPrice;
    if (newCategory) product.category = newCategory._id;
    const updatedProduct = await product.save();
    if (newCategory) {
      newCategory.products.push(product._id);
      await newCategory.save();
      if (oldCategory) {
        oldCategory.products.pull(product._id);
        await oldCategory.save();
      }
    }
    // Only now, with the new image saved, is the old file no longer needed.
    if (imageFile) await removeImage(oldImageUrl);
    res.json({ success: true, product: updatedProduct });
  } catch (err) {
    return fail(404, { message: "Failed to update product" });
  }
});

// @route   DELETE /shop/:id
// @desc    Delete product
// @access  Private
router.delete("/:id", verifyToken, requireAdmin, async (req, res) => {
  try {
    const product = await Product.findById(req.params.id);
    if (!product) return res.status(404).json({ success: false, message: "Product not found" });
    const category = await Category.findById(product.category);
    if (category) {
      category.products.pull(product._id);
      await category.save();
    }
    await product.deleteOne();
    await removeImage(product.imageUrl);
    res.json({ success: true, message: product.prod_name + " was deleted" });
  } catch {
    res.status(404).json({ success: false, message: "Failed to delete product" });
  }
});

// @route   PUT /shop/cart/:userId/:productId
// @desc    Add product to cart
// @access  Private
router.put("/cart/:userId/:productId", verifyToken, requireSelf, async (req, res) => {
  const quantity = parseQuantity(req.body.quantity);
  if (quantity === null)
    return res.status(400).json({ success: false, message: `Quantity must be a whole number from 1 to ${MAX_QUANTITY}` });
  try {
    const user = await User.findById(req.params.userId);
    const product = await Product.findById(req.params.productId);
    if (!user || !product) return res.status(404).json({ success: false, message: "Product not found" });
    const currProductIndex = user.cart.items.findIndex(item => item.productId.toString() === req.params.productId);
    if (currProductIndex !== -1) {
      const item = user.cart.items[currProductIndex];
      const newQuantity = item.quantity + quantity;
      if (newQuantity > MAX_QUANTITY)
        return res.status(400).json({ success: false, message: `At most ${MAX_QUANTITY} of one product per order` });
      item.quantity = newQuantity;
      item.prod_total = newQuantity * product.price;
    } else
      user.cart.items.push({
        productId: req.params.productId,
        prod_name: product.prod_name,
        quantity,
        prod_total: quantity * product.price
      });
    if (user.cart.status !== "open") {
      user.cart.created = Date.now();
      user.cart.status = "open";
    }
    const updateUserCart = await user.save();
    res.json({ success: true, user });
  } catch {
    res.status(404).json({ success: false, message: "Failed adding product to cart" });
  }
});

// @route   PUT /shop/cart/delete/:userId/:productId
// @desc    Delete product from cart
// @access  Private
router.put("/cart/delete/:userId/:productId", verifyToken, requireSelf, async (req, res) => {
  try {
    const user = await User.findById(req.params.userId);
    const removeProductIndex = user.cart.items.findIndex(item => item.productId.toString() === req.params.productId);
    if (removeProductIndex !== -1) {
      user.cart.items.splice(removeProductIndex, 1);
      const updateUserCart = await user.save();
    }
    res.json({ success: true, user });
  } catch {
    res.status(404).json({ success: false, message: "Failed to remove product from cart" });
  }
});

// @route   PUT /shop/empty-cart/:userId
// @desc    Empty cart
// @access  Private
router.put("/empty-cart/:userId", verifyToken, requireSelf, async (req, res) => {
  try {
    const user = await User.findById(req.params.userId);
    const userOrders = await Order.find()
      .where("user.userId")
      .equals(req.params.userId);
    if (userOrders.length > 0) user.cart.status = "open";
    else user.cart.status = "new";
    user.cart.items = [];
    const savedUser = await user.save();
    res.json({ success: true, user: savedUser });
  } catch {
    res.status(404).json({ success: false, message: "Failed to empty cart" });
  }
});

// @route   GET /shop/orders
// @desc    Get orders. Admins get every order; other users get only the
//          shipping dates, which the order form needs to find booked days.
// @access  Private
router.get("/orders", verifyToken, async (req, res) => {
  const user = await User.findById(req.userId).select("role").catch(() => null);
  const isAdmin = user && user.role === 1;
  Order.find({}, isAdmin ? null : { _id: 0, "user.ship": 1 })
    .sort({ updatedAt: -1 })
    .then(orders => res.json({ success: true, orders }))
    .catch(err => res.status(404).json({ success: false, message: "No orders found" }));
});

// @route   GET /shop/orders/:userId
// @desc    Get orders by customer
// @access  Private
router.get("/orders/:userId", verifyToken, requireSelf, (req, res) => {
  Order.find()
    .where("user.userId")
    .equals(req.params.userId)
    .sort({ updatedAt: -1 })
    .then(orders => res.json({ success: true, orders }))
    .catch(err => res.status(404).json({ success: false, message: "No orders found" }));
});

// @route   PUT /shop/orders
// @desc    Start order, change cart status to 'pending'
// @access  Private
router.put("/orders/:userId", verifyToken, requireSelf, (req, res) => {
  User.findById(req.params.userId)
    .then(user => {
      if (!user || user.cart.items.length === 0)
        return res.status(400).json({ success: false, message: "Your cart is empty" });
      user.cart.status = "pending";
      return user.save().then(user => res.json({ success: true, user }));
    })
    .catch(err => res.status(404).json({ success: false, message: "Can't start your order" }));
});

// @route   PUT /shop/open-cart/:userId
// @desc    Revoke order, change cart status to 'open' again
// @access  Private
router.put("/open-cart/:userId", verifyToken, requireSelf, (req, res) => {
  User.findById(req.params.userId)
    .then(user => {
      if (!user || user.cart.items.length === 0)
        return res.status(400).json({ success: false, message: "Your cart is empty" });
      user.cart.status = "open";
      return user.save().then(user => res.json({ success: true, user }));
    })
    .catch(err => res.status(404).json({ success: false, message: "Can't revoke order status" }));
});

// @route   POST /shop/orders
// @desc    Create order
// @access  Private
router.post("/orders/:userId", verifyToken, requireSelf, async (req, res) => {
  try {
    const user = await User.findById(req.params.userId).populate();
    const orders = await Order.find();
    const products = Array.from(user.cart.items);
    const city = req.body.city;
    const street = req.body.street;
    const credit = req.body.credit;
    const ship = req.body.ship;
    // checks if cart is empty
    if (products.length > 0) {
      let takenDates = [];
      let isTaken;
      // checks if credit card number is valid
      if (credit) {
        if (!validateOrderInput.checkCreditCard(credit))
          return res.status(404).json({ success: false, message: "Credit card number is invalid" });
      } else return res.status(404).json({ success: false, message: "Credit card number is required" });
      // checks if shipping date is valid and also if its precedes / same as order date
      if (ship) {
        if (!validateOrderInput.checkShipDate(ship))
          return res.status(404).json({ success: false, message: "Shipping date is invalid" });
      } else return res.status(404).json({ success: false, message: "Shipping date is required" });
      // checks if orders for shipping date are fully booked
      if (orders) {
        const dates = orders.map(order => order.user.ship.toISOString().split("T")[0]);
        const allShipDates = dates.reduce((a, b) => {
          if (a.indexOf(b) < 0) a.push(b);
          return a;
        }, []);
        takenDates = allShipDates.filter(shipDate => dates.filter(date => date == shipDate).length > 2);
        if (takenDates.length > 0) {
          isTaken = takenDates.filter(date => date === ship).length > 0;
          if (isTaken)
            return res
              .status(404)
              .json({ success: false, message: `Shipping on ${ship} is already booked for 3 orders` });
        }
      }
      const totalOrderPrice = validateOrderInput.calcOrderTotal(products, "prod_total");
      const newOrder = new Order({
        products: Array.from(products),
        user: {
          city: city ? city : user.city,
          street: street ? street : user.street,
          credit: maskCard(credit),
          order: Date.now(),
          ship: ship,
          userId: req.params.userId
        },
        total: totalOrderPrice
      });
      const savedOrder = await newOrder.save();
      user.cart.status = "closed";
      user.cart.items = [];
      const updateCartStatus = await user.save();
      res.json({ success: true, takenDates, order: savedOrder, user: updateCartStatus });
    } else res.status(404).json({ success: false, message: "Your cart is empty" });
  } catch {
    res.status(404).json({ success: false, message: "Could not process order" });
  }
});

// @route   GET /shop/current
// @desc    Return current user data
// @access  Private
router.get("/current", verifyToken, (req, res) => {
  User.findById(req.userId)
    .then(user =>
      Order.find()
        .where("user.userId")
        .equals(req.userId)
        .sort({ updatedAt: -1 })
        .then(orders => res.json({ success: true, user, orders }))
    )
    .catch(err => res.status(404).json({ success: false, message: "Could not fetch user data" }));
});

module.exports = router;
