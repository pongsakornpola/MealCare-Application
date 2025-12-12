require('dotenv').config();
const { GoogleGenerativeAI } = require('@google/generative-ai');

async function testGemini() {
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) {
    console.error('Error: GEMINI_API_KEY is not set in .env');
    return;
  }

  console.log('Testing Gemini API with key starting with:', apiKey.substring(0, 5) + '...');

  const genAI = new GoogleGenerativeAI(apiKey);
  
  // Try to list models
  try {
      console.log('Listing available models...');
      // Note: getGenerativeModel doesn't list models. We need to use the model manager if available, 
      // but the SDK structure is usually specific. 
      // Actually, for this SDK version, listing models might require a different call.
      // Let's try to just hit the list models endpoint via fetch if the SDK doesn't expose it easily in this version.
      // Wait, the error message said: "Call ListModels to see the list of available models"
      
      // We can try to assume standard models or use a direct fetch to list models.
      // Let's use a direct fetch to the API to see what's going on.
      const listModelsUrl = `https://generativelanguage.googleapis.com/v1beta/models?key=${apiKey}`;
      const response = await fetch(listModelsUrl);
      const data = await response.json();
      
      if (data.models) {
          console.log('Available models:');
          data.models.forEach(m => {
              if (m.supportedGenerationMethods && m.supportedGenerationMethods.includes('generateContent')) {
                  console.log(`- ${m.name}`);
              }
          });
      } else {
          console.log('Could not list models via fetch:', JSON.stringify(data));
      }

  } catch (err) {
      console.error('Error listing models:', err);
  }

  // Try to list models if possible, or just try a few known ones
  const modelsToTest = [
    "gemini-3-pro-preview",
    "gemini-exp-1206",
    "gemini-2.0-flash"
  ];

  for (const modelName of modelsToTest) {
    console.log(`\nTesting model: ${modelName}`);
    try {
      const model = genAI.getGenerativeModel({ model: modelName });
      const result = await model.generateContent("Hello, are you working?");
      const response = await result.response;
      console.log(`Success! Response: ${response.text()}`);
      break; // Stop if one works
    } catch (error) {
      console.error(`Failed with ${modelName}:`);
      console.error(error.message);
      if (error.response) {
        console.error('Error details:', JSON.stringify(error.response, null, 2));
      }
    }
  }
}

testGemini();







