
import 'package:flutter/material.dart';
import 'package:dartssh2/dartssh2.dart';
import 'dart:convert';

void main() {
  runApp(const VPSManagerApp());
}

class VPSManagerApp extends StatelessWidget {
  const VPSManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'VPS Manager',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF10151D),
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
      ),
      home: const VPSHome(),
    );
  }
}

class VPSHome extends StatefulWidget {
  const VPSHome({super.key});

  @override
  State<VPSHome> createState() => _VPSHomeState();
}

class _VPSHomeState extends State<VPSHome> {
  final host = TextEditingController();
  final port = TextEditingController(text: '22');
  final username = TextEditingController(text: 'mjuni');
  final password = TextEditingController();
  final command = TextEditingController();

  SSHClient? client;

  bool connected = false;
  bool loading = false;
  bool obscure = true;

  String output = 'VPS MANAGER\nWaiting for SSH connection...\n';

  final List<String> history = [];

  Future<void> connectSSH() async {
    if (host.text.trim().isEmpty ||
        username.text.trim().isEmpty ||
        password.text.isEmpty) {
      return;
    }

    setState(() => loading = true);

    SSHClient? newClient;

    try {
      final socket = await SSHSocket.connect(
        host.text.trim(),
        int.parse(port.text),
      ).timeout(const Duration(seconds: 15));

      newClient = SSHClient(
        socket,
        username: username.text.trim(),
        onPasswordRequest: () => password.text,
        onVerifyHostKey: (type, fingerprint) async {
          final value = base64.encode(fingerprint);

          if (!mounted) return false;

          return await showDialog<bool>(
                context: context,
                barrierDismissible: false,
                builder: (context) => AlertDialog(
                  title: const Text('Verify VPS identity'),
                  content: SelectableText(
                    'Key type: $type\n\n'
                    'Fingerprint (Base64):\n$value\n\n'
                    'Compare with your VPS host key before accepting.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () =>
                          Navigator.pop(context, false),
                      child: const Text('Reject'),
                    ),
                    ElevatedButton(
                      onPressed: () =>
                          Navigator.pop(context, true),
                      child: const Text('Verified'),
                    ),
                  ],
                ),
              ) ??
              false;
        },
      );

      await newClient.authenticated;

      if (!mounted) {
        newClient.close();
        return;
      }

      client = newClient;

      setState(() {
        connected = true;
        output += '\nConnected to ${host.text}\n';
      });
    } catch (e) {
      newClient?.close();

      setState(() {
        output += '\nConnection error: $e\n';
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void disconnectSSH() {
    client?.close();
    client = null;

    setState(() {
      connected = false;
      output += '\nDisconnected.\n';
    });
  }

  Future<void> executeCommand(String cmd) async {
    if (client == null || loading || cmd.trim().isEmpty) return;

    setState(() {
      loading = true;
      history.insert(0, cmd);
      output += '\n${username.text}@vps:~\$ $cmd\n';
    });

    try {
      final result = await client!.run(cmd).timeout(
        const Duration(seconds: 60),
      );

      if (mounted) {
        setState(() {
          output += utf8.decode(result, allowMalformed: true);
          output += '\n';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => output += 'ERROR: $e\n');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget quickCommand(String title, String cmd) {
    return OutlinedButton(
      onPressed: connected && !loading
          ? () => executeCommand(cmd)
          : null,
      child: Text(title),
    );
  }

  @override
  void dispose() {
    client?.close();

    host.dispose();
    port.dispose();
    username.dispose();
    password.dispose();
    command.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'VPS MANAGER',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                connected ? '● ONLINE' : '● OFFLINE',
                style: TextStyle(
                  color: connected
                      ? Colors.greenAccent
                      : Colors.redAccent,
                ),
              ),
            ),
          ),
        ],
      ),

      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'SSH CONNECTION',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            TextField(
              controller: host,
              decoration: const InputDecoration(
                labelText: 'Server IP / Hostname',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: username,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: port,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Port',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            TextField(
              controller: password,
              obscureText: obscure,
              decoration: InputDecoration(
                labelText: 'SSH Password',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(
                    obscure
                        ? Icons.visibility
                        : Icons.visibility_off,
                  ),
                  onPressed: () =>
                      setState(() => obscure = !obscure),
                ),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: loading
                    ? null
                    : connected
                        ? disconnectSSH
                        : connectSSH,
                child: Text(
                  loading
                      ? 'PLEASE WAIT...'
                      : connected
                          ? 'DISCONNECT'
                          : 'CONNECT TO VPS',
                ),
              ),
            ),

            const SizedBox(height: 24),

            const Text(
              'SERVER MANAGEMENT',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                quickCommand(
                  'Nginx Status',
                  'systemctl status nginx --no-pager',
                ),
                quickCommand('Disk Usage', 'df -h'),
                quickCommand('Memory', 'free -h'),
                quickCommand('Uptime', 'uptime'),
                quickCommand('Processes', 'top -b -n 1 | head -20'),
                quickCommand('Current User', 'whoami'),
                quickCommand('Permissions', 'ls -la'),
              ],
            ),

            const SizedBox(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'TERMINAL',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: () => setState(() => output = ''),
                  child: const Text('CLEAR'),
                ),
              ],
            ),

            Container(
              height: 300,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SingleChildScrollView(
                reverse: true,
                child: SelectableText(
                  output,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    color: Colors.greenAccent,
                    fontSize: 12,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: command,
                    enabled: connected && !loading,
                    onSubmitted: (value) {
                      command.clear();
                      executeCommand(value);
                    },
                    decoration: const InputDecoration(
                      hintText: 'Enter Linux command...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: connected && !loading
                      ? () {
                          final cmd = command.text;
                          command.clear();
                          executeCommand(cmd);
                        }
                      : null,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),

            const SizedBox(height: 20),

            const Text(
              'RECENT COMMANDS',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),

            ...history.take(10).map(
              (cmd) => ListTile(
                dense: true,
                leading: const Icon(Icons.history),
                title: Text(
                  cmd,
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
                onTap: () => command.text = cmd,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
