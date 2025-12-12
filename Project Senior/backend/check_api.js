const http = require('http');

http.get('http://localhost:5000/api/dishes', (res) => {
  let data = '';
  res.on('data', (chunk) => { data += chunk; });
  res.on('end', () => {
    try {
      const json = JSON.parse(data);
      console.log('Count:', json.length);
      if (json.length > 0) {
        console.log('First item sample:', JSON.stringify(json[0], null, 2));
        const withCal = json.filter(i => i.calories != null);
        console.log('Items with calories:', withCal.length);
      }
    } catch (e) {
      console.error(e);
    }
  });
}).on('error', (err) => {
  console.error('Error:', err.message);
});
