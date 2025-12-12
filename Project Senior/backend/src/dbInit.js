const mysql = require('mysql2/promise');

async function ensureSchema() {
  const host = process.env.DB_HOST || '127.0.0.1';
  const port = process.env.DB_PORT ? Number(process.env.DB_PORT) : 3306;
  const user = process.env.DB_USER || 'root';
  const password = process.env.DB_PASSWORD || '';
  const dbName = process.env.DB_NAME || 'mealcare';

  // Connect without database first, create DB
  const conn = await mysql.createConnection({ host, port, user, password });
  await conn.query(`CREATE DATABASE IF NOT EXISTS \`${dbName}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci`);
  await conn.end();

  // Connect to target DB and create tables
  const db = await mysql.createConnection({ host, port, user, password, database: dbName });

  // Ensure correct user table name: User_Account
  // If a misspelled table exists, migrate/rename it.
  try {
    const [oldT] = await db.query("SHOW TABLES LIKE 'User_Acoount'");
    const [newT] = await db.query("SHOW TABLES LIKE 'User_Account'");
    if (oldT.length && !newT.length) {
      await db.query('RENAME TABLE `User_Acoount` TO `User_Account`');
    }
  } catch (_) {
    // ignore rename errors
  }

  await db.query(`
    CREATE TABLE IF NOT EXISTS User_Account (
      id INT AUTO_INCREMENT PRIMARY KEY,
      name VARCHAR(255) NOT NULL DEFAULT '',
      email VARCHAR(255) NOT NULL UNIQUE,
      password_hash VARCHAR(255) NOT NULL,
      role ENUM('user','admin') NOT NULL DEFAULT 'user',
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    ) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
  `);

  // User Health Profile
  // Check if we need to migrate schema (e.g. rename columns)
  // For simplicity, we just create if not exists with the new schema.
  // If columns mismatch, we might need manual ALTER.
  // Here we try to add columns if they are missing.
  await db.query(`
    CREATE TABLE IF NOT EXISTS user_health_profiles (
      id INT AUTO_INCREMENT PRIMARY KEY,
      user_id INT NOT NULL,
      age INT,
      gender ENUM('male','female','other'),
      weight DECIMAL(5,2),
      height DECIMAL(5,2),
      activity_level ENUM('sedentary','light','moderate','active','very_active'),
      congenital_disease TEXT,
      dietary_restrictions TEXT,
      bmi DECIMAL(5,2),
      bmr DECIMAL(8,2),
      tdee DECIMAL(8,2),
      health_goal TEXT,
      ai_recommendation TEXT,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
      FOREIGN KEY (user_id) REFERENCES User_Account(id) ON DELETE CASCADE
    ) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
  `);

  // Attempt to add 'id' column if it's missing (Primary Key migration scenario)
  try {
    const [cols] = await db.query("SHOW COLUMNS FROM user_health_profiles LIKE 'id'");
    if (cols.length === 0) {
      // If table exists but has no 'id' column (likely user_id was PK), we need to fix it.
      // 1. Drop old PK
      await db.query('ALTER TABLE user_health_profiles DROP PRIMARY KEY');
      // 2. Add id column
      await db.query('ALTER TABLE user_health_profiles ADD COLUMN id INT AUTO_INCREMENT PRIMARY KEY FIRST');
      // 3. Add Unique index on user_id (since one profile per user)
      await db.query('ALTER TABLE user_health_profiles ADD UNIQUE INDEX idx_user_id (user_id)');
    }
  } catch (e) {
    // ignore if table doesn't exist or other errors
  }
  
  // Fix column names (weight_kg -> weight, height_cm -> height) if old schema exists
  try {
    const [cols] = await db.query("SHOW COLUMNS FROM user_health_profiles LIKE 'weight_kg'");
    if (cols.length > 0) {
      await db.query('ALTER TABLE user_health_profiles CHANGE COLUMN weight_kg weight DECIMAL(5,2)');
    }
  } catch (_) {}
  try {
    const [cols] = await db.query("SHOW COLUMNS FROM user_health_profiles LIKE 'height_cm'");
    if (cols.length > 0) {
      await db.query('ALTER TABLE user_health_profiles CHANGE COLUMN height_cm height DECIMAL(5,2)');
    }
  } catch (_) {}

  // Dishes
  await db.query(`
    CREATE TABLE IF NOT EXISTS dishes (
      id INT AUTO_INCREMENT PRIMARY KEY,
      name VARCHAR(255) NOT NULL,
      description TEXT,
      image_url VARCHAR(512),
      tags TEXT,
      diet_labels TEXT NULL,
      rating_avg DECIMAL(3,1) NULL,
      rating_count INT DEFAULT 0,
      price DECIMAL(10,2) NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      INDEX idx_dishes_name (name)
    ) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
  `);

  // Backfill columns if table already existed without them
  try { await db.query('ALTER TABLE dishes ADD COLUMN diet_labels TEXT NULL'); } catch (_) {}
  try { await db.query('ALTER TABLE dishes ADD COLUMN rating_avg DECIMAL(3,1) NULL'); } catch (_) {}
  try { await db.query('ALTER TABLE dishes ADD COLUMN rating_count INT DEFAULT 0'); } catch (_) {}

  // Nutrition details per dish
  await db.query(`
    CREATE TABLE IF NOT EXISTS dish_nutrition (
      id INT AUTO_INCREMENT PRIMARY KEY,
      dish_id INT NOT NULL,
      basis ENUM('per_serving','per_100g') NOT NULL DEFAULT 'per_serving',
      serving_size_g INT NULL,
      serving_size_text VARCHAR(255) NULL,
      calories_kcal DECIMAL(8,2) DEFAULT 0,
      protein_g DECIMAL(8,2) DEFAULT 0,
      carbs_g DECIMAL(8,2) DEFAULT 0,
      sugar_g DECIMAL(8,2) DEFAULT 0,
      fat_g DECIMAL(8,2) DEFAULT 0,
      saturated_fat_g DECIMAL(8,2) DEFAULT 0,
      trans_fat_g DECIMAL(8,2) DEFAULT 0,
      fiber_g DECIMAL(8,2) DEFAULT 0,
      sodium_mg INT DEFAULT 0,
      cholesterol_mg INT DEFAULT 0,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      UNIQUE KEY uniq_dish_basis (dish_id, basis),
      INDEX idx_dish_nutrition_dish (dish_id),
      FOREIGN KEY (dish_id) REFERENCES dishes(id) ON DELETE CASCADE
    ) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
  `);

  // Recipe details per dish
  await db.query(`
    CREATE TABLE IF NOT EXISTS dish_recipe (
      id INT AUTO_INCREMENT PRIMARY KEY,
      dish_id INT NOT NULL,
      cooking_method VARCHAR(255) DEFAULT '',
      cooking_time_min INT NULL,
      difficulty ENUM('easy','medium','hard') DEFAULT 'easy',
      ingredients_json TEXT NULL,
      steps_json TEXT NULL,
      allergens TEXT NULL,
      notes TEXT NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      UNIQUE KEY uniq_dish_recipe (dish_id),
      INDEX idx_dish_recipe_dish (dish_id),
      FOREIGN KEY (dish_id) REFERENCES dishes(id) ON DELETE CASCADE
    ) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
  `);

  // Per-user ratings
  await db.query(`
    CREATE TABLE IF NOT EXISTS dish_ratings (
      dish_id INT NOT NULL,
      user_id INT NOT NULL,
      rating DECIMAL(3,1) NOT NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      PRIMARY KEY (dish_id, user_id),
      FOREIGN KEY (dish_id) REFERENCES dishes(id) ON DELETE CASCADE,
      FOREIGN KEY (user_id) REFERENCES User_Account(id) ON DELETE CASCADE
    ) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
  `);

  // Favorites linking to User_Account
  await db.query(`
    CREATE TABLE IF NOT EXISTS favorites (
      user_id INT NOT NULL,
      dish_id INT NOT NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      PRIMARY KEY (user_id, dish_id),
      FOREIGN KEY (user_id) REFERENCES User_Account(id) ON DELETE CASCADE,
      FOREIGN KEY (dish_id) REFERENCES dishes(id) ON DELETE CASCADE
    ) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
  `);

  // Messages linking to User_Account
  await db.query(`
    CREATE TABLE IF NOT EXISTS messages (
      id INT AUTO_INCREMENT PRIMARY KEY,
      user_id INT NULL,
      sender ENUM('user','admin') NOT NULL,
      content TEXT NOT NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      INDEX idx_messages_user (user_id),
      FOREIGN KEY (user_id) REFERENCES User_Account(id) ON DELETE SET NULL
    ) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
  `);

  // General posts for Home feed
  await db.query(`
    CREATE TABLE IF NOT EXISTS posts (
      id INT AUTO_INCREMENT PRIMARY KEY,
      title VARCHAR(255) NOT NULL,
      content TEXT NOT NULL,
      image_url VARCHAR(512) DEFAULT '',
      tags TEXT NULL,
      dish_id INT NULL,
      author_id INT NULL,
      calories_kcal DECIMAL(8,2) DEFAULT 0,
      protein_g DECIMAL(8,2) DEFAULT 0,
      carbs_g DECIMAL(8,2) DEFAULT 0,
      fat_g DECIMAL(8,2) DEFAULT 0,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      INDEX idx_posts_created (created_at),
      FOREIGN KEY (dish_id) REFERENCES dishes(id) ON DELETE SET NULL,
      FOREIGN KEY (author_id) REFERENCES User_Account(id) ON DELETE SET NULL
    ) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
  `);

  // Backfill nutrition columns for existing posts table
  try { await db.query('ALTER TABLE posts ADD COLUMN calories_kcal DECIMAL(8,2) DEFAULT 0'); } catch (_) {}
  try { await db.query('ALTER TABLE posts ADD COLUMN protein_g DECIMAL(8,2) DEFAULT 0'); } catch (_) {}
  try { await db.query('ALTER TABLE posts ADD COLUMN carbs_g DECIMAL(8,2) DEFAULT 0'); } catch (_) {}
  try { await db.query('ALTER TABLE posts ADD COLUMN fat_g DECIMAL(8,2) DEFAULT 0'); } catch (_) {}

  // Dish posts
  await db.query(`
    CREATE TABLE IF NOT EXISTS dish_posts (
      id INT AUTO_INCREMENT PRIMARY KEY,
      dish_id INT NOT NULL,
      title VARCHAR(255) NOT NULL DEFAULT '',
      content TEXT NOT NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      INDEX idx_dish_posts_dish (dish_id),
      INDEX idx_dish_posts_created (created_at),
      FOREIGN KEY (dish_id) REFERENCES dishes(id) ON DELETE CASCADE
    ) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
  `);

  await db.end();
}

module.exports = { ensureSchema };