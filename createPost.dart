import 'package:flutter/material.dart';
import 'package:green_land/models.dart';
import 'color.dart'; // Assuming ColorApp is defined in this file

class CreatePostPage extends StatefulWidget {
  final Function(Post) onPostCreated;
  final Post? existingPost;  // Optional existingPost for editing
  
  const CreatePostPage({
    super.key,
    required this.onPostCreated,
    this.existingPost,  // Accept existing post for editing
  });

  @override
  _CreatePostPageState createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final _contentController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    // If we are editing an existing post, pre-fill the controller with the existing content
    if (widget.existingPost != null) {
      _contentController.text = widget.existingPost!.content;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: ColorApp.mainColor,
        title: Text(
          widget.existingPost == null ? 'Create Post' : 'Edit Post',  // Adjust title for edit mode
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _contentController,
                decoration: InputDecoration(
                  labelText: 'Post Content',
                  labelStyle: TextStyle(color: ColorApp.mainColor),
                  hintText: 'What would you like to share?',
                  hintStyle: TextStyle(color: ColorApp.mainColor.withOpacity(0.6)),
                  filled: true,
                  fillColor: ColorApp.secondryColor,
                  border: OutlineInputBorder(),
                ),
                maxLines: 5,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter post content';
                  }
                  return null;
                },
              ),
              SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  if (_formKey.currentState?.validate() ?? false) {
                    final post = Post(
                      username: '1',  // Replace with dynamic username if necessary
                      content: _contentController.text,
                      comments: [],
                      reactions: {"like": 0, "stars": 0},
                    );

                    // If existing post, update it, otherwise create new
                    widget.onPostCreated(post);
                    Navigator.pop(context); // Close the Create Post page and go back to MainPage
                  }
                },
                child: Text(widget.existingPost == null ? 'Publish' : 'Update Post'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: ColorApp.mainColor,
                  padding: EdgeInsets.symmetric(vertical: 10, horizontal: 20),
                  textStyle: TextStyle(fontSize: 16, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}