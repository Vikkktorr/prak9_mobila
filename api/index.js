const express = require("express");
const cors = require("cors");
const jwt = require("jsonwebtoken");
const bcrypt = require("bcryptjs");
const fs = require("fs");
const path = require("path");

const app = express();
const PORT = 4000;
const JWT_SECRET = "super-secret-key-change-me";
const DATA_PATH = path.join(__dirname, "data.json");

app.use(cors());
app.use(express.json());

function readDb() {
  const raw = fs.readFileSync(DATA_PATH, "utf8");
  return JSON.parse(raw);
}

function writeDb(db) {
  fs.writeFileSync(DATA_PATH, JSON.stringify(db, null, 2), "utf8");
}

function signToken(user) {
  return jwt.sign({ userId: user.id, email: user.email }, JWT_SECRET, {
    expiresIn: "2h",
  });
}

function authMiddleware(req, res, next) {
  const authHeader = req.headers.authorization || "";
  const [scheme, token] = authHeader.split(" ");
  if (scheme !== "Bearer" || !token) {
    return res.status(401).json({ message: "Токен не передан" });
  }

  try {
    const payload = jwt.verify(token, JWT_SECRET);
    req.user = payload;
    next();
  } catch (_err) {
    return res.status(401).json({ message: "Невалидный токен" });
  }
}

app.get("/health", (_req, res) => {
  res.json({ ok: true });
});

app.post("/auth/register", (req, res) => {
  const { email, password, name } = req.body;
  if (!email || !password || !name) {
    return res.status(400).json({ message: "Нужны name, email и password" });
  }

  const db = readDb();
  const exists = db.users.find((u) => u.email.toLowerCase() === email.toLowerCase());
  if (exists) {
    return res.status(409).json({ message: "Пользователь уже существует" });
  }

  const user = {
    id: `u_${Date.now()}`,
    name,
    email,
    passwordHash: bcrypt.hashSync(password, 10),
  };

  db.users.push(user);
  db.carts[user.id] = [];
  writeDb(db);

  const token = signToken(user);
  return res.status(201).json({
    token,
    user: { id: user.id, name: user.name, email: user.email },
  });
});

app.post("/auth/login", (req, res) => {
  const { email, password } = req.body;
  if (!email || !password) {
    return res.status(400).json({ message: "Нужны email и password" });
  }

  const db = readDb();
  const user = db.users.find((u) => u.email.toLowerCase() === email.toLowerCase());
  if (!user || !bcrypt.compareSync(password, user.passwordHash)) {
    return res.status(401).json({ message: "Неверный email или пароль" });
  }

  const token = signToken(user);
  return res.json({
    token,
    user: { id: user.id, name: user.name, email: user.email },
  });
});

app.get("/products", (_req, res) => {
  const db = readDb();
  res.json(db.products);
});

app.get("/cart", authMiddleware, (req, res) => {
  const db = readDb();
  const userCart = db.carts[req.user.userId] || [];
  const cartWithProducts = userCart
    .map((item) => {
      const product = db.products.find((p) => p.id === item.productId);
      if (!product) return null;
      return { product, quantity: item.quantity };
    })
    .filter(Boolean);

  res.json(cartWithProducts);
});

app.post("/cart", authMiddleware, (req, res) => {
  const { productId, quantity = 1 } = req.body;
  if (!productId || quantity < 1) {
    return res.status(400).json({ message: "Нужны productId и quantity >= 1" });
  }

  const db = readDb();
  const product = db.products.find((p) => p.id === productId);
  if (!product) {
    return res.status(404).json({ message: "Товар не найден" });
  }

  const userId = req.user.userId;
  if (!db.carts[userId]) db.carts[userId] = [];

  const existing = db.carts[userId].find((i) => i.productId === productId);
  if (existing) {
    existing.quantity += quantity;
  } else {
    db.carts[userId].push({ productId, quantity });
  }

  writeDb(db);
  res.status(201).json({ message: "Товар добавлен в корзину" });
});

app.delete("/cart/:productId", authMiddleware, (req, res) => {
  const { productId } = req.params;
  const db = readDb();
  const userId = req.user.userId;
  const currentCart = db.carts[userId] || [];
  db.carts[userId] = currentCart.filter((item) => item.productId !== productId);
  writeDb(db);
  res.json({ message: "Товар удален из корзины" });
});

app.listen(PORT, () => {
  console.log(`API started on http://localhost:${PORT}`);
});
