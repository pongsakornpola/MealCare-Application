
require('dotenv').config();
const { GoogleGenerativeAI } = require('@google/generative-ai');

// Explicitly use the user's key to test
const GEMINI_API_KEY = 'AIzaSyAzJHfIOF_gt_rNFB1TkteEC5-R_usuU7Q';

async function testModel(modelName) {
  console.log(`\nTesting model: ${modelName}`);
  const genAI = new GoogleGenerativeAI(GEMINI_API_KEY);
  const model = genAI.getGenerativeModel({ model: modelName });

  try {
    const result = await model.generateContent('Hello');
    console.log(`SUCCESS with ${modelName}!`);
    console.log('Response:', result.response.text());
    return true;
  } catch (error) {
    console.error(`FAILED with ${modelName}:`);
    console.error(error.message);
    if (error.message.includes('429')) {
        console.error('>>> QUOTA EXCEEDED (429) <<<');
    }
    return false;
  }
}

async function runTests() {
    console.log('Testing Gemini Key:', GEMINI_API_KEY);
    await testModel('gemini-flash-latest'); // The one used in backend
    await testModel('gemini-1.5-flash-002');
}

runTests();