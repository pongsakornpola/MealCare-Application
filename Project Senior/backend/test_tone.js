const axios = require('axios');

async function test() {
  try {
    const res = await axios.post('http://localhost:5000/api/ai/health-coach', {
      message: 'สวัสดีครับ ผมอยากปรึกษาเรื่องเบาหวาน'
    });
    console.log('Response:', res.data.reply);
  } catch (err) {
    console.error('Error:', err.message);
  }
}

test();
