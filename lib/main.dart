import 'package:flutter/material.dart';
import 'package:signalr_core/signalr_core.dart';
import 'package:logging/logging.dart';

void main() {
  // Set up logging
  Logger.root.level = Level.ALL;
  Logger.root.onRecord.listen((record) {
    // Using debugPrint instead of print for production-safe logging
    debugPrint('${record.level.name}: ${record.time}: ${record.message}');
  });
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SignalR Flutter Chat',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const ChatHomePage(title: 'SignalR Chat'),
    );
  }
}

class ChatHomePage extends StatefulWidget {
  const ChatHomePage({super.key, required this.title});

  final String title;

  @override
  State<ChatHomePage> createState() => _ChatHomePageState();
}

class _ChatHomePageState extends State<ChatHomePage> {
  final Logger _logger = Logger('ChatHomePage');
  final TextEditingController _messageController = TextEditingController();
  final List<String> _messages = [];
  
  HubConnection? _hubConnection;
  String _connectionStatus = 'Disconnected';
  bool _isConnecting = false;

  @override
  void initState() {
    super.initState();
    _initializeSignalR();
  }

  Future<void> _initializeSignalR() async {
    setState(() {
      _isConnecting = true;
      _connectionStatus = 'Connecting...';
    });

    try {
      _logger.info('Initializing SignalR connection...');
      
      // Initialize SignalR connection
      final httpOptions = HttpConnectionOptions(
        // Ensure skipNegotiation is false so the client calls /negotiate first
        skipNegotiation: false,
      );

      _hubConnection = HubConnectionBuilder()
          .withUrl('http://localhost:5000/chatHub', httpOptions)
          .withAutomaticReconnect()
          .build();

      // Set up message receiving handler
      _hubConnection!.on('ReceiveMessage', (List<Object?>? arguments) {
        if (arguments != null && arguments.length >= 2) {
          final user = arguments[0] as String;
          final message = arguments[1] as String;
          _logger.info('Received message from $user: $message');
          
          setState(() {
            _messages.add('$user: $message');
          });
        }
      });

      // Set up connection state change handlers
      _hubConnection!.onclose((error) {
        _logger.warning('SignalR connection closed: $error');
        setState(() {
          _connectionStatus = 'Disconnected';
        });
      });

      _hubConnection!.onreconnecting((error) {
        _logger.info('SignalR reconnecting: $error');
        setState(() {
          _connectionStatus = 'Reconnecting...';
        });
      });

      _hubConnection!.onreconnected((connectionId) {
        _logger.info('SignalR reconnected with ID: $connectionId');
        setState(() {
          _connectionStatus = 'Connected';
        });
      });

      // Start the connection
      await _hubConnection!.start();
      _logger.info('SignalR connection started successfully');
      
      setState(() {
        _connectionStatus = 'Connected';
        _isConnecting = false;
      });

    } catch (e) {
      _logger.severe('Failed to connect to SignalR: $e');
      setState(() {
        _connectionStatus = 'Connection Failed';
        _isConnecting = false;
      });
    }
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) {
      return;
    }

    if (_hubConnection?.state != HubConnectionState.connected) {
      _logger.warning('Cannot send message: SignalR not connected');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Not connected to server')),
        );
      }
      return;
    }

    try {
      final message = _messageController.text.trim();
      _logger.info('Sending message: $message');
      
      // Send message to server
      await _hubConnection!.invoke('SendMessage', args: ['Flutter User', message]);
      
      _logger.info('Message sent successfully');
      _messageController.clear();
      
    } catch (e) {
      _logger.severe('Failed to send message: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send message: $e')),
        );
      }
    }
  }

  Future<void> _reconnect() async {
    if (_isConnecting) return;
    
    await _hubConnection?.stop();
    await _initializeSignalR();
  }

  @override
  void dispose() {
    _hubConnection?.stop();
    _messageController.dispose();
    super.dispose();
  }

  Color _getStatusColor() {
    switch (_connectionStatus) {
      case 'Connected':
        return Colors.green;
      case 'Connecting...':
      case 'Reconnecting...':
        return Colors.orange;
      case 'Disconnected':
      case 'Connection Failed':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
        actions: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: _getStatusColor(),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _connectionStatus == 'Connected' 
                      ? Icons.wifi 
                      : _isConnecting 
                          ? Icons.wifi_off 
                          : Icons.error,
                  color: Colors.white,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  _connectionStatus,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          if (_connectionStatus != 'Connected' && !_isConnecting)
            IconButton(
              onPressed: _reconnect,
              icon: const Icon(Icons.refresh),
              tooltip: 'Reconnect',
            ),
        ],
      ),
      body: Column(
        children: [
          // Messages ListView
          Expanded(
            child: _messages.isEmpty
                ? const Center(
                    child: Text(
                      'No messages yet...\nConnect to server and start chatting!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(8.0),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 2.0),
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person),
                          ),
                          title: Text(
                            _messages[index],
                            style: const TextStyle(fontSize: 14),
                          ),
                          subtitle: Text(
                            'Message ${index + 1}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          
          // Message input area
          Container(
            padding: const EdgeInsets.all(8.0),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).dividerColor,
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: const InputDecoration(
                      hintText: 'Type your message...',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                    enabled: _hubConnection?.state == HubConnectionState.connected,
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _hubConnection?.state == HubConnectionState.connected
                      ? _sendMessage
                      : null,
                  icon: const Icon(Icons.send),
                  label: const Text('Send'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}