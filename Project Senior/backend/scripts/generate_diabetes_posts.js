const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });
const { GoogleGenerativeAI } = require('@google/generative-ai');
const db = require('../src/db');

async function main() {
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) {
    console.error('Missing GEMINI_API_KEY in .env');
    process.exit(1);
  }

  const genAI = new GoogleGenerativeAI(apiKey);
  const model = genAI.getGenerativeModel({ model: 'gemini-2.0-flash' });

  const TOTAL_DISHES = 50;
  const BATCH_SIZE = 5; // Safe batch size
  let generatedCount = 0;

  console.log(`Starting generation of ${TOTAL_DISHES} diabetes-friendly dishes...`);

  // Keep track of names to avoid duplicates in this run
  const generatedNames = new Set();

  while (generatedCount < TOTAL_DISHES) {
    const remaining = TOTAL_DISHES - generatedCount;
    const count = Math.min(BATCH_SIZE, remaining);
    
    console.log(`Generating batch of ${count} dishes... (Total so far: ${generatedCount})`);

    const prompt = `
      Generate ${count} unique and popular Thai dishes suitable for people preventing diabetes (low sugar, low carb, healthy fats).
      Do not repeat these dishes: ${Array.from(generatedNames).join(', ')}.
      
      For each dish, provide:
      1. Name (in Thai)
      2. Detailed Description (in Thai) which MUST include:
         - Brief introduction suitable for health conscious people
         - List of Ingredients (with quantities)
         - Step-by-step Cooking Instructions
         - Estimated Nutrition per serving (Calories, Protein, Carbs, Fat)
      3. Tags (comma separated string, e.g., "เบาหวาน, ลดน้ำหนัก, อาหารไทย")
      
      Output strict JSON array of objects:
      [
        {
          "name": "...",
          "description": "...",
          "tags": "..."
        }
      ]
      Do not include markdown formatting like \`\`\`json. Just the raw JSON.
    `;

    try {
      const result = await model.generateContent(prompt);
      let text = result.response.text();
      // Clean up markdown if present
      text = text.replace(/```json/g, '').replace(/```/g, '').trim();
      
      let dishes = [];
      try {
        dishes = JSON.parse(text);
      } catch (e) {
        console.error('Failed to parse JSON from AI. Raw text:', text.substring(0, 100) + '...');
        // Try to fix common JSON errors or just skip
        continue; 
      }

      if (!Array.isArray(dishes)) {
        console.error('AI response was not an array');
        continue;
      }

      for (const dish of dishes) {
        const { name, description, tags } = dish;
        
        if (!name || generatedNames.has(name)) continue;

        // Insert into MySQL
        // Schema: id, name, description, image_url, tags, diet_labels, rating_avg, rating_count
        try {
           await db.query(
            `INSERT INTO dishes (name, description, image_url, tags, diet_labels, rating_avg, rating_count)
             VALUES (?, ?, ?, ?, ?, ?, ?)`,
            [
              name, 
              description, 
              '', // image_url empty
              tags, 
              'DiabetesFriendly,LowSugar', // diet_labels
              0, // rating_avg
              0  // rating_count
            ]
          );
          console.log(`Saved: ${name}`);
          generatedNames.add(name);
          generatedCount++;
        } catch (dbErr) {
          console.error(`Database error for ${name}:`, dbErr.message);
        }
      }

      // Small delay to be nice to the API
      await new Promise(r => setTimeout(r, 2000));

    } catch (err) {
      console.error('Error in batch generation:', err);
      // Wait a bit longer on error
      await new Promise(r => setTimeout(r, 5000));
    }
  }

  console.log('Done! Generated ' + generatedCount + ' dishes.');
  process.exit(0);
}

main();
