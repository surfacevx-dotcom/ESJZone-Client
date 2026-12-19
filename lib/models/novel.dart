class NovelComment {
  final String id;
  final String replyParam;
  final String authorName;
  final String authorUid;
  final String avatarUrl;
  final String roleIcon; // 'author', 'translator', 'admin', or ''
  final String floor;
  final String date;
  final String quotedText;
  final String contentHtml;
  final String text;
  final List<String> imageUrls;
  final bool canDelete;
  final bool canReply;
  final String deleteType;

  const NovelComment({
    required this.id,
    this.replyParam = '',
    required this.authorName,
    this.authorUid = '',
    this.avatarUrl = '',
    this.roleIcon = '',
    this.floor = '',
    this.date = '',
    this.quotedText = '',
    this.contentHtml = '',
    this.text = '',
    this.imageUrls = const [],
    this.canDelete = false,
    this.canReply = true,
    this.deleteType = '',
  });

  factory NovelComment.fromJson(Map<String, dynamic> json) => NovelComment(
        id: json['id'] as String? ?? '',
        replyParam: json['replyParam'] as String? ?? '',
        authorName: json['authorName'] as String? ?? '匿名',
        authorUid: json['authorUid'] as String? ?? '',
        avatarUrl: json['avatarUrl'] as String? ?? '',
        roleIcon: json['roleIcon'] as String? ?? '',
        floor: json['floor'] as String? ?? '',
        date: json['date'] as String? ?? '',
        quotedText: json['quotedText'] as String? ?? '',
        contentHtml: json['contentHtml'] as String? ?? '',
        text: json['text'] as String? ?? '',
        imageUrls: (json['imageUrls'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        canDelete: json['canDelete'] as bool? ?? false,
        canReply: json['canReply'] as bool? ?? true,
        deleteType: json['deleteType'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'replyParam': replyParam,
        'authorName': authorName,
        'authorUid': authorUid,
        'avatarUrl': avatarUrl,
        'roleIcon': roleIcon,
        'floor': floor,
        'date': date,
        'quotedText': quotedText,
        'contentHtml': contentHtml,
        'text': text,
        'imageUrls': imageUrls,
        'canDelete': canDelete,
        'canReply': canReply,
        'deleteType': deleteType,
      };
}

class ChapterDetail {
  final String title;
  final String content;
  final List<String> contentImages;
  final String author;
  final String postDate;
  final String wordCount;
  final int likes;
  final String novelId;
  final String forumId;
  final String dataType;
  final String url;
  final String prevChapterUrl;
  final String prevChapterTitle;
  final String nextChapterUrl;
  final String nextChapterTitle;
  final String detailUrl;
  final List<NovelComment> comments;

  const ChapterDetail({
    this.title = '',
    required this.content,
    this.contentImages = const [],
    this.author = '',
    this.postDate = '',
    this.wordCount = '',
    this.likes = 0,
    this.novelId = '',
    this.forumId = '0',
    this.dataType = 'forum',
    this.url = '',
    this.prevChapterUrl = '',
    this.prevChapterTitle = '',
    this.nextChapterUrl = '',
    this.nextChapterTitle = '',
    this.detailUrl = '',
    this.comments = const [],
  });

  factory ChapterDetail.fromJson(Map<String, dynamic> json) => ChapterDetail(
        title: json['title'] as String? ?? '',
        content: json['content'] as String? ?? '',
        contentImages: (json['contentImages'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        author: json['author'] as String? ?? '',
        postDate: json['postDate'] as String? ?? '',
        wordCount: json['wordCount'] as String? ?? '',
        likes: (json['likes'] as num?)?.toInt() ?? 0,
        novelId: json['novelId'] as String? ?? '',
        forumId: json['forumId'] as String? ?? '0',
        dataType: json['dataType'] as String? ?? 'forum',
        url: json['url'] as String? ?? '',
        prevChapterUrl: json['prevChapterUrl'] as String? ?? '',
        prevChapterTitle: json['prevChapterTitle'] as String? ?? '',
        nextChapterUrl: json['nextChapterUrl'] as String? ?? '',
        nextChapterTitle: json['nextChapterTitle'] as String? ?? '',
        detailUrl: json['detailUrl'] as String? ?? '',
        comments: ((json['comments'] as List?) ?? [])
            .map((c) => NovelComment.fromJson(Map<String, dynamic>.from(c as Map)))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'content': content,
        'contentImages': contentImages,
        'author': author,
        'postDate': postDate,
        'wordCount': wordCount,
        'likes': likes,
        'novelId': novelId,
        'forumId': forumId,
        'dataType': dataType,
        'url': url,
        'prevChapterUrl': prevChapterUrl,
        'prevChapterTitle': prevChapterTitle,
        'nextChapterUrl': nextChapterUrl,
        'nextChapterTitle': nextChapterTitle,
        'detailUrl': detailUrl,
        'comments': comments.map((c) => c.toJson()).toList(),
      };
}

class NovelChapter {
  final String title;
  final String content;
  final String volume;
  final String url;

  const NovelChapter({
    required this.title,
    this.content = '',
    this.volume = '正文',
    this.url = '',
  });

  factory NovelChapter.fromJson(Map<String, dynamic> json) => NovelChapter(
        title: json['title'] as String? ?? '未命名章節',
        content: json['content'] as String? ?? '',
        volume: json['volume'] as String? ?? '正文',
        url: json['url'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'content': content,
        'volume': volume,
        'url': url,
      };
}

class Novel {
  final String title;
  final String coverUrl;
  final String url;
  final int views;
  final int likes;
  final bool isAdult;
  final bool isFavorited;
  final String author;
  final String category;
  final String rawUrl;
  final String wordCount;
  final String updateDate;
  final String translator;
  final String originalTitle;
  final List<String> tags;
  final String lastChapter;
  final String description;
  final String descriptionHtml;
  final List<NovelChapter> chapters;
  final List<NovelComment> comments;
  final String forumId;
  final String commentDataType;

  const Novel({
    required this.title,
    required this.coverUrl,
    required this.url,
    required this.views,
    required this.likes,
    required this.isAdult,
    this.isFavorited = false,
    this.author = '',
    this.category = '',
    this.rawUrl = '',
    this.wordCount = '',
    this.updateDate = '',
    this.translator = '',
    this.originalTitle = '',
    this.tags = const [],
    this.lastChapter = '',
    this.description = '',
    this.descriptionHtml = '',
    this.chapters = const [],
    this.comments = const [],
    this.forumId = '0',
    this.commentDataType = 'books',
  });

  factory Novel.fromJson(Map<String, dynamic> json) => Novel(
        title: json['title'] as String? ?? '',
        coverUrl: json['coverUrl'] as String? ?? '',
        url: json['url'] as String? ?? '',
        views: (json['views'] as num?)?.toInt() ?? 0,
        likes: (json['likes'] as num?)?.toInt() ?? 0,
        isAdult: json['isAdult'] as bool? ?? false,
        isFavorited: json['isFavorited'] as bool? ?? false,
        author: json['author'] as String? ?? '',
        category: json['category'] as String? ?? '',
        rawUrl: json['rawUrl'] as String? ?? '',
        wordCount: json['wordCount'] as String? ?? '',
        updateDate: json['updateDate'] as String? ?? '',
        translator: json['translator'] as String? ?? '',
        originalTitle: json['originalTitle'] as String? ?? '',
        tags: (json['tags'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        lastChapter: json['lastChapter'] as String? ?? '',
        description: json['description'] as String? ?? '',
        descriptionHtml: json['descriptionHtml'] as String? ?? '',
        chapters: ((json['chapters'] as List?) ?? [])
            .map((chapter) => NovelChapter.fromJson(Map<String, dynamic>.from(chapter as Map)))
            .toList(),
        comments: ((json['comments'] as List?) ?? [])
            .map((c) => NovelComment.fromJson(Map<String, dynamic>.from(c as Map)))
            .toList(),
        forumId: json['forumId'] as String? ?? '0',
        commentDataType: json['commentDataType'] as String? ?? 'books',
      );

  bool get hasR18Tag =>
      isAdult ||
      title.toUpperCase().contains('R18') ||
      title.contains('18+') ||
      title.contains('18禁') ||
      category.toUpperCase().contains('R18') ||
      tags.any((t) =>
          t.toUpperCase().contains('R18') ||
          t.contains('18+') ||
          t.contains('18禁') ||
          t.contains('成人'));

  bool get hasTsTag =>
      tags.any((t) => t.trim().toUpperCase() == 'TS');

  Map<String, dynamic> toJson() => {
        'title': title,
        'coverUrl': coverUrl,
        'url': url,
        'views': views,
        'likes': likes,
        'isAdult': isAdult,
        'isFavorited': isFavorited,
        'author': author,
        'category': category,
        'rawUrl': rawUrl,
        'wordCount': wordCount,
        'updateDate': updateDate,
        'translator': translator,
        'originalTitle': originalTitle,
        'tags': tags,
        'lastChapter': lastChapter,
        'description': description,
        'descriptionHtml': descriptionHtml,
        'chapters': chapters.map((chapter) => chapter.toJson()).toList(),
        'comments': comments.map((c) => c.toJson()).toList(),
        'forumId': forumId,
        'commentDataType': commentDataType,
      };
}

class CategoryItem {
  final String name;
  final String url;
  final bool isAdult;
  final String description;

  const CategoryItem({
    required this.name,
    required this.url,
    required this.isAdult,
    this.description = '',
  });

  factory CategoryItem.fromJson(Map<String, dynamic> json) => CategoryItem(
        name: json['name'] as String? ?? '分類',
        url: json['url'] as String? ?? '/',
        isAdult: json['isAdult'] as bool? ?? false,
        description: json['description'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'url': url,
        'isAdult': isAdult,
        'description': description,
      };
}

class UserProfile {
  final String name;
  final String oldNick;
  final String avatarUrl;
  final String email;
  final String profileUrl;
  final String uid;
  final String exp;
  final String regDate;
  final String level;
  final String age; // '0': 預設, '1': 已滿 18, '2': 未滿 18
  final String openMsg; // '1': 開啟, '0': 關閉
  final String displayPost; // '1': 是, '0': 否
  final String blacklist;
  final String bio;
  final int replyCount;
  final int messageCount;

  const UserProfile({
    required this.name,
    this.oldNick = '',
    this.avatarUrl = '',
    this.email = '',
    this.profileUrl = '',
    this.uid = '',
    this.exp = '',
    this.regDate = '',
    this.level = '',
    this.age = '0',
    this.openMsg = '1',
    this.displayPost = '1',
    this.blacklist = '',
    this.bio = '',
    this.replyCount = 0,
    this.messageCount = 0,
  });

  factory UserProfile.empty() => const UserProfile(name: '會員');

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        name: json['name'] as String? ?? '會員',
        oldNick: json['oldNick'] as String? ?? '',
        avatarUrl: json['avatarUrl'] as String? ?? '',
        email: json['email'] as String? ?? '',
        profileUrl: json['profileUrl'] as String? ?? '',
        uid: json['uid'] as String? ?? '',
        exp: json['exp'] as String? ?? '',
        regDate: json['regDate'] as String? ?? '',
        level: json['level'] as String? ?? '',
        age: json['age'] as String? ?? '0',
        openMsg: json['openMsg'] as String? ?? '1',
        displayPost: json['displayPost'] as String? ?? '1',
        blacklist: json['blacklist'] as String? ?? '',
        bio: json['bio'] as String? ?? '',
        replyCount: (json['replyCount'] as num?)?.toInt() ?? 0,
        messageCount: (json['messageCount'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'oldNick': oldNick,
        'avatarUrl': avatarUrl,
        'email': email,
        'profileUrl': profileUrl,
        'uid': uid,
        'exp': exp,
        'regDate': regDate,
        'level': level,
        'age': age,
        'openMsg': openMsg,
        'displayPost': displayPost,
        'blacklist': blacklist,
        'bio': bio,
        'replyCount': replyCount,
        'messageCount': messageCount,
      };
}

class UserListItem {
  final String title;
  final String url;
  final String subtitle;
  final String extraInfo;
  final String date;
  final String coverUrl;
  final String modalPath;
  final String modalTarget;
  final String modalId;
  final String sendEndpoint;
  final bool isUnread;
  final String targetName;
  final String targetUid;
  final String chatDataId;
  final bool isSentBySelf;

  const UserListItem({
    required this.title,
    required this.url,
    this.subtitle = '',
    this.extraInfo = '',
    this.date = '',
    this.coverUrl = '',
    this.modalPath = '',
    this.modalTarget = '',
    this.modalId = '',
    this.sendEndpoint = '',
    this.isUnread = false,
    this.targetName = '',
    this.targetUid = '',
    this.chatDataId = '',
    this.isSentBySelf = false,
  });

  bool get hasModalData => modalPath.isNotEmpty && modalId.isNotEmpty;
  bool get isPrivateChat => chatDataId.isNotEmpty;
}

class ChatMessageItem {
  final String authorName;
  final String senderUid;
  final String avatarUrl;
  final String date;
  final String contentHtml;
  final String text;
  final List<String> imageUrls;
  final bool isSelf;
  final bool isRead;

  const ChatMessageItem({
    this.authorName = '',
    this.senderUid = '',
    this.avatarUrl = '',
    this.date = '',
    this.contentHtml = '',
    this.text = '',
    this.imageUrls = const [],
    this.isSelf = false,
    this.isRead = false,
  });

  String get senderName => authorName;
}

class MessageThreadDetail {
  final String title;
  final String code;
  final String id;
  final String room;
  final String uid;
  final String targetName;
  final bool canReply;
  final String sendEndpoint;
  final String rawHtml;
  final List<ChatMessageItem> messages;

  const MessageThreadDetail({
    this.title = '',
    this.code = '',
    this.id = '',
    this.room = '',
    this.uid = '',
    this.targetName = '',
    this.canReply = true,
    this.sendEndpoint = 'mem_msg',
    this.rawHtml = '',
    this.messages = const [],
  });
}

class PaginatedNovels {
  final List<Novel> novels;
  final int currentPage;
  final int totalPages;
  final String? pageHrefTemplate;

  const PaginatedNovels({
    required this.novels,
    this.currentPage = 1,
    this.totalPages = 1,
    this.pageHrefTemplate,
  });

  bool get hasMore => currentPage < totalPages;
}

class ListUrlConfig {
  final bool supportsFilterAndSort;
  final String pageKey; // 'list' 或 'tags'
  final String categoryCode; // '0' 全部, '1' 日輕, '2' 原創, '3' 韓輕
  final String sortCode; // '1'..'8'
  final String tag; // 若 pageKey == 'tags' 時的標籤文字

  const ListUrlConfig({
    required this.supportsFilterAndSort,
    this.pageKey = 'list',
    this.categoryCode = '0',
    this.sortCode = '1',
    this.tag = '',
  });
}
