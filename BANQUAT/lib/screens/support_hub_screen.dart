import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'chat_screen.dart'; // Import màn hình chat
import 'package:flutter_easyloading/flutter_easyloading.dart';

// Enum cho các trạng thái lọc
enum SupportFilter { all, waiting, mine }

class SupportHubScreen extends StatefulWidget {
  final bool isAdmin;
  const SupportHubScreen({super.key, required this.isAdmin});

  @override
  State<SupportHubScreen> createState() => _SupportHubScreenState();
}

class _SupportHubScreenState extends State<SupportHubScreen> {
  final _currentUser = FirebaseAuth.instance.currentUser;
  final DatabaseReference _conversationsRef =
      FirebaseDatabase.instance.ref('support_conversations');
  final DatabaseReference _usersRef = FirebaseDatabase.instance.ref('users');

  // Trạng thái lọc hiện tại
  SupportFilter _selectedFilter = SupportFilter.all;

  String _createChatRoomId(String uid1, String uid2) {
    if (uid1.compareTo(uid2) > 0) return '$uid1-$uid2';
    return '$uid2-$uid1';
  }

  // MARK: - User View
  Widget _buildUserView(BuildContext context) {
     if (_currentUser == null) {
      return const Center(child: Text('Vui lòng đăng nhập để bắt đầu chat.'));
    }

    return StreamBuilder(
      stream: _conversationsRef
          .orderByChild('userId')
          .equalTo(_currentUser!.uid)
          .onValue,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        DataSnapshot? dataSnapshot = snapshot.data?.snapshot;
        Map<dynamic, dynamic>? conversationsData = dataSnapshot?.value as Map?;
        String? activeConversationId;
        String? recipientName = 'Admin';
        String? recipientUid;
        bool conversationClosed = false;

        if (conversationsData != null) {
          conversationsData.forEach((key, value) {
             if (value is Map) {
                final status = value['status'];
                if (status == 'waiting' || status == 'assigned') {
                  activeConversationId = key;
                  recipientName = value['assignedAdminName'] ?? 'Admin';
                  recipientUid = value['assignedAdminId'];
                  return;
                } else if (status == 'closed') {
                   conversationClosed = true;
                }
             }
          });
        }

        if (activeConversationId != null && recipientUid != null) { // Thêm kiểm tra recipientUid
          final chatRoomId = _createChatRoomId(_currentUser!.uid, recipientUid!);
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Bạn có một cuộc trò chuyện đang hoạt động.'),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  icon: const Icon(Icons.chat),
                  label: Text('Tiếp tục chat với $recipientName'),
                  onPressed: () {
                     Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (ctx) => ChatScreen(
                          conversationId: activeConversationId!,
                          recipientName: recipientName ?? 'Admin', chatRoomId: '',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        } else if (activeConversationId != null && recipientUid == null && recipientName != null) {
          // Trường hợp đang chờ admin nhận
           return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Yêu cầu hỗ trợ của bạn đang chờ xử lý.'),
                const SizedBox(height: 10),
                const CircularProgressIndicator(),
                 const SizedBox(height: 10),
                 Text('Vui lòng chờ $recipientName phản hồi.'),
              ],
            ),
          );

        }
        else {
          return Center(
            child: Column(
               mainAxisAlignment: MainAxisAlignment.center,
               children: [
                  if (conversationClosed)
                     const Padding(
                       padding: EdgeInsets.all(16.0),
                       child: Text('Cuộc trò chuyện trước đó đã đóng do không hoạt động.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                     ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.support_agent),
                    label: const Text('Bắt đầu chat với Admin'),
                    onPressed: () => _startNewConversation(context),
                  ),
               ]
            )
          );
        }
      },
    );
  }

  void _startNewConversation(BuildContext context) async {
     final messageController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bắt đầu cuộc trò chuyện'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: messageController,
            decoration: const InputDecoration(labelText: 'Nhập tin nhắn đầu tiên của bạn'),
            validator: (value) => (value == null || value.trim().isEmpty) ? 'Vui lòng nhập tin nhắn.' : null,
            maxLines: 3,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(messageController.text.trim());
              }
            },
            child: const Text('Gửi'),
          ),
        ],
      ),
    );

    if (result != null && _currentUser != null) {
       final newConversationRef = _conversationsRef.push();
       final conversationId = newConversationRef.key;
       final timestamp = DateTime.now();
       final messageRef = newConversationRef.child('messages').push();
       await messageRef.set({
         'type': 'text', 'text': result,
         'senderId': _currentUser!.uid, 'timestamp': timestamp.toIso8601String(),
       });
       await newConversationRef.set({
         'userId': _currentUser!.uid,
         'userName': _currentUser!.email?.split('@')[0] ?? 'Người dùng',
         'firstMessage': result,
         'timestamp': timestamp.toIso8601String(),
         'lastMessageTimestamp': timestamp.toIso8601String(),
         'status': 'waiting',
       });
       ScaffoldMessenger.of(context).showSnackBar(
         const SnackBar(content: Text('Yêu cầu hỗ trợ đã được gửi. Vui lòng chờ admin phản hồi.'))
       );
    }
  }

  // MARK: - Admin View
  Widget _buildAdminView(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
          color: Colors.grey[200],
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              FilterChip(
                label: const Text('Tất cả'),
                selected: _selectedFilter == SupportFilter.all,
                onSelected: (_) => setState(() => _selectedFilter = SupportFilter.all),
              ),
              FilterChip(
                label: const Text('Đang chờ'),
                selected: _selectedFilter == SupportFilter.waiting,
                onSelected: (_) => setState(() => _selectedFilter = SupportFilter.waiting),
              ),
              FilterChip(
                label: const Text('Của tôi'),
                selected: _selectedFilter == SupportFilter.mine,
                onSelected: (_) => setState(() => _selectedFilter = SupportFilter.mine),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder(
            stream: _conversationsRef.orderByChild('timestamp').onValue,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
                return const Center(child: Text('Chưa có yêu cầu hỗ trợ nào.'));
              }

              final conversationsData = snapshot.data!.snapshot.value as Map<dynamic, dynamic>;
              final List<Map<String, dynamic>> filteredChats = [];
              final now = DateTime.now();

              conversationsData.forEach((key, value) {
                final conversation = Map<String, dynamic>.from(value as Map);
                conversation['id'] = key;

                final status = conversation['status'];
                final assignedAdminId = conversation['assignedAdminId'];
                final lastTimestampStr = conversation['lastMessageTimestamp'];
                final lastTimestamp = lastTimestampStr != null ? DateTime.parse(lastTimestampStr) : DateTime.now();

                 if (status == 'assigned' && now.difference(lastTimestamp).inHours >= 24) {
                     _closeConversation(key);
                     return;
                 }

                bool shouldShow = false;
                switch (_selectedFilter) {
                  case SupportFilter.all:
                    if (status == 'waiting' || (status == 'assigned' && assignedAdminId == _currentUser?.uid)) {
                       shouldShow = true;
                    }
                    break;
                  case SupportFilter.waiting:
                    if (status == 'waiting') shouldShow = true;
                    break;
                  case SupportFilter.mine:
                    if (status == 'assigned' && assignedAdminId == _currentUser?.uid) {
                      shouldShow = true;
                    }
                    break;
                }
                if(shouldShow) {
                   filteredChats.add(conversation);
                }
              });

              filteredChats.sort((a,b) => DateTime.parse(b['timestamp']).compareTo(DateTime.parse(a['timestamp'])));

              if (filteredChats.isEmpty) {
                String emptyMessage = 'Không có yêu cầu nào.';
                if (_selectedFilter == SupportFilter.waiting) emptyMessage = 'Không có yêu cầu nào đang chờ.';
                if (_selectedFilter == SupportFilter.mine) emptyMessage = 'Bạn chưa nhận cuộc trò chuyện nào.';
                return Center(child: Text(emptyMessage));
              }

              return ListView.builder(
                padding: const EdgeInsets.all(8.0),
                itemCount: filteredChats.length,
                itemBuilder: (ctx, index) => _buildConversationTile(context, filteredChats[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildConversationTile(BuildContext context, Map<String, dynamic> chat) {
     final userName = chat['userName'] ?? 'Người dùng';
     final lastMessage = chat['lastMessage'] ?? chat['firstMessage'] ?? '...';
     final timestamp = DateTime.parse(chat['timestamp']);
     final status = chat['status'];
     bool isWaiting = status == 'waiting';

      return Card(
        margin: const EdgeInsets.symmetric(vertical: 5),
        child: ListTile(
          leading: Icon(isWaiting ? Icons.hourglass_top : Icons.chat_bubble, color: isWaiting? Colors.orange : Colors.blue),
          title: Text(userName),
          subtitle: Text(lastMessage, maxLines: 1, overflow: TextOverflow.ellipsis),
           trailing: isWaiting
              ? ElevatedButton(
                  child: const Text('Nhận'),
                  onPressed: () => _claimConversation(context, chat['id'], chat['userId']),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(DateFormat('kk:mm').format(timestamp)),
                    IconButton(
                      icon: const Icon(Icons.forward, size: 20),
                      tooltip: 'Chuyển tiếp',
                      onPressed: () => _showTransferDialog(context, chat['id']),
                    ),
                  ],
              ),
          onTap: () {
              // SỬA Ở ĐÂY: Dùng conversationId thay vì tạo chatRoomId mới
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (ctx) => ChatScreen(
                    conversationId: chat['id'], // Dùng ID cuộc trò chuyện
                    recipientName: userName, chatRoomId: '',
                  ),
                ),
              );
          },
        ),
      );
  }

  void _claimConversation(BuildContext context, String conversationId, String userId) async {
     if (_currentUser == null) return;
    EasyLoading.show(status: 'Đang nhận...');
    try {
      final timestamp = DateTime.now().toIso8601String();
      await _conversationsRef.child(conversationId).update({
        'status': 'assigned',
        'assignedAdminId': _currentUser!.uid,
        'assignedAdminName': _currentUser!.email?.split('@')[0] ?? 'Admin',
        'lastMessageTimestamp': timestamp,
      });
      EasyLoading.dismiss();

      final userName = (await FirebaseDatabase.instance.ref('users/$userId/email').get()).value?.toString().split('@')[0] ?? 'Người dùng';
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (ctx) => ChatScreen(
            conversationId: conversationId,
            recipientName: userName, chatRoomId: '',
          ),
        ),
      );

    } catch (e) {
      EasyLoading.dismiss();
      EasyLoading.showError('Nhận thất bại: ${e.toString()}');
    }
  }

  Future<void> _showTransferDialog(BuildContext context, String conversationId) async {
    // SỬA Ở ĐÂY: Lấy danh sách admin dựa trên email thay vì role
    const adminEmails = [
      'admin1@gmail.com',
      'admin2@gmail.com',
      'admin3@gmail.com',
    ];
    final allUsersSnapshot = await _usersRef.get();
    if (!allUsersSnapshot.exists) {
        EasyLoading.showInfo('Không tìm thấy người dùng nào.');
        return;
    }
    final allUsers = allUsersSnapshot.value as Map<dynamic, dynamic>;
    final List<MapEntry> otherAdmins = allUsers.entries
        .where((entry) =>
            entry.key != _currentUser?.uid && // Loại bỏ chính mình
            entry.value is Map &&
            adminEmails.contains(entry.value['email'])) // Lọc theo email
        .map((entry) => MapEntry(entry.key, entry.value))
        .toList();

     if (otherAdmins.isEmpty) {
        EasyLoading.showInfo('Không có admin nào khác để chuyển tiếp.');
        return;
     }

    String? selectedAdminId;
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('Chuyển tiếp cuộc trò chuyện'),
              content: DropdownButtonFormField<String>(
                hint: const Text('Chọn admin để chuyển'),
                value: selectedAdminId,
                items: otherAdmins.map((adminEntry) {
                   final adminData = adminEntry.value as Map;
                   final adminName = adminData['email']?.split('@')[0] ?? 'Admin ẩn danh';
                   return DropdownMenuItem<String>(
                        value: adminEntry.key,
                        child: Text(adminName),
                   );
                }).toList(),
                onChanged: (value) {
                   selectedAdminId = value;
                },
                validator: (v) => v == null ? 'Vui lòng chọn admin.' : null,
              ),
              actions: [
                TextButton(child: const Text('Hủy'), onPressed: () => Navigator.of(ctx).pop()),
                ElevatedButton(
                  child: const Text('Chuyển'),
                  onPressed: () {
                     if (selectedAdminId != null) {
                         _transferConversation(conversationId, selectedAdminId!);
                         Navigator.of(ctx).pop();
                     }
                  },
                ),
              ],
            ));
  }

   void _transferConversation(String conversationId, String newAdminId) async {
      EasyLoading.show(status: 'Đang chuyển...');
      try {
         final newAdminSnapshot = await _usersRef.child(newAdminId).get();
         if (!newAdminSnapshot.exists) throw Exception('Admin được chọn không tồn tại.');
         final newAdminData = newAdminSnapshot.value as Map;
         final newAdminName = newAdminData['email']?.split('@')[0] ?? 'Admin';

         await _conversationsRef.child(conversationId).update({
           'assignedAdminId': newAdminId,
           'assignedAdminName': newAdminName,
           'lastMessageTimestamp': DateTime.now().toIso8601String(),
         });
         EasyLoading.showSuccess('Đã chuyển tiếp thành công!');
         if(mounted) {
           setState(() {
              _selectedFilter = SupportFilter.all;
           });
         }
      } catch (e) {
         EasyLoading.showError('Chuyển tiếp thất bại: ${e.toString()}');
      }
   }

   void _closeConversation(String conversationId) async {
       await _conversationsRef.child(conversationId).update({
         'status': 'closed',
         'closedReason': 'Auto-closed due to inactivity',
       });
       print('Conversation $conversationId auto-closed.');
   }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isAdmin ? 'Hỗ trợ (Admin)' : 'Hỗ trợ'),
      ),
      body: widget.isAdmin ? _buildAdminView(context) : _buildUserView(context),
    );
  }
}

