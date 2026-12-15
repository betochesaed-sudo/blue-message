import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
runApp(const BlueMessageApp());
}

class BlueMessageApp extends StatelessWidget {
const BlueMessageApp({super.key});

@override
Widget build(BuildContext context) {
return MaterialApp(
title: 'BlueMessage',
debugShowCheckedModeBanner: false,
theme: ThemeData(
colorScheme: ColorScheme.fromSeed(
seedColor: const Color(0xFF2478D4),
),
useMaterial3: true,
),
home: const MessengerHome(),
);
}
}

class MessengerHome extends StatefulWidget {
const MessengerHome({super.key});

@override
State<MessengerHome> createState() => _MessengerHomeState();
}

class _MessengerHomeState extends State<MessengerHome> {
final TextEditingController _ipController = TextEditingController();
final TextEditingController _portController =
TextEditingController(text: '4040');
final TextEditingController _nameController =
TextEditingController(text: 'کاربر');

final TextEditingController _messageController =
TextEditingController();

final List<String> _messages = [];

ServerSocket? _server;
Socket? _connection;
StreamSubscription<String>? _subscription;

bool _isHost = false;
bool _isConnected = false;
String _status = 'آماده اتصال';

@override
void initState() {
super.initState();
_loadMessages();
}

Future<void> _loadMessages() async {
final prefs = await SharedPreferences.getInstance();
final saved = prefs.getStringList('messages') ?? [];

if (!mounted) return;

setState(() {
  _messages.addAll(saved);
});

}

Future<void> _saveMessages() async {
final prefs = await SharedPreferences.getInstance();
await prefs.setStringList('messages', _messages);
}

void _addMessage(String text) {
if (!mounted) return;

setState(() {
  _messages.add(text);
});

_saveMessages();

}

Future<void> _startHost() async {
try {
final port = int.tryParse(_portController.text) ?? 4040;

  _server = await ServerSocket.bind(InternetAddress.anyIPv4, port);

  setState(() {
    _isHost = true;
    _status = 'منتظر اتصال گوشی دوم...';
  });

  _server!.listen((socket) {
    _connection?.destroy();
    _subscription?.cancel();

    _connection = socket;
    _listenToMessages(socket);

    setState(() {
      _isConnected = true;
      _status = 'گوشی دوم متصل شد';
    });
  });
} catch (e) {
  setState(() {
    _status = 'خطا در ساخت میزبان: $e';
  });
}

}

Future<void> _connectToHost() async {
try {
final ip = _ipController.text.trim();
final port = int.tryParse(_portController.text) ?? 4040;

  if (ip.isEmpty) {
    setState(() {
      _status = 'آدرس IP را وارد کن';
    });
    return;
  }

  final socket = await Socket.connect(
    ip,
    port,
    timeout: const Duration(seconds: 15),
  );

  _connection = socket;
  _isHost = false;
  _listenToMessages(socket);

  setState(() {
    _isConnected = true;
    _status = 'با موفقیت متصل شدی';
  });
} catch (e) {
  setState(() {
    _status = 'اتصال ناموفق بود: $e';
  });
}

}

void _listenToMessages(Socket socket) {
_subscription?.cancel();

_subscription = socket
    .transform(utf8.decoder)
    .transform(const LineSplitter())
    .listen(
  (line) {
    try {
      final data = jsonDecode(line);
      final name = data['name'] ?? 'کاربر';
      final message = data['message'] ?? '';

      _addMessage('$name: $message');
    } catch (_) {
      _addMessage(line);
    }
  },
  onDone: () {
    if (!mounted) return;

    setState(() {
      _isConnected = false;
      _status = 'ارتباط قطع شد';
    });
  },
  onError: (error) {
    if (!mounted) return;

    setState(() {
      _isConnected = false;
      _status = 'خطای ارتباط: $error';
    });
  },
);

}

void _sendMessage() {
final text = _messageController.text.trim();

if (text.isEmpty || !_isConnected || _connection == null) {
  return;
}

final name = _nameController.text.trim().isEmpty
    ? 'کاربر'
    : _nameController.text.trim();

final data = jsonEncode({
  'name': name,
  'message': text,
});

try {
  _connection!.write('$data\n');
  _addMessage('من: $text');
  _messageController.clear();
} catch (e) {
  setState(() {
    _status = 'ارسال پیام ناموفق بود';
  });
}

}

Future<void> _disconnect() async {
await _subscription?.cancel();
await _connection?.close();
await _server?.close();

_connection = null;
_server = null;

if (!mounted) return;

setState(() {
  _isConnected = false;
  _isHost = false;
  _status = 'ارتباط قطع شد';
});

}

@override
void dispose() {
_messageController.dispose();
_ipController.dispose();
_portController.dispose();
_nameController.dispose();
_subscription?.cancel();
_connection?.destroy();
_server?.close();
super.dispose();
}

@override
Widget build(BuildContext context) {
return Scaffold(
appBar: AppBar(
title: const Text('BlueMessage'),
centerTitle: true,
),
body: Column(
children: [
Container(
width: double.infinity,
padding: const EdgeInsets.all(14),
color: Colors.blue.withOpacity(0.08),
child: Column(
children: [
Text(
_status,
textAlign: TextAlign.center,
style: const TextStyle(fontWeight: FontWeight.bold),
),
const SizedBox(height: 12),
TextField(
controller: _nameController,
decoration: const InputDecoration(
labelText: 'نام شما',
border: OutlineInputBorder(),
),
),
const SizedBox(height: 10),
TextField(
controller: _portController,
keyboardType: TextInputType.number,
decoration: const InputDecoration(
labelText: 'پورت ارتباط',
border: OutlineInputBorder(),
),
),
const SizedBox(height: 10),
TextField(
controller: _ipController,
keyboardType: TextInputType.number,
decoration: const InputDecoration(
labelText: 'IP گوشی میزبان',
hintText: 'مثلاً 192.168.43.1',
border: OutlineInputBorder(),
),
),
const SizedBox(height: 10),
Wrap(
spacing: 8,
runSpacing: 8,
alignment: WrapAlignment.center,
children: [
FilledButton.icon(
onPressed: _isConnected || _isHost
? null
: _startHost,
icon: const Icon(Icons.wifi_tethering),
label: const Text('میزبان شو'),
),
FilledButton.icon(
onPressed: _isConnected || _isHost
? null
: _connectToHost,
icon: const Icon(Icons.link),
label: const Text('اتصال به میزبان'),
),
OutlinedButton.icon(
onPressed: _isConnected || _isHost
? _disconnect
: null,
icon: const Icon(Icons.link_off),
label: const Text('قطع ارتباط'),
),
],
),
],
),
),
Expanded(
child: _messages.isEmpty
? const Center(
child: Text('هنوز پیامی ارسال نشده است'),
)
: ListView.builder(
padding: const EdgeInsets.all(12),
itemCount: _messages.length,
itemBuilder: (context, index) {
return Card(
child: Padding(
padding: const EdgeInsets.all(12),
child: Text(_messages[index]),
),
);
},
),
),
SafeArea(
child: Padding(
padding: const EdgeInsets.all(10),
child: Row(
children: [
Expanded(
child: TextField(
controller: _messageController,
enabled: isConnected,
decoration: const InputDecoration(
hintText: 'پیامت را بنویس...',
border: OutlineInputBorder(),
),
onSubmitted: () => _sendMessage(),
),
),
const SizedBox(width: 8),
IconButton.filled(
onPressed: _isConnected ? _sendMessage : null,
icon: const Icon(Icons.send),
),
],
),
),
),
],
),
);
}
}
