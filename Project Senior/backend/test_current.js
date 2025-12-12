require('dotenv').config();
const { GoogleGenerativeAI } = require('@google/generative-ai');

async function test() {
  const key = process.env.GEMINI_API_KEY;
  const genAI = new GoogleGenerativeAI(key);
  try {
    const model = genAI.getGenerativeModel({ model: 'gemini-flash-latest' });
    const res = await model.generateContent('Hi');
    console.log('gemini-flash-latest WORKS:', await res.response.text());
  } catch (e) {
    console.error('gemini-flash-latest FAILED:', e.message);
  }
}
test();
