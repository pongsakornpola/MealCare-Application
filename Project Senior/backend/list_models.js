require('dotenv').config();
const { GoogleGenerativeAI } = require('@google/generative-ai');

async function listModels() {
  const key = process.env.GEMINI_API_KEY;
  if (!key) {
    console.log('No GEMINI_API_KEY found');
    return;
  }
  const genAI = new GoogleGenerativeAI(key);
  try {
      // There isn't a direct listModels on genAI instance in node sdk usually?
      // Actually there is in the underlying API but SDK might wrap it.
      // Let's try to just test known names.
      const models = ['gemini-1.5-flash-001', 'gemini-1.5-flash-002', 'gemini-1.5-pro-001', 'gemini-1.5-pro-002', 'gemini-pro-vision'];
      
      for (const m of models) {
          try {
            const model = genAI.getGenerativeModel({ model: m });
            const res = await model.generateContent('Hi');
            console.log(`Model ${m} WORKS. Response: ${await res.response.text()}`);
          } catch (e) {
              console.log(`Model ${m} FAILED: ${e.message.split('\n')[0]}`);
          }
      }

  } catch (e) {
    console.error('Error:', e);
  }
}

listModels();
