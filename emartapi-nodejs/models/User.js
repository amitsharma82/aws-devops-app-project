const mongoose = require("mongoose");
const Schema = mongoose.Schema;

const userSchema = new Schema({
  role: { type: Number, required: true, default: 0, enum: [0, 1] },
  cardId: { type: String, required: true, maxlength: 9 },
  fname: { type: String, required: true },
  lname: { type: String, required: true },
  email: { type: String, required: true },
  // Never loaded unless a query asks for it with .select("+password").
  password: { type: String, required: true, select: false },
  city: { type: String, required: true },
  street: { type: String, required: true },
  cart: {
    created: { type: Date },
    status: { type: String, default: "new" },
    items: [
      {
        productId: { type: Schema.Types.ObjectId, ref: "Product" },
        prod_name: { type: String },
        quantity: { type: Number },
        prod_total: { type: Number, default: 0 }
      }
    ]
  }
});

// Defence in depth: never send the password hash in a JSON response, even
// from a document that was loaded with it.
userSchema.set("toJSON", {
  transform: (doc, ret) => {
    delete ret.password;
    return ret;
  }
});

module.exports = mongoose.model("User", userSchema);
