-- Schema for MySQL (MealCare)
CREATE DATABASE IF NOT EXISTS mealcare CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE mealcare;

-- User table (requested name: User_Account)
CREATE TABLE IF NOT EXISTS User_Account (
  id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(255) NOT NULL DEFAULT '',
  email VARCHAR(255) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('user','admin') NOT NULL DEFAULT 'user',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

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
);

-- Nutrition details per dish (supports per serving and per 100g)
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
);

-- Recipe details per dish (ingredients/steps stored as JSON text)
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
);

-- Per-user dish ratings with aggregation stored on dishes
CREATE TABLE IF NOT EXISTS dish_ratings (
  dish_id INT NOT NULL,
  user_id INT NOT NULL,
  rating DECIMAL(3,1) NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (dish_id, user_id),
  FOREIGN KEY (dish_id) REFERENCES dishes(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES User_Account(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS favorites (
  user_id INT NOT NULL,
  dish_id INT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, dish_id),
  FOREIGN KEY (user_id) REFERENCES User_Account(id) ON DELETE CASCADE,
  FOREIGN KEY (dish_id) REFERENCES dishes(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS messages (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NULL,
  sender ENUM('user','admin') NOT NULL,
  content TEXT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_messages_user (user_id),
  FOREIGN KEY (user_id) REFERENCES User_Account(id) ON DELETE SET NULL
);

-- General posts for Home feed
CREATE TABLE IF NOT EXISTS posts (
  id INT AUTO_INCREMENT PRIMARY KEY,
  title VARCHAR(255) NOT NULL,
  content TEXT NOT NULL,
  image_url VARCHAR(512) DEFAULT '',
  tags TEXT NULL,
  dish_id INT NULL,
  author_id INT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_posts_created (created_at),
  FOREIGN KEY (dish_id) REFERENCES dishes(id) ON DELETE SET NULL,
  FOREIGN KEY (author_id) REFERENCES User_Account(id) ON DELETE SET NULL
);

-- Dish posts for per-dish user content
CREATE TABLE IF NOT EXISTS dish_posts (
  id INT AUTO_INCREMENT PRIMARY KEY,
  dish_id INT NOT NULL,
  title VARCHAR(255) NOT NULL DEFAULT '',
  content TEXT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_dish_posts_dish (dish_id),
  INDEX idx_dish_posts_created (created_at),
  FOREIGN KEY (dish_id) REFERENCES dishes(id) ON DELETE CASCADE
);