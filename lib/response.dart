import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:dialog_flowtter/dialog_flowtter.dart';
import 'package:image_picker/image_picker.dart';

import 'messageview.dart';

class ResponseScreen extends StatefulWidget {
  final VoidCallback toggleTheme;
  final bool isDarkMode;

  const ResponseScreen({
    super.key,
    required this.toggleTheme,
    required this.isDarkMode,
  });

  @override
  State<ResponseScreen> createState() => _ResponseScreenState();
}

class _ResponseScreenState extends State<ResponseScreen> {
  DialogFlowtter? dialogFlowtter;
  final FlutterTts flutterTts = FlutterTts();
  final stt.SpeechToText speech = stt.SpeechToText();

  final TextEditingController _controller = TextEditingController();
  final List<Map<String, dynamic>> messages = [];

  bool isDialogFlowtterInitialized = false;
  bool isListening = false;
  bool isUploadingPhoto = false;

  String userName = "User";
  String userPhoto = "https://via.placeholder.com/150";
  String currentSessionId = '';

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    initializeDialogFlowtter();
    loadUserProfile();
    createNewSession();
  }

  Future<void> initializeDialogFlowtter() async {
    dialogFlowtter = await DialogFlowtter.fromFile(
      path: 'assets/dialog_flow_auth.json',
    );
    setState(() => isDialogFlowtterInitialized = true);
  }

  Future<void> loadUserProfile() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final doc =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (doc.exists) {
        setState(() {
          userName = doc.data()?['name'] ?? userName;
          userPhoto = doc.data()?['photo'] ?? userPhoto;
        });
      }
    }
  }

  Future<void> createNewSession() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final docRef = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('sessions')
          .add({
        'name': 'Session ${DateTime.now().millisecondsSinceEpoch}',
        'createdAt': FieldValue.serverTimestamp(),
      });
      currentSessionId = docRef.id;
      messages.clear();
      setState(() {});
    }
  }

  Future<void> saveChat(String message, bool isUser) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && currentSessionId.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('sessions')
          .doc(currentSessionId)
          .collection('messages')
          .add({
        'message': message,
        'timestamp': FieldValue.serverTimestamp(),
        'isUser': isUser,
      });
    }
  }

  Future<void> loadChatHistory(String sessionId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('sessions')
          .doc(sessionId)
          .collection('messages')
          .orderBy('timestamp')
          .get();

      final loadedMessages = snapshot.docs
          .map((doc) => {
                "message": doc['message'] ?? '',
                "isUser": doc['isUser'] ?? false,
              })
          .toList();

      setState(() {
        currentSessionId = sessionId;
        messages.clear();
        messages.addAll(loadedMessages);
      });
    }
  }

  void sendMessage(String text) async {
    if (text.trim().isEmpty || dialogFlowtter == null) return;

    setState(() {
      messages.add({"message": text, "isUser": true});
    });
    await saveChat(text, true);

    final response = await dialogFlowtter!.detectIntent(
      queryInput: QueryInput(text: TextInput(text: text)),
    );

    final botMessage = response.message?.text?.text?.first ?? "No response";

    setState(() {
      messages.add({"message": botMessage, "isUser": false});
    });
    await saveChat(botMessage, false);
  }

  void startListening() async {
    bool available = await speech.initialize();
    if (available) {
      setState(() => isListening = true);
      speech.listen(onResult: (result) {
        setState(() {
          _controller.text = result.recognizedWords;
        });
      });
    }
  }

  void stopListening() {
    speech.stop();
    setState(() => isListening = false);
  }

  Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  Future<void> _updateUserProfile(String field, String value) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({field: value});
    }
  }

  Future<String?> _promptForInput(String title, String initialValue) async {
    String input = initialValue;
    return showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: TextEditingController(text: initialValue),
            onChanged: (value) => input = value,
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, input),
              child: const Text("OK"),
            ),
          ],
        );
      },
    );
  }

  Future<void> _pickAndUploadPhoto() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final pickedFile = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 600);
    if (pickedFile == null) return;

    setState(() {
      isUploadingPhoto = true;
    });

    final File file = File(pickedFile.path);
    try {
      final ref = FirebaseStorage.instance.ref().child('user_photos').child('$uid.jpg');
      await ref.putFile(file);

      final url = await ref.getDownloadURL();

      await FirebaseFirestore.instance.collection('users').doc(uid).update({'photo': url});

      setState(() {
        userPhoto = url;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to upload photo: $e')),
      );
    } finally {
      setState(() {
        isUploadingPhoto = false;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    flutterTts.stop();
    speech.stop();
    dialogFlowtter?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Scaffold(
        drawer: Drawer(
          child: Column(
            children: [
              const SizedBox(height: 40),
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  GestureDetector(
                    onTap: () async {
                      if (!isUploadingPhoto) await _pickAndUploadPhoto();
                    },
                    child: CircleAvatar(
                      radius: 50,
                      backgroundImage: NetworkImage(userPhoto),
                      child: isUploadingPhoto
                          ? Container(
                              decoration: BoxDecoration(
                                color: Colors.black45,
                                borderRadius: BorderRadius.circular(50),
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(12.0),
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                  if (!isUploadingPhoto)
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: CircleAvatar(
                        radius: 15,
                        backgroundColor: Colors.deepPurple,
                        child: Icon(
                          Icons.edit,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () async {
                  final newName = await _promptForInput("Enter your name", userName);
                  if (newName != null && newName.isNotEmpty) {
                    setState(() => userName = newName);
                    await _updateUserProfile('name', newName);
                  }
                },
                child: Text("Welcome, $userName", style: const TextStyle(fontSize: 20)),
              ),
              const Divider(thickness: 1),
              ListTile(
                leading: const Icon(Icons.add),
                title: const Text("New Conversation"),
                onTap: () {
                  createNewSession();
                  Navigator.pop(context);
                },
              ),
              Expanded(
                child: FutureBuilder<QuerySnapshot>(
                  future: FirebaseFirestore.instance
                      .collection('users')
                      .doc(FirebaseAuth.instance.currentUser?.uid)
                      .collection('sessions')
                      .orderBy('createdAt', descending: true)
                      .get(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData)
                      return const Center(child: CircularProgressIndicator());
                    final sessions = snapshot.data!.docs;
                    return ListView.builder(
                      itemCount: sessions.length,
                      itemBuilder: (context, index) {
                        final session = sessions[index];
                        return ListTile(
                          title: Text('Session ${sessions.length - index}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () async {
                              await FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(FirebaseAuth.instance.currentUser?.uid)
                                  .collection('sessions')
                                  .doc(session.id)
                                  .delete();
                              setState(() {});
                            },
                          ),
                          onTap: () {
                            loadChatHistory(session.id);
                            Navigator.pop(context);
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        backgroundColor: widget.isDarkMode ? Colors.black : Colors.white,
        appBar: AppBar(
          backgroundColor:
              widget.isDarkMode ? Colors.grey[900] : Colors.deepPurple,
          title: Text("Welcome, $userName"),
          actions: [
            IconButton(
              icon:
                  Icon(widget.isDarkMode ? Icons.light_mode : Icons.dark_mode),
              onPressed: widget.toggleTheme,
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: signOut,
            )
          ],
        ),
        body: isDialogFlowtterInitialized
            ? Column(
                children: [
                  Expanded(child: MessageView(messages: messages)),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    child: Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.mic,
                            color: isListening ? Colors.red : null,
                          ),
                          onPressed: isListening ? stopListening : startListening,
                        ),
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            onSubmitted: (value) {
                              sendMessage(value);
                              _controller.clear();
                            },
                            decoration: const InputDecoration(
                              hintText: 'Type your message...',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.send),
                          onPressed: () {
                            sendMessage(_controller.text);
                            _controller.clear();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}
