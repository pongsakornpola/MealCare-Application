require('dotenv').config();
const { GoogleGenerativeAI } = require('@google/generative-ai');

async function test() {
  const key = process.env.GEMINI_API_KEY;
  if (!key) {
    console.log('No GEMINI_API_KEY found');
    return;
  }
  const genAI = new GoogleGenerativeAI(key);
  
  // Test gemini-1.5-flash
  try {
    const model = genAI.getGenerativeModel({ model: 'gemini-1.5-flash' });
    const res = await model.generateContent('Hello, are you available?');
    console.log('gemini-1.5-flash response:', await res.response.text());
  } catch (e) {
    console.error('gemini-1.5-flash failed:', e.message);
  }

  // Test gemini-1.5-flash-latest
  try {
    const model = genAI.getGenerativeModel({ model: 'gemini-1.5-flash-latest' });
    const res = await model.generateContent('Hello, are you available?');
    console.log('gemini-1.5-flash-latest response:', await res.response.text());
  } catch (e) {
    console.error('gemini-1.5-flash-latest failed:', e.message);
  }
}

test();
