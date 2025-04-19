import 'dart:ui';
import 'package:flutter/material.dart';
import 'loginPage.dart';
import 'color.dart';
import 'createPost.dart'; // This is where the post creation happens
import 'models.dart';
import 'settings.dart';  // Import the SettingsPage

class MainPage extends StatefulWidget {
  final String username;

  const MainPage({super.key, required this.username});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  List<Post> _posts = [
    Post(
      username: "GreenBot",
      content: "Welcome to GreenLand! Start sharing your eco-friendly ideas.",
      comments: [],
      reactions: {"like": 0, "stars": 0}, // Initially set stars to 0
    )
  ];

  final Set<int> _likedPosts = Set<int>(); // Track liked posts

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: ColorApp.mainColor,
        title: Text(
          'GreenLand',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      drawer: _buildDrawer(),
      body: _buildPostList(),
      floatingActionButton: FloatingActionButton(
        backgroundColor: ColorApp.mainColor,
        child: Icon(Icons.add, color: Colors.white),
        onPressed: () => _createNewPost(),
      ),
    );
  }

  Future<void> _createNewPost() async {
    final newPost = await Navigator.push<Post>(
      context,
      MaterialPageRoute(
        builder: (context) => CreatePostPage(  // This opens the CreatePostPage
          onPostCreated: (post) {
            setState(() {
              _posts.insert(0, post);  // Add the new post at the top of the list
            });
          },
        ),
      ),
    );

    if (newPost != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Post published successfully!"),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Widget _buildDrawer() {
    return Drawer(
      child: Column(
        children: [
          // DrawerHeader with User's first letter as Icon
          DrawerHeader(
            decoration: BoxDecoration(
           //   color: ColorApp.secondryColor,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // CircleAvatar with the first letter of the username
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white,
                  child: Text(
                    widget.username[0].toUpperCase(),  // Displaying the first letter of the username
                    style: TextStyle(fontSize: 24, color: ColorApp.mainColor),
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  widget.username,
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
              ],
            ),
          ),
          // Menu Items in Arabic
          ListTile(
            leading: Icon(Icons.home),
            title: Text('الصفحة الرئيسية'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: Icon(Icons.chat),
            title: Text('استشارة'),
            onTap: () {
              // Navigate to the Consultation page (you need to implement this page)
            },
          ),
          ListTile(
            leading: Icon(Icons.contact_mail),
            title: Text('اتصل'),
            onTap: () {
              // Navigate to the Contact page (you need to implement this page)
            },
          ),
          ListTile(
            leading: Icon(Icons.policy),
            title: Text('سياسة الخصوصية'),
            onTap: () {
              // Navigate to the Privacy Policy page (you need to implement this page)
            },
          ),
          ListTile(
            leading: Icon(Icons.settings),
            title: Text('الإعدادات'),
            onTap: () {
              // Navigate to the SettingsPage when tapped
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => SettingsPage()), // Navigate to SettingsPage
              );
            },
          ),
          Divider(),
          // Spacer to push the logout button to the bottom of the drawer
          Spacer(),
          // Logout Button
          ListTile(
            leading: Icon(Icons.logout, color: Colors.red),
            title: Text('تسجيل الخروج', style: TextStyle(color: Colors.red)),
            onTap: () {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => LoginPage()),
                (Route<dynamic> route) => false,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPostList() {
    return ListView.builder(
      itemCount: _posts.length,
      itemBuilder: (context, index) {
        final post = _posts[index];
        return Card(
          margin: EdgeInsets.all(8),
          color: ColorApp.backgroundColor, // Set background color for the posts
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // User info
                Row(
                  children: [
                    // Display first letter of username in CircleAvatar
                    CircleAvatar(
                      backgroundColor: ColorApp.secondryColor,
                      child: Text(
                        post.username[0],  // Display first letter of username
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                    SizedBox(width: 10),
                    Text(
                      post.username,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: ColorApp.mainColor,
                      ),
                    ),
                    Spacer(),
                    // Ellipsis Icon for Edit and Delete options
                    if (post.username == widget.username) // Only show options for own posts
                      IconButton(
                        icon: Icon(Icons.more_vert),
                        onPressed: () {
                          _showPostOptions(index);
                        },
                      ),
                  ],
                ),
                SizedBox(height: 12),
                // Post content
                Text(
                  post.content,
                  style: TextStyle(color: Colors.black87), // Main text color
                ),
                SizedBox(height: 12),
                // Reactions section
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        _likedPosts.contains(index)
                            ? Icons.thumb_up
                            : Icons.thumb_up_outlined,
                        color: _likedPosts.contains(index)
                            ? ColorApp.mainColor
                            : Colors.black,
                      ),
                      onPressed: () => _likePost(index),
                    ),
                    Text(
                      post.reactions["like"].toString(),
                      style: TextStyle(
                        color: _likedPosts.contains(index)
                            ? ColorApp.mainColor
                            : Colors.black,
                      ),
                    ),
                    SizedBox(width: 20),
                    IconButton(
                      icon: Icon(Icons.comment_outlined),
                      onPressed: () => _showComments(index),
                    ),
                    Text(post.comments.length.toString()),

                    // Rating Button - Bottom right of the post
                    Spacer(),
                    IconButton(
                      icon: Icon(
                        post.reactions["stars"]! > 0 ? Icons.star : Icons.star_border,
                        color: post.reactions["stars"]! > 0 ? ColorApp.mainColor : Colors.black,
                      ),
                      onPressed: () => _openRatingDialog(index),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Show options for editing or deleting a post
  void _showPostOptions(int index) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Post Options'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.edit),
                title: Text('Edit'),
                onTap: () {
                  Navigator.pop(context);
                  _editPost(index);  // Navigate to Edit Post Page
                },
              ),
              ListTile(
                leading: Icon(Icons.delete),
                title: Text('Delete'),
                onTap: () {
                  Navigator.pop(context);
                  _deletePost(index);  // Delete the post
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // Edit post
  void _editPost(int index) async {
    // Pass the current post to CreatePostPage for editing
    final editedPost = await Navigator.push<Post>(
      context,
      MaterialPageRoute(
        builder: (context) => CreatePostPage(
          existingPost: _posts[index],  // Pass the post to be edited
          onPostCreated: (post) {
            setState(() {
              _posts[index] = post; // Update the post with the edited content
            });
          },
        ),
      ),
    );

    if (editedPost != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Post updated successfully!"),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  // Delete post
  void _deletePost(int index) {
    setState(() {
      _posts.removeAt(index); // Remove the post from the list
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Post deleted successfully!"),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _likePost(int index) {
    setState(() {
      if (_likedPosts.contains(index)) {
        _likedPosts.remove(index);
        _posts[index].reactions["like"] = (_posts[index].reactions["like"] ?? 1) - 1;
      } else {
        _likedPosts.add(index);
        _posts[index].reactions["like"] = (_posts[index].reactions["like"] ?? 0) + 1;
      }
    });
  }

  // Function to show comments and add a new one
  void _showComments(int index) {
    TextEditingController commentController = TextEditingController();

    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            Text("Comments", style: Theme.of(context).textTheme.titleLarge),
            Expanded(
              child: ListView.builder(
                itemCount: _posts[index].comments.length,
                itemBuilder: (context, i) => ListTile(
                  leading: CircleAvatar(
                    backgroundColor: ColorApp.secondryColor,
                    child: Text(
                      _posts[index].comments[i].username[0], // User's initial
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                  title: Text(_posts[index].comments[i].content),
                  subtitle: Text(_posts[index].comments[i].username),
                  trailing: IconButton(
                    icon: Icon(Icons.more_vert),
                    onPressed: () {
                      _showCommentOptions(index, i); // Show options for editing/deleting comment
                    },
                  ),
                ),
              ),
            ),
            // Input to add a new comment
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: commentController,
                      decoration: InputDecoration(
                        hintText: 'Write a comment...',
                        filled: true,
                        fillColor: ColorApp.secondryColor,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.send),
                    onPressed: () {
                      setState(() {
                        _posts[index].comments.add(Comment(
                          username: widget.username,
                          content: commentController.text,
                          isLiked: false,
                        ));
                      });
                      Navigator.pop(context);  // Close the bottom sheet after submitting
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Open rating dialog
  void _openRatingDialog(int index) {
    int? rating = _posts[index].reactions["stars"];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Rate this Post'),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(5, (i) {
            return IconButton(
              icon: Icon(
                i < rating! ? Icons.star : Icons.star_border,
                color: i < rating! ? ColorApp.mainColor : Colors.black,
              ),
              onPressed: () {
                setState(() {
                  rating = i + 1; // Update rating based on selected star
                  _posts[index].reactions["stars"] = rating!;
                });
              },
            );
          }),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);  // Close the dialog after rating
            },
            child: Text('Submit'),
          ),
        ],
      ),
    );
  }

  // Show options for editing or deleting a comment
  void _showCommentOptions(int postIndex, int commentIndex) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Comment Options'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.edit),
                title: Text('Edit'),
                onTap: () {
                  Navigator.pop(context);
                  _editComment(postIndex, commentIndex);  // Edit the comment
                },
              ),
              ListTile(
                leading: Icon(Icons.delete),
                title: Text('Delete'),
                onTap: () {
                  Navigator.pop(context);
                  _deleteComment(postIndex, commentIndex);  // Delete the comment
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // Edit comment
  void _editComment(int postIndex, int commentIndex) {
    TextEditingController controller = TextEditingController();
    controller.text = _posts[postIndex].comments[commentIndex].content;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Edit Comment"),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: 'Edit your comment...'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _posts[postIndex].comments[commentIndex].content = controller.text;
              });
              Navigator.pop(context); // Close the dialog
              Navigator.pop(context); // Close the bottom sheet after editing
            },
            child: Text('Save'),
          ),
        ],
      ),
    );
  }

  // Delete comment
  void _deleteComment(int postIndex, int commentIndex) {
    setState(() {
      _posts[postIndex].comments.removeAt(commentIndex);
    });
    Navigator.pop(context);  // Close the bottom sheet immediately after deleting
  }
}