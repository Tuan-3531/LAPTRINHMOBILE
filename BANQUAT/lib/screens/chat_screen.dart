import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'full_screen_image_viewer.dart';

// Hàm xử lý ảnh trên luồng nền (giữ nguyên)
String _encodeImageInBackground(Uint8List imageBytes) {
  return base64Encode(imageBytes);
}

class ChatScreen extends StatefulWidget {
  // SỬA Ở ĐÂY: Nhận conversationId thay vì chatRoomId
  final String conversationId;
  final String recipientName;

  const ChatScreen({
    super.key,
    required this.conversationId, // ID của cuộc trò chuyện trong support_conversations
    required this.recipientName, required String chatRoomId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _currentUser = FirebaseAuth.instance.currentUser;
  late DatabaseReference _messagesRef;
  late DatabaseReference _conversationRef; // Thêm tham chiếu đến cuộc trò chuyện chính

  @override
  void initState() {
    super.initState();
    // SỬA Ở ĐÂY: Tham chiếu đến đúng nhánh messages trong support_conversations
    _messagesRef = FirebaseDatabase.instance
        .ref('support_conversations/${widget.conversationId}/messages');
    // Tham chiếu đến cuộc trò chuyện để cập nhật timestamp
    _conversationRef = FirebaseDatabase.instance
        .ref('support_conversations/${widget.conversationId}');
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // SỬA Ở ĐÂY: Cập nhật timestamp khi gửi tin nhắn
  void _sendMessage() {
    final messageText = _messageController.text.trim();
    if (messageText.isEmpty || _currentUser == null) return;

    final timestamp = DateTime.now().toIso8601String();
    final newMessageRef = _messagesRef.push();
    newMessageRef.set({
      'type': 'text',
      'text': messageText,
      'senderId': _currentUser!.uid,
      'timestamp': timestamp,
    });

    // Cập nhật timestamp của tin nhắn cuối cùng trong cuộc trò chuyện
    _conversationRef.update({
      'lastMessageTimestamp': timestamp,
      'lastMessage': messageText, // Lưu nội dung tin nhắn cuối (tùy chọn)
    });

    _messageController.clear();
  }

  // SỬA Ở ĐÂY: Cập nhật timestamp khi gửi ảnh
  Future<void> _sendImage() async {
    final picker = ImagePicker();
    final pickedImageFile = await picker.pickImage(
      source: ImageSource.gallery, imageQuality: 50, maxWidth: 800,
    );
    if (pickedImageFile == null || _currentUser == null) return;
    final imageSize = await pickedImageFile.length();
    if (imageSize > 25 * 1024 * 1024) {
      EasyLoading.showError('Kích thước tệp không được vượt quá 25 MB.');
      return;
    }
    EasyLoading.show(status: 'Đang xử lý ảnh...');
    try {
      final imageBytes = await pickedImageFile.readAsBytes();
      final String base64Image = await compute(_encodeImageInBackground, imageBytes);
      final timestamp = DateTime.now().toIso8601String();

      final newMessageRef = _messagesRef.push();
      await newMessageRef.set({
        'type': 'image', 'imageBase64': base64Image,
        'senderId': _currentUser!.uid, 'timestamp': timestamp,
      });

      // Cập nhật timestamp và tin nhắn cuối (là ảnh)
      _conversationRef.update({
        'lastMessageTimestamp': timestamp,
        'lastMessage': '[Hình ảnh]', // Hoặc bạn có thể lưu link ảnh nếu dùng Storage
      });
    } catch (e) {
      EasyLoading.showError('Gửi ảnh thất bại!');
    } finally {
      EasyLoading.dismiss();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Chat với ${widget.recipientName}')),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder(
              stream: _messagesRef.orderByChild('timestamp').onValue,
              builder: (context, snapshot) {
                 if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                 }
                 // Xử lý trường hợp chưa có tin nhắn nào
                 if (!snapshot.hasData || snapshot.data?.snapshot.value == null) {
                    return const Center(child: Text('Bắt đầu cuộc trò chuyện!'));
                 }

                final messagesData = snapshot.data!.snapshot.value as Map<dynamic, dynamic>;
                final List<Map<String, dynamic>> messages = [];
                messagesData.forEach((k, v) => messages.add({
                  'id': k, 'type': v['type'] ?? 'text', 'text': v['text'],
                  'imageBase64': v['imageBase64'], 'senderId': v['senderId'],
                  'timestamp': DateTime.parse(v['timestamp']),
                }));
                messages.sort((a, b) => a['timestamp'].compareTo(b['timestamp']));
                _scrollToBottom();
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(8.0),
                  itemCount: messages.length,
                  itemBuilder: (ctx, i) {
                    final msg = messages[i];
                    final isMe = msg['senderId'] == _currentUser?.uid;
                    Widget msgContent;
                    if (msg['type'] == 'image') {
                      msgContent = GestureDetector(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => FullScreenImageViewer(imageBase64: msg['imageBase64']),
                        )),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(base64Decode(msg['imageBase64']), height: 200, fit: BoxFit.cover),
                        ),
                      );
                    } else {
                      msgContent = Text(msg['text'] ?? '', style: TextStyle(color: isMe ? Colors.white : Colors.black));
                    }
                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        decoration: BoxDecoration(
                          color: isMe ? Theme.of(context).primaryColor : Colors.grey[300],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.7),
                        child: Column(
                          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                            msgContent,
                            const SizedBox(height: 2),
                            Text(DateFormat('kk:mm').format(msg['timestamp']),
                                style: TextStyle(color: isMe ? Colors.white70 : Colors.black54, fontSize: 10)),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(children: [
              IconButton(icon: Icon(Icons.image, color: Theme.of(context).primaryColor), onPressed: _sendImage),
              Expanded(
                child: TextField(
                    controller: _messageController,
                    decoration: const InputDecoration(hintText: 'Nhập tin nhắn...', border: OutlineInputBorder()),
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => _sendMessage()),
              ),
              IconButton(icon: Icon(Icons.send, color: Theme.of(context).primaryColor), onPressed: _sendMessage),
            ]),
          ),
        ],
      ),
    );
  }
}

