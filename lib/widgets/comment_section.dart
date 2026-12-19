import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/novel.dart';
import '../screens/login_screen.dart';
import '../services/esjzone_service.dart';

/// ESJZone 貼吧表情清單 (tb01 ~ tb50)
class _TiebaEmoticon {
  final String code;
  final String desc;
  const _TiebaEmoticon(this.code, this.desc);

  String get imageUrl => '${EsjzoneService.baseUrl}/assets/img/teiba/$code.png';
  String get froalaHtml =>
      '<span class="fr-emoticon fr-deletable fr-emoticon-img" style="background: url(/assets/img/teiba/$code.png);background-repeat: no-repeat;">&nbsp;&nbsp;&nbsp;&nbsp;</span>';
}

const List<_TiebaEmoticon> _tiebaEmoticons = [
  _TiebaEmoticon('tb01', '呵呵'),
  _TiebaEmoticon('tb02', '哈哈'),
  _TiebaEmoticon('tb03', '吐舌'),
  _TiebaEmoticon('tb04', '啊'),
  _TiebaEmoticon('tb05', '酷'),
  _TiebaEmoticon('tb06', '怒'),
  _TiebaEmoticon('tb07', '開心'),
  _TiebaEmoticon('tb08', '汗'),
  _TiebaEmoticon('tb09', '淚'),
  _TiebaEmoticon('tb10', '黑線'),
  _TiebaEmoticon('tb11', '鄙視'),
  _TiebaEmoticon('tb12', '不開心'),
  _TiebaEmoticon('tb13', '真棒'),
  _TiebaEmoticon('tb14', '錢'),
  _TiebaEmoticon('tb15', '疑問'),
  _TiebaEmoticon('tb16', '陰險'),
  _TiebaEmoticon('tb17', '吐'),
  _TiebaEmoticon('tb18', '咦'),
  _TiebaEmoticon('tb19', '委屈'),
  _TiebaEmoticon('tb20', '花心'),
  _TiebaEmoticon('tb21', '呼~'),
  _TiebaEmoticon('tb22', '笑眼'),
  _TiebaEmoticon('tb23', '冷'),
  _TiebaEmoticon('tb24', '太開心'),
  _TiebaEmoticon('tb25', '滑稽'),
  _TiebaEmoticon('tb26', '勉强'),
  _TiebaEmoticon('tb27', '狂汗'),
  _TiebaEmoticon('tb28', '乖'),
  _TiebaEmoticon('tb29', '睡覺'),
  _TiebaEmoticon('tb30', '驚哭'),
  _TiebaEmoticon('tb31', '生氣'),
  _TiebaEmoticon('tb32', '驚訝'),
  _TiebaEmoticon('tb33', '噴'),
  _TiebaEmoticon('tb34', '愛心'),
  _TiebaEmoticon('tb35', '心碎'),
  _TiebaEmoticon('tb36', '玫瑰'),
  _TiebaEmoticon('tb37', '禮物'),
  _TiebaEmoticon('tb38', '彩虹'),
  _TiebaEmoticon('tb39', '星星月亮'),
  _TiebaEmoticon('tb40', '太陽'),
  _TiebaEmoticon('tb41', '錢幣'),
  _TiebaEmoticon('tb42', '燈泡'),
  _TiebaEmoticon('tb43', '茶杯'),
  _TiebaEmoticon('tb44', '蛋糕'),
  _TiebaEmoticon('tb45', '音樂'),
  _TiebaEmoticon('tb46', 'haha'),
  _TiebaEmoticon('tb47', '勝利'),
  _TiebaEmoticon('tb48', '大拇指'),
  _TiebaEmoticon('tb49', '弱'),
  _TiebaEmoticon('tb50', 'OK'),
];

const List<String> _commonEmojis = [
  '😀', '😁', '😂', '🤣', '😃', '😄', '😅', '😆', '😉', '😊',
  '😋', '😎', '😍', '😘', '🥰', '😗', '😙', '😚', '🙂', '🤗',
  '🤩', '🤔', '🤨', '😐', '😑', '😶', '🙄', '😏', '😣', '😥',
  '😮', '🤐', '😯', '😪', '😫', '🥱', '😴', '😌', '😛', '😜',
  '😝', '🤤', '😒', '😓', '😔', '😕', '🙃', '🤑', '😲', '☹️',
  '🙁', '😖', '😞', '😟', '😤', '😢', '😭', '😦', '😧', '😨',
  '😩', '🤯', '😬', '😰', '😱', '🥵', '🥶', '😳', '🤪', '😵',
  '😡', '😠', '🤬', '😷', '🤒', '🤕', '🤢', '🤮', '🤧', '😇',
  '🥳', '🥺', '🤠', '🤡', '🤥', '🤫', '🤭', '🧐', '🤓', '👍',
  '👎', '👏', '🙌', '🙏', '❤️', '💔', '🔥', '✨', '🎉', '💯',
];

/// 小說詳情頁與章節閱讀頁共用的評論區元件
/// 復現原站「你的回應」編輯器（含插入圖片彈出圖床鏈接輸入框、刪除線、插入連結、貼吧表情與 Emoji）與評論列表
class CommentSection extends StatefulWidget {
  final String pageUrl;
  final String dataType; // 'books' 或 'forum'
  final String forumId; // 小說詳情頁為 '0'，章節頁為該話 forum_id
  final List<NovelComment> comments;
  final Future<void> Function()? onRefreshComments;
  final bool shrinkWrap;

  const CommentSection({
    super.key,
    required this.pageUrl,
    required this.dataType,
    required this.forumId,
    required this.comments,
    this.onRefreshComments,
    this.shrinkWrap = true,
  });

  @override
  State<CommentSection> createState() => _CommentSectionState();
}

class _CommentSectionState extends State<CommentSection> {
  static const int _pageSize = 15;
  int _currentPage = 1;
  bool _reverseOrder = false;
  String? _activeReplyCommentId;

  List<NovelComment> get _orderedComments {
    if (_reverseOrder) {
      return widget.comments.reversed.toList();
    }
    return widget.comments;
  }

  int get _totalPages {
    final total = _orderedComments.length;
    if (total == 0) return 1;
    return (total / _pageSize).ceil();
  }

  List<NovelComment> get _currentPageComments {
    final list = _orderedComments;
    if (list.isEmpty) return const [];
    final safePage = _currentPage.clamp(1, _totalPages);
    final start = (safePage - 1) * _pageSize;
    if (start >= list.length) return const [];
    final end = (start + _pageSize).clamp(0, list.length);
    return list.sublist(start, end);
  }

  Future<void> _handleRefresh({bool jumpToLastPage = false}) async {
    if (widget.onRefreshComments == null) return;
    await widget.onRefreshComments!();
    if (!mounted) return;
    setState(() {
      if (jumpToLastPage && !_reverseOrder) {
        _currentPage = _totalPages;
      } else if (jumpToLastPage && _reverseOrder) {
        _currentPage = 1;
      } else {
        _currentPage = _currentPage.clamp(1, _totalPages);
      }
    });
  }

  Future<void> _handleDeleteComment(NovelComment comment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('刪除回應'),
        content: Text('確定要刪除 ${comment.floor.isNotEmpty ? comment.floor : "這則"} 的回應嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('確定刪除'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final result = await EsjzoneService.deleteComment(
      pageUrl: widget.pageUrl,
      commentId: comment.id,
      data: widget.dataType,
      type: comment.deleteType.isNotEmpty ? comment.deleteType : 'reply',
    );

    if (!mounted) return;
    final message = (result['message'] ?? '已刪除回應').toString();
    final success = result['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? Colors.green.shade700 : Theme.of(context).colorScheme.error,
      ),
    );
    if (success) {
      await _handleRefresh();
    }
  }

  Future<void> _handleReportComment(NovelComment comment) async {
    int selectedType = 1;
    final noteController = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text('檢舉回應 ${comment.floor}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('請選擇檢舉原因：', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    InputDecorator(
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: selectedType,
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(value: 1, child: Text('劇透')),
                            DropdownMenuItem(value: 2, child: Text('辱罵、人身攻擊')),
                            DropdownMenuItem(value: 3, child: Text('垃圾廣告、洗版')),
                            DropdownMenuItem(value: 4, child: Text('其他違規內容')),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => selectedType = val);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: '備註說明（選填）',
                        hintText: '補充說明具體違規情況...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('送出檢舉'),
                ),
              ],
            );
          },
        );
      },
    );

    final noteText = noteController.text.trim();
    noteController.dispose();

    if (submitted != true || !mounted) return;

    final result = await EsjzoneService.reportComment(
      pageUrl: widget.pageUrl,
      commentId: comment.id,
      category: '$selectedType',
      memo: noteText,
      data: widget.dataType,
    );

    if (!mounted) return;
    final message = (result['message'] ?? '檢舉已送出').toString();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pageComments = _currentPageComments;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. 原站「你的回應」主編輯器區塊
        _CommentEditor(
          title: '你的回應',
          pageUrl: widget.pageUrl,
          dataType: widget.dataType,
          forumId: widget.forumId,
          onSubmitted: () => _handleRefresh(jumpToLastPage: true),
        ),
        const SizedBox(height: 24),

        // 2. 評論列表標題列與排序/分頁控制
        Row(
          children: [
            Icon(Icons.forum_outlined, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Text(
              '所有回應 (${widget.comments.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _reverseOrder = !_reverseOrder;
                  _currentPage = 1;
                });
              },
              icon: Icon(
                _reverseOrder ? Icons.arrow_upward : Icons.arrow_downward,
                size: 16,
              ),
              label: Text(_reverseOrder ? '最新在前' : '最早在前'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
        const Divider(),

        if (_totalPages > 1) ...[
          _buildPaginationBar(theme),
          const SizedBox(height: 8),
        ],

        // 3. 評論內容列表
        if (pageComments.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
            alignment: Alignment.center,
            child: Column(
              children: [
                Icon(
                  Icons.chat_bubble_outline,
                  size: 40,
                  color: theme.colorScheme.outline,
                ),
                const SizedBox(height: 8),
                Text(
                  '目前尚無回應，快來搶頭香吧！',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: widget.shrinkWrap,
            physics: widget.shrinkWrap
                ? const NeverScrollableScrollPhysics()
                : const AlwaysScrollableScrollPhysics(),
            itemCount: pageComments.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final comment = pageComments[index];
              final isReplying = _activeReplyCommentId == comment.id && comment.id.isNotEmpty;
              return _CommentItemCard(
                comment: comment,
                isReplying: isReplying,
                onToggleReply: () {
                  setState(() {
                    if (isReplying) {
                      _activeReplyCommentId = null;
                    } else {
                      _activeReplyCommentId = comment.id;
                    }
                  });
                },
                onReport: () => _handleReportComment(comment),
                onDelete: comment.canDelete ? () => _handleDeleteComment(comment) : null,
                replyEditorBuilder: isReplying
                    ? (context) => Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: _CommentEditor(
                            title: '回覆 ${comment.floor.isNotEmpty ? comment.floor : comment.authorName}',
                            pageUrl: widget.pageUrl,
                            dataType: widget.dataType,
                            forumId: widget.forumId,
                            replyParam: comment.replyParam.isNotEmpty
                                ? comment.replyParam
                                : comment.id,
                            onCancel: () {
                              setState(() {
                                _activeReplyCommentId = null;
                              });
                            },
                            onSubmitted: () async {
                              setState(() {
                                _activeReplyCommentId = null;
                              });
                              await _handleRefresh(jumpToLastPage: true);
                            },
                          ),
                        )
                    : null,
              );
            },
          ),

        if (_totalPages > 1) ...[
          const SizedBox(height: 12),
          _buildPaginationBar(theme),
        ],
      ],
    );
  }

  Widget _buildPaginationBar(ThemeData theme) {
    final safePage = _currentPage.clamp(1, _totalPages);
    final pages = <int>[];
    final start = (safePage - 2).clamp(1, _totalPages);
    final end = (safePage + 2).clamp(1, _totalPages);
    if (start > 1) pages.add(1);
    for (int i = start; i <= end; i++) {
      if (!pages.contains(i)) pages.add(i);
    }
    if (end < _totalPages && !pages.contains(_totalPages)) {
      pages.add(_totalPages);
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          IconButton(
            tooltip: '上一頁',
            visualDensity: VisualDensity.compact,
            onPressed: safePage > 1
                ? () => setState(() => _currentPage = safePage - 1)
                : null,
            icon: const Icon(Icons.chevron_left),
          ),
          for (int i = 0; i < pages.length; i++) ...[
            if (i > 0 && pages[i] - pages[i - 1] > 1)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text('...'),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: pages[i] == safePage
                  ? FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(36, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () {},
                      child: Text('${pages[i]}'),
                    )
                  : OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(36, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => setState(() => _currentPage = pages[i]),
                      child: Text('${pages[i]}'),
                    ),
            ),
          ],
          IconButton(
            tooltip: '下一頁',
            visualDensity: VisualDensity.compact,
            onPressed: safePage < _totalPages
                ? () => setState(() => _currentPage = safePage + 1)
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
          const SizedBox(width: 8),
          Text(
            '第 $safePage / $_totalPages 頁',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 復現原站「你的回應」(`#commentEditor` / `#replyEditor`) 的評論編輯器
/// 支援：
/// 1. 刪除線 (`strikeThrough`)
/// 2. 插入連結 (`insertLink`)
/// 3. 插入圖片 (`insertImage`) — 點擊後彈出文本框要求用戶輸入圖床鏈接
/// 4. 表情符號 (`emoticons`) — 含原站 50 款貼吧表情與 Emoji
class _CommentEditor extends StatefulWidget {
  final String title;
  final String pageUrl;
  final String dataType;
  final String forumId;
  final String? replyParam;
  final VoidCallback? onCancel;
  final Future<void> Function()? onSubmitted;

  const _CommentEditor({
    required this.title,
    required this.pageUrl,
    required this.dataType,
    required this.forumId,
    this.replyParam,
    this.onCancel,
    this.onSubmitted,
  });

  @override
  State<_CommentEditor> createState() => _CommentEditorState();
}

class _CommentEditorState extends State<_CommentEditor> {
  final TextEditingController _textController = TextEditingController();
  final List<String> _attachedImageUrls = [];
  bool _showEmoticonPicker = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  /// 在游標位置插入文字或包裹選取文字
  void _insertAtCursor(String textToInsert) {
    final value = _textController.value;
    final selection = value.selection;
    if (selection.isValid) {
      final newText = value.text.replaceRange(
        selection.start,
        selection.end,
        textToInsert,
      );
      _textController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: selection.start + textToInsert.length,
        ),
      );
    } else {
      final newText = '${value.text}$textToInsert';
      _textController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newText.length),
      );
    }
  }

  /// 1. 刪除線功能 (`strikeThrough`)
  void _handleStrikeThrough() {
    final value = _textController.value;
    final selection = value.selection;
    if (selection.isValid && !selection.isCollapsed) {
      final selectedText = value.text.substring(selection.start, selection.end);
      final replacement = '<s>$selectedText</s>';
      final newText = value.text.replaceRange(
        selection.start,
        selection.end,
        replacement,
      );
      _textController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: selection.start + replacement.length,
        ),
      );
    } else {
      const template = '<s>刪除線文字</s>';
      final startOffset = selection.isValid ? selection.start : value.text.length;
      _insertAtCursor(template);
      _textController.selection = TextSelection(
        baseOffset: startOffset + 3,
        extentOffset: startOffset + 8,
      );
    }
  }

  /// 2. 插入連結功能 (`insertLink`)
  Future<void> _handleInsertLink() async {
    String initialText = '';
    final selection = _textController.selection;
    if (selection.isValid && !selection.isCollapsed) {
      initialText = _textController.text.substring(selection.start, selection.end);
    }

    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => _InsertLinkDialog(initialText: initialText),
    );

    if (result == null || !mounted) return;
    final url = result['url'] ?? '';
    final label = result['label'] ?? url;
    if (url.isEmpty || url == 'https://') return;

    _insertAtCursor('<a href="$url" target="_blank">$label</a>');
  }

  /// 3. 插入圖片功能 (`insertImage`) — 點擊後彈出文本框要求用戶加入圖床鏈接
  Future<void> _handleInsertImage() async {
    final insertedUrl = await showDialog<String>(
      context: context,
      builder: (ctx) => const _InsertImageDialog(),
    );

    if (insertedUrl == null || insertedUrl.isEmpty || !mounted) return;
    final normalizedUrl = insertedUrl.startsWith('//') ? 'https:$insertedUrl' : insertedUrl;

    setState(() {
      if (!_attachedImageUrls.contains(normalizedUrl)) {
        _attachedImageUrls.add(normalizedUrl);
      }
    });
  }

  /// 將編輯器文字、貼吧表情代碼 `[tbXX]` 與插入的圖床圖片組裝為原站 Froala Editor 格式的 HTML
  String _buildFroalaHtmlContent() {
    final raw = _textController.text.trim();

    // 將換行轉為 <br>
    String html = raw.replaceAll('\r\n', '\n').replaceAll('\n', '<br>');

    // 將 [tb01] ~ [tb50] 轉換為原站 Froala 貼吧表情 HTML
    for (final emo in _tiebaEmoticons) {
      html = html.replaceAll('[${emo.code}]', emo.froalaHtml);
    }

    // 附加已透過「插入圖片」加入的圖床鏈接（與原站 Froala 插入圖片結構一致：<img src="..." class="fr-fic fr-dib">）
    for (final imgUrl in _attachedImageUrls) {
      final safeUrl = imgUrl.replaceAll('"', '&quot;');
      final imgTag = '<img src="$safeUrl" class="fr-fic fr-dib">';
      if (!html.contains(safeUrl)) {
        if (html.isNotEmpty) {
          html = '$html<br>$imgTag';
        } else {
          html = imgTag;
        }
      }
    }

    return html.trim();
  }

  Future<void> _handleSubmit() async {
    final contentHtml = _buildFroalaHtmlContent();
    if (contentHtml.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請輸入回應內容或插入圖片')),
      );
      return;
    }

    final isLoggedIn = await EsjzoneService.isLoggedIn();
    if (!isLoggedIn) {
      if (!mounted) return;
      final goLogin = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('需要登入會員'),
          content: const Text('ESJZone 發表回應需要會員帳號。請問是否現在前往登入？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('稍後再說'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('前往登入'),
            ),
          ],
        ),
      );
      if (goLogin == true && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      }
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final result = await EsjzoneService.postComment(
        pageUrl: widget.pageUrl,
        contentHtml: contentHtml,
        data: widget.dataType,
        forumId: widget.forumId,
        replyTo: widget.replyParam,
      );

      if (!mounted) return;
      final message = (result['message'] ?? '回應已送出！').toString();
      final success = result['success'] == true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: success ? Colors.green.shade700 : Theme.of(context).colorScheme.error,
        ),
      );

      if (success) {
        _textController.clear();
        setState(() {
          _attachedImageUrls.clear();
          _showEmoticonPicker = false;
        });
        if (widget.onSubmitted != null) {
          await widget.onSubmitted!();
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 標題列（如「你的回應」或「回覆 #3」）
          Row(
            children: [
              Icon(Icons.edit_note, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Text(
                widget.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              if (widget.onCancel != null)
                IconButton(
                  tooltip: '取消回覆',
                  visualDensity: VisualDensity.compact,
                  onPressed: widget.onCancel,
                  icon: const Icon(Icons.close, size: 18),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // 原站「你的回應」工具列：刪除線、插入連結、插入圖片（彈出圖床鏈接輸入框）、表情符號
          Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _ToolbarButton(
                  icon: Icons.format_strikethrough,
                  label: '刪除線',
                  tooltip: '刪除線 (<s>...</s>)',
                  onTap: _handleStrikeThrough,
                ),
                _ToolbarButton(
                  icon: Icons.link,
                  label: '插入連結',
                  tooltip: '插入超連結',
                  onTap: _handleInsertLink,
                ),
                _ToolbarButton(
                  icon: Icons.image_outlined,
                  label: '插入圖片',
                  tooltip: '插入圖片（輸入圖床鏈接）',
                  highlight: true,
                  onTap: _handleInsertImage,
                ),
                _ToolbarButton(
                  icon: Icons.emoji_emotions_outlined,
                  label: '表情符號',
                  tooltip: '貼吧表情 / Emoji',
                  isActive: _showEmoticonPicker,
                  onTap: () {
                    setState(() {
                      _showEmoticonPicker = !_showEmoticonPicker;
                    });
                  },
                ),
              ],
            ),
          ),

          // 表情符號選擇面板（貼吧表情 tb01~tb50 + Emoji）
          if (_showEmoticonPicker)
            Container(
              height: 210,
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border.symmetric(
                  vertical: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
              ),
              child: DefaultTabController(
                length: 2,
                child: Column(
                  children: [
                    const TabBar(
                      labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      tabs: [
                        Tab(height: 34, text: '貼吧表情'),
                        Tab(height: 34, text: 'Emoji'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          // 貼吧表情 (tb01 ~ tb50)
                          GridView.builder(
                            padding: const EdgeInsets.all(8),
                            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 44,
                              mainAxisSpacing: 6,
                              crossAxisSpacing: 6,
                            ),
                            itemCount: _tiebaEmoticons.length,
                            itemBuilder: (context, idx) {
                              final emo = _tiebaEmoticons[idx];
                              return Tooltip(
                                message: emo.desc,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () => _insertAtCursor('[${emo.code}]'),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Image.network(
                                      emo.imageUrl,
                                      width: 28,
                                      height: 28,
                                      errorBuilder: (context, error, stackTrace) => Center(
                                        child: Text(
                                          emo.desc,
                                          style: const TextStyle(fontSize: 10),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          // Emoji
                          GridView.builder(
                            padding: const EdgeInsets.all(8),
                            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 40,
                              mainAxisSpacing: 4,
                              crossAxisSpacing: 4,
                            ),
                            itemCount: _commonEmojis.length,
                            itemBuilder: (context, idx) {
                              final emoji = _commonEmojis[idx];
                              return InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: () => _insertAtCursor(emoji),
                                child: Center(
                                  child: Text(
                                    emoji,
                                    style: const TextStyle(fontSize: 20),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 多行回應文字輸入框
          TextField(
            controller: _textController,
            minLines: 3,
            maxLines: 8,
            decoration: InputDecoration(
              hintText: '撰寫你的回應...（可點擊上方「插入圖片」加入圖床鏈接）',
              hintStyle: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurfaceVariant.withAlpha(180),
              ),
              filled: true,
              fillColor: theme.colorScheme.surface,
              contentPadding: const EdgeInsets.all(12),
              border: OutlineInputBorder(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
                borderSide: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
                borderSide: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
          ),

          // 已插入的圖床圖片預覽列表
          if (_attachedImageUrls.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '已插入圖片 (${_attachedImageUrls.length})：',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 90,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _attachedImageUrls.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final imgUrl = _attachedImageUrls[index];
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 90,
                          height: 90,
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: Image.network(
                            imgUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Padding(
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.broken_image_outlined, size: 22),
                                  const SizedBox(height: 2),
                                  Text(
                                    imgUrl,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 9),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _attachedImageUrls.removeAt(index);
                            });
                          },
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(3),
                            child: const Icon(
                              Icons.close,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],

          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (widget.onCancel != null) ...[
                TextButton(
                  onPressed: _isSubmitting ? null : widget.onCancel,
                  child: const Text('取消'),
                ),
                const SizedBox(width: 8),
              ],
              FilledButton.icon(
                onPressed: _isSubmitting ? null : _handleSubmit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send, size: 16),
                label: Text(_isSubmitting ? '傳送中...' : '送出回應'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback onTap;
  final bool isActive;
  final bool highlight;

  const _ToolbarButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onTap,
    this.isActive = false,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color fgColor = isActive || highlight
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: isActive
            ? theme.colorScheme.primaryContainer
            : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17, color: fgColor),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isActive || highlight ? FontWeight.w600 : FontWeight.normal,
                    color: fgColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 單則評論卡片元件
class _CommentItemCard extends StatelessWidget {
  final NovelComment comment;
  final bool isReplying;
  final VoidCallback onToggleReply;
  final VoidCallback onReport;
  final VoidCallback? onDelete;
  final WidgetBuilder? replyEditorBuilder;

  const _CommentItemCard({
    required this.comment,
    required this.isReplying,
    required this.onToggleReply,
    required this.onReport,
    this.onDelete,
    this.replyEditorBuilder,
  });

  Widget? _buildRoleBadge(BuildContext context) {
    final theme = Theme.of(context);
    String label = '';
    IconData? icon;
    Color bgColor = theme.colorScheme.secondaryContainer;
    Color fgColor = theme.colorScheme.onSecondaryContainer;

    if (comment.roleIcon == 'author') {
      label = '作者';
      icon = Icons.edit_outlined;
      bgColor = theme.colorScheme.primaryContainer;
      fgColor = theme.colorScheme.onPrimaryContainer;
    } else if (comment.roleIcon == 'translator') {
      label = '譯者';
      icon = Icons.translate;
      bgColor = theme.colorScheme.tertiaryContainer;
      fgColor = theme.colorScheme.onTertiaryContainer;
    } else if (comment.roleIcon == 'admin') {
      label = '管理員';
      icon = Icons.verified_user_outlined;
      bgColor = theme.colorScheme.errorContainer;
      fgColor = theme.colorScheme.onErrorContainer;
    } else {
      return null;
    }

    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: fgColor),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }

  /// 解析含有 `[tb01]` 貼吧表情標記、刪除線 `<s>...</s>` 或超連結的評論文字
  Widget _buildRichCommentText(BuildContext context, String rawText) {
    final theme = Theme.of(context);
    if (rawText.isEmpty) return const SizedBox.shrink();

    final spans = <InlineSpan>[];
    final tokenRegex = RegExp(
      r'\[(tb\d{2})\]|<s>(.*?)</s>|<a\s+[^>]*href=["\x27]([^"\x27]+)["\x27][^>]*>(.*?)</a>',
      caseSensitive: false,
      dotAll: true,
    );

    int lastEnd = 0;
    for (final match in tokenRegex.allMatches(rawText)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: rawText.substring(lastEnd, match.start)));
      }

      final tbCode = match.group(1);
      final strikeText = match.group(2);
      final linkHref = match.group(3);
      final linkLabel = match.group(4);

      if (tbCode != null) {
        final emoUrl = '${EsjzoneService.baseUrl}/assets/img/teiba/${tbCode.toLowerCase()}.png';
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Image.network(
                emoUrl,
                width: 24,
                height: 24,
                errorBuilder: (context, error, stackTrace) => Text('[$tbCode]'),
              ),
            ),
          ),
        );
      } else if (strikeText != null) {
        spans.add(
          TextSpan(
            text: strikeText,
            style: TextStyle(
              decoration: TextDecoration.lineThrough,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        );
      } else if (linkHref != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: InkWell(
              onTap: () async {
                final uri = Uri.tryParse(linkHref);
                if (uri != null) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              child: Text(
                linkLabel ?? linkHref,
                style: TextStyle(
                  color: theme.colorScheme.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        );
      }

      lastEnd = match.end;
    }

    if (lastEnd < rawText.length) {
      spans.add(TextSpan(text: rawText.substring(lastEnd)));
    }

    return SelectableText.rich(
      TextSpan(
        style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
        children: spans,
      ),
    );
  }

  void _showFullScreenImage(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black87,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 5.0,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Center(
                    child: Text(
                      '圖片載入失敗',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: IconButton.filledTonal(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roleBadge = _buildRoleBadge(context);

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant.withAlpha(150)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. 評論頂部資訊：頭像、名稱、身分徽章、樓層與時間
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  backgroundImage: comment.avatarUrl.isNotEmpty
                      ? NetworkImage(comment.avatarUrl)
                      : null,
                  child: comment.avatarUrl.isEmpty
                      ? Text(
                          comment.authorName.isNotEmpty
                              ? comment.authorName.substring(0, 1)
                              : '讀',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              comment.authorName,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ?roleBadge,
                        ],
                      ),
                      if (comment.date.isNotEmpty)
                        Text(
                          comment.date,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                if (comment.floor.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      comment.floor,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 10),

            // 2. 引用回覆區塊 (blockquote)
            if (comment.quotedText.isNotEmpty) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withAlpha(128),
                  borderRadius: BorderRadius.circular(8),
                  border: Border(
                    left: BorderSide(
                      color: theme.colorScheme.primary,
                      width: 3,
                    ),
                  ),
                ),
                child: Text(
                  comment.quotedText,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ),
            ],

            // 3. 評論正文（含貼吧表情、刪除線、連結）
            if (comment.text.isNotEmpty)
              _buildRichCommentText(context, comment.text),

            // 4. 評論內插入的圖片（圖床圖片）
            if (comment.imageUrls.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: comment.imageUrls.map((imgUrl) {
                  return GestureDetector(
                    onTap: () => _showFullScreenImage(context, imgUrl),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 280,
                          maxHeight: 260,
                        ),
                        child: Image.network(
                          imgUrl,
                          fit: BoxFit.contain,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return Container(
                              width: 160,
                              height: 120,
                              color: theme.colorScheme.surfaceContainerHighest,
                              alignment: Alignment.center,
                              child: const CircularProgressIndicator(strokeWidth: 2),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) => Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.broken_image_outlined, size: 18),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    imgUrl,
                                    style: const TextStyle(fontSize: 11),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 8),

            // 5. 底部操作列：刪除、檢舉、回覆
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onDelete != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: theme.colorScheme.error,
                    ),
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('刪除', style: TextStyle(fontSize: 12)),
                  ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: theme.colorScheme.onSurfaceVariant,
                  ),
                  onPressed: onReport,
                  icon: const Icon(Icons.flag_outlined, size: 16),
                  label: const Text('檢舉', style: TextStyle(fontSize: 12)),
                ),
                if (comment.canReply)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: isReplying
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    onPressed: onToggleReply,
                    icon: Icon(
                      isReplying ? Icons.reply : Icons.reply_outlined,
                      size: 16,
                    ),
                    label: Text(
                      isReplying ? '收起回覆' : '回覆',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),

            // 6. 內嵌回覆編輯器 (#replyEditor)
            if (replyEditorBuilder != null) replyEditorBuilder!(context),
          ],
        ),
      ),
    );
  }
}

class _InsertLinkDialog extends StatefulWidget {
  final String initialText;
  const _InsertLinkDialog({required this.initialText});

  @override
  State<_InsertLinkDialog> createState() => _InsertLinkDialogState();
}

class _InsertLinkDialogState extends State<_InsertLinkDialog> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _textCtrl;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: 'https://');
    _textCtrl = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.link, size: 22),
          SizedBox(width: 8),
          Text('插入連結'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _urlCtrl,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: '連結網址 (URL)',
              hintText: 'https://example.com',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _textCtrl,
            decoration: const InputDecoration(
              labelText: '顯示文字（選填）',
              hintText: '留空則直接顯示網址',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            final url = _urlCtrl.text.trim();
            final label = _textCtrl.text.trim();
            Navigator.of(context).pop({
              'url': url,
              'label': label.isEmpty ? url : label,
            });
          },
          child: const Text('插入'),
        ),
      ],
    );
  }
}

class _InsertImageDialog extends StatefulWidget {
  const _InsertImageDialog();

  @override
  State<_InsertImageDialog> createState() => _InsertImageDialogState();
}

class _InsertImageDialogState extends State<_InsertImageDialog> {
  late final TextEditingController _imageUrlCtrl;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _imageUrlCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _imageUrlCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _imageUrlCtrl.text.trim();
    if (trimmed.isEmpty ||
        (!trimmed.startsWith('http://') &&
            !trimmed.startsWith('https://') &&
            !trimmed.startsWith('//'))) {
      setState(() {
        _errorText = '請輸入有效的 http:// 或 https:// 圖床鏈接';
      });
      return;
    }
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.image_outlined, size: 22),
          SizedBox(width: 8),
          Text('插入圖片 (圖床鏈接)'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '請輸入圖片的圖床直連網址（支援 https:// 或 http:// 開頭的圖片鏈接）：',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _imageUrlCtrl,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: '圖床圖片鏈接 (URL)',
              hintText: 'https://i.imgur.com/example.jpg',
              prefixIcon: const Icon(Icons.add_photo_alternate_outlined),
              border: const OutlineInputBorder(),
              errorText: _errorText,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton.icon(
          icon: const Icon(Icons.check, size: 18),
          label: const Text('插入圖片'),
          onPressed: _submit,
        ),
      ],
    );
  }
}
