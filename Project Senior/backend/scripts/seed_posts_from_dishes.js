const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });
const db = require('../src/db');

async function main() {
  console.log('Starting seed of posts from dishes...');

  try {
    // 1. Get all dishes
    const [dishes] = await db.query('SELECT * FROM dishes');
    console.log(`Found ${dishes.length} dishes.`);

    let newPostsCount = 0;

    for (const dish of dishes) {
      // 2. Check if post exists for this dish
      const [existing] = await db.query('SELECT id FROM posts WHERE dish_id = ?', [dish.id]);
      if (existing.length > 0) {
        continue; // Skip if already exists
      }

      // 3. Extract nutrition from description if possible
      // Example text: "Estimated Nutrition per serving (Calories, Protein, Carbs, Fat)"
      // We'll look for numbers near keywords.
      const desc = dish.description || '';
      
      const parseValue = (text, regex) => {
        const match = text.match(regex);
        if (match && match[1]) {
          // Remove non-numeric chars except dot
          return parseFloat(match[1].replace(/[^0-9.]/g, '')) || 0;
        }
        return 0;
      };

      // Flexible regexes for Thai or English
      const cal = parseValue(desc, /(?:Calories|พลังงาน)\s*[:\s]\s*([0-9]+)/i);
      const protein = parseValue(desc, /(?:Protein|โปรตีน)\s*[:\s]\s*([0-9.]+)/i);
      const carbs = parseValue(desc, /(?:Carbs|คาร์โบไฮเดรต)\s*[:\s]\s*([0-9.]+)/i);
      const fat = parseValue(desc, /(?:Fat|ไขมัน)\s*[:\s]\s*([0-9.]+)/i);

      // 4. Insert into posts
      await db.query(
        `INSERT INTO posts 
        (title, content, image_url, tags, dish_id, calories_kcal, protein_g, carbs_g, fat_g, created_at) 
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NOW())`,
        [
          dish.name,
          dish.description,
          dish.image_url || '', // Use dish image
          dish.tags,
          dish.id,
          cal,
          protein,
          carbs,
          fat
        ]
      );

      console.log(`Created post for: ${dish.name} (Cal: ${cal}, P: ${protein}, C: ${carbs}, F: ${fat})`);
      newPostsCount++;
    }

    console.log(`Done! Created ${newPostsCount} new posts.`);
    process.exit(0);

  } catch (err) {
    console.error('Error seeding posts:', err);
    process.exit(1);
  }
}

main();
