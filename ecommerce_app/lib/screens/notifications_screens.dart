import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final User? _user = FirebaseAuth.instance.currentUser;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _hasMarkedRead = false;
  final Set<String> _initiallyUnreadIds = {}; // Track initially unread notifications

  // Mark unread notifications as read, once
  Future<void> _markNotificationsAsRead(List<QueryDocumentSnapshot> docs) async {
    final batch = _firestore.batch();

    for (var doc in docs) {
      if (doc['isRead'] == false) {
        _initiallyUnreadIds.add(doc.id); // Store IDs of unread notifications
        batch.update(doc.reference, {'isRead': true});
      }
    }

    try {
      await batch.commit();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to mark notifications read: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
      ),
      body: _user == null
          ? const Center(child: Text('Please log in.'))
          : StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('notifications')
            .where('userId', isEqualTo: _user!.uid)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('You have no notifications.'));
          }

          final docs = snapshot.data!.docs;

          // Mark unread notifications as read only once
          if (!_hasMarkedRead) {
            _markNotificationsAsRead(docs);
            _hasMarkedRead = true;
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              final timestamp = (data['createdAt'] as Timestamp?);
              final formattedDate = timestamp != null
                  ? DateFormat('MM/dd/yy hh:mm a').format(timestamp.toDate())
                  : '';

              // Check if this notification was initially unread when screen opened
              final bool wasUnread = _initiallyUnreadIds.contains(doc.id);

              return ListTile(
                leading: wasUnread
                    ? const Icon(Icons.circle, color: Colors.deepPurple, size: 12)
                    : const Icon(Icons.circle_outlined, color: Colors.grey, size: 12),
                title: Text(
                  data['title'] ?? 'No Title',
                  style: TextStyle(
                    fontWeight: wasUnread ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                subtitle: Text('${data['body'] ?? ''}\n$formattedDate'),
                isThreeLine: true,
              );
            },
          );
        },
      ),
    );
  }
}