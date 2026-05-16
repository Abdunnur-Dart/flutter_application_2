import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:flutter_native_timezone/flutter_native_timezone.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Atomic Time',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      home: const AtomicTimeHomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class AtomicTimeHomePage extends StatefulWidget {
  const AtomicTimeHomePage({super.key});

  @override
  State<AtomicTimeHomePage> createState() => _AtomicTimeHomePageState();
}

class _AtomicTimeHomePageState extends State<AtomicTimeHomePage> {
  DateTime? _atomicTime;
  DateTime? _localTime;
  String _timezone = 'Loading...';
  String _dayOfYear = '';
  String _moonPhase = '';
  bool _isLoading = true;
  String _errorMessage = '';
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadTimezone();
    _fetchAtomicTime();
    _startLocalTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startLocalTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _localTime = DateTime.now();
        });
      }
    });
  }

  Future<void> _loadTimezone() async {
    try {
      final tz = await FlutterNativeTimezone.getLocalTimezone();
      if (mounted) {
        setState(() {
          _timezone = tz;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _timezone = 'Unknown';
        });
      }
    }
  }

  Future<void> _fetchAtomicTime() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });
    }

    try {
      final response = await http.get(
        Uri.parse('https://timeapi.io/api/Time/current/zone?timeZone=UTC'),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200 && mounted) {
        final data = json.decode(response.body);
        final dateTimeStr = data['dateTime'];
        _atomicTime = DateTime.parse(dateTimeStr);
        
        _calculateDayOfYear(_atomicTime!);
        _calculateMoonPhase(_atomicTime!);
        
        setState(() {});
      } else {
        throw Exception('Failed to load atomic time');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Using local UTC time';
          _atomicTime = DateTime.now().toUtc();
          _calculateDayOfYear(_atomicTime!);
          _calculateMoonPhase(_atomicTime!);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _calculateDayOfYear(DateTime date) {
    final startOfYear = DateTime(date.year, 1, 1);
    final difference = date.difference(startOfYear);
    final totalDays = DateTime(date.year, 12, 31).difference(startOfYear).inDays + 1;
    _dayOfYear = '${difference.inDays + 1} / $totalDays';
  }

  void _calculateMoonPhase(DateTime date) {
    final knownNewMoon = DateTime(2024, 1, 11, 11, 57);
    final cycleDays = 29.53058867;
    final diff = date.difference(knownNewMoon).inDays.toDouble();
    final phaseIndex = (diff % cycleDays) / cycleDays;
    
    if (phaseIndex < 0.0625) {
      _moonPhase = '🌑 New Moon';
    } else if (phaseIndex < 0.1875) {
      _moonPhase = '🌒 Waxing Crescent';
    } else if (phaseIndex < 0.3125) {
      _moonPhase = '🌓 First Quarter';
    } else if (phaseIndex < 0.4375) {
      _moonPhase = '🌔 Waxing Gibbous';
    } else if (phaseIndex < 0.5625) {
      _moonPhase = '🌕 Full Moon';
    } else if (phaseIndex < 0.6875) {
      _moonPhase = '🌖 Waning Gibbous';
    } else if (phaseIndex < 0.8125) {
      _moonPhase = '🌗 Last Quarter';
    } else if (phaseIndex < 0.9375) {
      _moonPhase = '🌘 Waning Crescent';
    } else {
      _moonPhase = '🌑 New Moon';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('⚛️ Atomic Time'),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchAtomicTime,
            tooltip: 'Refresh atomic time',
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.blue.shade900,
              Colors.black,
            ],
          ),
        ),
        child: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  // КЛЮЧЕВОЙ МОМЕНТ: скролл для маленьких экранов
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_errorMessage.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.red.shade800,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _errorMessage,
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(height: 16),
                      
                      // Атомное время
                      LayoutBuilder(
                        builder: (context, constraints) {
                          return _buildInfoCard(
                            title: '⚛️ ATOMIC TIME (UTC)',
                            time: _atomicTime,
                            icon: Icons.science,
                            fontSize: constraints.maxWidth > 400 ? 48 : 36,
                          );
                        },
                      ),
                      
                      const SizedBox(height: 20),
                      
                      // Локальное время
                      LayoutBuilder(
                        builder: (context, constraints) {
                          return _buildInfoCard(
                            title: '📍 LOCAL TIME',
                            time: _localTime ?? DateTime.now(),
                            icon: Icons.access_time,
                            fontSize: constraints.maxWidth > 400 ? 48 : 36,
                          );
                        },
                      ),
                      
                      const SizedBox(height: 20),
                      
                      // Дополнительная информация
                      _buildAdditionalInfoCard(),
                      
                      // Небольшой отступ снизу для удобства скролла
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required String title,
    required DateTime? time,
    required IconData icon,
    required double fontSize,
  }) {
    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      color: Colors.black.withOpacity(0.6),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min, // Важно: не занимает лишнего места
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.blueAccent, size: 24),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    letterSpacing: 1,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (time != null)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    // Автоматически уменьшает шрифт если не влезает
                    fit: BoxFit.scaleDown,
                    child: Text(
                      DateFormat('HH:mm:ss').format(time),
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w300,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: Text(
                      DateFormat('EEEE, MMMM d, yyyy').format(time),
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                      textAlign: TextAlign.center,
                      softWrap: true,
                    ),
                  ),
                ],
              )
            else
              const Text(
                '--:--:--',
                style: TextStyle(fontSize: 48),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdditionalInfoCard() {
    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      color: Colors.black.withOpacity(0.6),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildInfoRow(
              icon: Icons.public,
              iconColor: Colors.cyan,
              label: 'Timezone',
              value: _timezone,
            ),
            const SizedBox(height: 16),
            _buildInfoRow(
              icon: Icons.calendar_today,
              iconColor: Colors.orange,
              label: 'Day of Year',
              value: _dayOfYear,
            ),
            const SizedBox(height: 16),
            _buildInfoRow(
              icon: Icons.brightness_4,
              iconColor: Colors.yellow,
              label: 'Moon Phase',
              value: _moonPhase,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Flexible(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  softWrap: true,
                  overflow: TextOverflow.visible,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
