import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:uuid/uuid.dart';

// Global list to manage all connected WebSocket channels
final List<WebSocketChannel> _connections = [];

void main(List<String> arguments) async {
  // Create router
final negotiate = (Request req) async {
  final connectionId = const Uuid().v4();
  final body = jsonEncode({
    'connectionId': connectionId,
    'availableTransports': [
      {
        'transport': 'WebSockets',
        'transferFormats': ['Text', 'Binary']
      }
    ]
  });
  return Response.ok(body, headers: {
    'content-type': 'application/json',
    'Access-Control-Allow-Origin': '*'
  });
};

final socketHandler = webSocketHandler((WebSocketChannel webSocket) {
  // Add new connection to the list
  _connections.add(webSocket);
  print('New client connected. Total connections: ${_connections.length}');

  // Listen for messages from this client
  webSocket.stream.listen(
    (message) {
      try {
        // Parse incoming message
        final data = jsonDecode(message);

        // Check if it's a SendMessage request
        if (data['type'] == 1 && data['target'] == 'SendMessage') {
          final arguments = data['arguments'] as List;
          if (arguments.length >= 2) {
            final username = arguments[0];
            final messageText = arguments[1];

            // Create response message with ReceiveMessage target
            final responseMessage = {
              'type': 1,
              'target': 'ReceiveMessage',
              'arguments': [username, messageText]
            };

            // Broadcast to all connected clients
            _broadcastMessage(jsonEncode(responseMessage));

            print('Broadcasting message from $username: $messageText');
          }
        }
      } catch (e) {
        print('Error processing message: $e');
      }
    },
    onError: (error) {
      print('WebSocket error: $error');
      _removeConnection(webSocket);
    },
    onDone: () {
      print('Client disconnected. Total connections: ${_connections.length - 1}');
      _removeConnection(webSocket);
    },
  );
});

final router = Router()
  // Support both lowercase and camel-case SignalR client paths
  ..post('/chathub/negotiate', negotiate)
  ..post('/chatHub/negotiate', negotiate)
  ..get('/chathub', socketHandler)
  ..get('/chatHub', socketHandler);

  // Add CORS middleware (handles preflight and appends header to all responses)
  final handler = Pipeline().addMiddleware((innerHandler) {
    return (Request request) async {
      if (request.method == 'OPTIONS') {
        return Response(200, headers: {
          'Access-Control-Allow-Origin': '*',
          'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
          'Access-Control-Allow-Headers': 'Origin, Content-Type, Accept'
        });
      }
      final response = await innerHandler(request);
      return response.change(headers: {
        ...response.headers,
        'Access-Control-Allow-Origin': '*',
      });
    };
  }).addHandler(router);

  // Start server on localhost:5000
  final server = await serve(handler, InternetAddress.loopbackIPv4, 5000);
  print('Server listening on port ${server.port}');
}

// Function to broadcast message to all connected clients
void _broadcastMessage(String message) {
  // Create a copy of the list to avoid concurrent modification
  final connectionsCopy = List<WebSocketChannel>.from(_connections);
  
  for (final connection in connectionsCopy) {
    try {
      connection.sink.add(message);
    } catch (e) {
      print('Error sending message to client: $e');
      _removeConnection(connection);
    }
  }
}

// Function to safely remove a connection
void _removeConnection(WebSocketChannel connection) {
  _connections.remove(connection);
  try {
    connection.sink.close();
  } catch (e) {
    // Connection might already be closed
  }
}