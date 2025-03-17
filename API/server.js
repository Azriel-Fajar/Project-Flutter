// server.js  
const express = require('express');  
const bodyParser = require('body-parser');  
const cors = require('cors');  
  
const app = express();  
const PORT = process.env.PORT || 3000;  
  
// Middleware  
app.use(cors());  
app.use(bodyParser.json());  
  
// Sample in-memory data store  
let posts = [];  
  
// API endpoint to create a post  
app.post('/posts', (req, res) => {  
  const { content } = req.body;  
  const newPost = {  
    id: posts.length + 1, // Simple ID generation  
    content,  
  };  
  posts.push(newPost);  
  res.status(201).json(newPost); // Respond with the created post  
});  
  
// API endpoint to retrieve all posts  
app.get('/posts', (req, res) => {  
  res.json(posts); // Respond with the list of posts  
});  
  
// Start the server  
app.listen(PORT, () => {  
  console.log(`Server is running on http://localhost:${PORT}`);  
});  
