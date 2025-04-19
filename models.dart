class Post {
   String username;
  String content;
   List<Comment> comments;
   Map<String, int> reactions;

  Post({
    required this.username,
    required this.content,
    required this.comments,
    required this.reactions,
  });
}

class Comment {
  final String username;
   String content;
  bool isLiked;  // Track whether the comment is liked

  Comment({
    required this.username,
    required this.content,
    this.isLiked = false,  // Default is not liked
  });
}
