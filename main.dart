import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sing_box/sing_box.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SingBox.instance.initialize(
    const SingBoxOptions(
      logMaxLines: 500,
      android: SingBoxAndroidOptions(
        notificationTitle: 'Palas VPN',
        showTrafficInNotification: true,
        stopActionTitle: 'Отключить',
      ),
    ),
  );
  runApp(const PalasVpnApp());
}

class PalasVpnApp extends StatelessWidget {
  const PalasVpnApp({super.key});

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFF0B1220);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Palas VPN',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF27D69A),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF172235),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _linkController = TextEditingController();
  StreamSubscription<SingBoxConnectionStatus>? _statusSub;
  StreamSubscription<SingBoxConnectionStats>? _statsSub;

  SingBoxConnectionStatus _status = SingBox.instance.status;
  String _message = 'Вставь VLESS-ссылку своего сервера';
  String _download = '—';
  String _upload = '—';
  bool _busy = false;

  bool get _connected => _status == SingBoxConnectionStatus.connected;
  bool get _connecting =>
      _status == SingBoxConnectionStatus.connecting ||
      _status == SingBoxConnectionStatus.disconnecting;

  @override
  void initState() {
    super.initState();
    _statusSub = SingBox.instance.watchConnectionStatus().listen((value) {
      if (!mounted) return;
      setState(() {
        _status = value;
        if (value == SingBoxConnectionStatus.connected) {
          _message = 'Защищённое соединение активно';
        } else if (value == SingBoxConnectionStatus.disconnected) {
          _message = 'Отключено';
        } else if (value == SingBoxConnectionStatus.connecting) {
          _message = 'Подключение…';
        } else {
          _message = 'Отключение…';
        }
      });
    });
    _statsSub = SingBox.instance.watchConnectionStats().listen((stats) {
      if (!mounted) return;
      setState(() {
        _download = _formatRate(stats.downloadSpeed);
        _upload = _formatRate(stats.uploadSpeed);
      });
    });
  }

  String _formatRate(num bytesPerSecond) {
    if (bytesPerSecond >= 1024 * 1024) {
      return '${(bytesPerSecond / (1024 * 1024)).toStringAsFixed(1)} MB/s';
    }
    if (bytesPerSecond >= 1024) {
      return '${(bytesPerSecond / 1024).toStringAsFixed(0)} KB/s';
    }
    return '${bytesPerSecond.toStringAsFixed(0)} B/s';
  }

  Future<void> _toggleVpn() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_connected || _connecting) {
        await SingBox.instance.disconnect();
        if (mounted) setState(() => _message = 'Отключено');
      } else {
        final link = _linkController.text.trim();
        if (!link.startsWith('vless://')) {
          throw const FormatException('Нужна корректная ссылка, начинающаяся с vless://');
        }
        await SingBox.instance.connect(link);
        if (mounted) setState(() => _message = 'Подключено');
      }
    } on SingBoxPermissionException {
      if (mounted) setState(() => _message = 'Разреши Android создать VPN-подключение');
    } on SingBoxException catch (e) {
      if (mounted) setState(() => _message = 'Ошибка VPN: ${e.message}');
    } on FormatException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } catch (e) {
      if (mounted) setState(() => _message = 'Не удалось подключиться: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && mounted) {
      _linkController.text = data!.text!.trim();
    }
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _statsSub?.cancel();
    _linkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = _connected ? const Color(0xFF25D69A) : const Color(0xFF39B98A);
    final statusText = switch (_status) {
      SingBoxConnectionStatus.connected => 'ПОДКЛЮЧЕНО',
      SingBoxConnectionStatus.connecting => 'ПОДКЛЮЧЕНИЕ',
      SingBoxConnectionStatus.disconnecting => 'ОТКЛЮЧЕНИЕ',
      SingBoxConnectionStatus.disconnected => 'ОТКЛЮЧЕНО',
    };

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFF15352F),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(Icons.shield_rounded,
                      color: Color(0xFF53E0AD), size: 28),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PALAS VPN',
                        style: TextStyle(
                            fontSize: 21, fontWeight: FontWeight.w800,
                            letterSpacing: 1.2)),
                    Text('Private connection',
                        style: TextStyle(color: Colors.white54, fontSize: 12)),
                  ],
                ),
                const Spacer(),
                const Text('VLESS',
                    style: TextStyle(
                        color: Color(0xFF53E0AD),
                        fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 38),
            const Center(
              child: Text('СОСТОЯНИЕ СОЕДИНЕНИЯ',
                  style: TextStyle(
                      color: Colors.white54,
                      letterSpacing: 2,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(statusText,
                  style: const TextStyle(
                      fontSize: 23, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 28),
            Center(
              child: GestureDetector(
                onTap: _busy || _connecting ? null : _toggleVpn,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 202,
                  height: 202,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF142B2B),
                    border: Border.all(color: accent, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withOpacity(0.18),
                        blurRadius: 28,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Container(
                      width: 164,
                      height: 164,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent,
                      ),
                      child: Center(
                        child: _busy || _connecting
                            ? const SizedBox(
                                width: 42,
                                height: 42,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 4))
                            : Icon(
                                _connected ? Icons.power_settings_new : Icons.power_settings_new,
                                color: Colors.white,
                                size: 66,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Center(
              child: Text(
                _connected ? 'НАЖМИ, ЧТОБЫ ОТКЛЮЧИТЬ' : 'НАЖМИ ДЛЯ ПОДКЛЮЧЕНИЯ',
                style: TextStyle(
                    color: accent, fontSize: 12, fontWeight: FontWeight.w800,
                    letterSpacing: 1),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(_message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ),
            const SizedBox(height: 30),
            const Text('ССЫЛКА СЕРВЕРА',
                style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1)),
            const SizedBox(height: 10),
            TextField(
              controller: _linkController,
              minLines: 2,
              maxLines: 4,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                hintText: 'Вставь VLESS-ссылку (vless://...)',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                suffixIcon: IconButton(
                  onPressed: _paste,
                  icon: const Icon(Icons.content_paste_rounded),
                  tooltip: 'Вставить из буфера',
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(child: _StatCard(label: 'DOWNLOAD', value: _download)),
                const SizedBox(width: 10),
                Expanded(child: _StatCard(label: 'UPLOAD', value: _upload)),
              ],
            ),
            const SizedBox(height: 14),
            const Center(
              child: Text('Palas VPN · Germany profile',
                  style: TextStyle(color: Colors.white38, fontSize: 11)),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF172235),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(label,
              style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  letterSpacing: 1,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 7),
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
