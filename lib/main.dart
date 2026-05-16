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
  String _apiSource = '';
  Timer? _timer;
  bool _isRefreshing = false;

  // Список альтернативных API для атомного времени
  final List<Map<String, String>> _apis = [
    {
      'name': 'WorldTimeAPI',
      'url': 'http://worldtimeapi.org/api/timezone/Etc/UTC',
      'parser': 'utc_datetime'
    },
    {
      'name': 'TimeAPI',
      'url': 'https://timeapi.io/api/Time/current/zone?timeZone=UTC',
      'parser': 'dateTime'
    },
    {
      'name': 'TimeZoneDB',
      'url': 'http://api.timezonedb.com/v2.1/get-time-zone?key=YOUR_API_KEY&format=json&by=zone&zone=UTC',
      'parser': 'formatted',
      'note': 'Requires API key'
    }
  ];

  @override
  void initState() {
    super.initState();
    _loadTimezone();
    _fetchAtomicTimeWithFallback();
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
          _timezone = 'UTC';
        });
      }
    }
  }

  Future<void> _fetchAtomicTimeWithFallback() async {
    if (mounted && !_isRefreshing) {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
        _isRefreshing = true;
      });
    }

    // Пробуем получить время через WorldTimeAPI (самый надежный)
    bool success = await _fetchFromWorldTimeAPI();
    
    if (!success) {
      // Пробуем второй API
      success = await _fetchFromTimeAPI();
    }
    
    if (!success) {
      // Если все API не работают, используем системное время
      if (mounted) {
        setState(() {
          _errorMessage = 'Using system UTC time (offline mode)';
          _atomicTime = DateTime.now().toUtc();
          _calculateDayOfYear(_atomicTime!);
          _calculateMoonPhase(_atomicTime!);
        });
      }
    }
    
    if (mounted) {
      setState(() {
        _isLoading = false;
        _isRefreshing = false;
      });
    }
  }

  Future<bool> _fetchFromWorldTimeAPI() async {
    try {
      final response = await http.get(
        Uri.parse('http://worldtimeapi.org/api/timezone/Etc/UTC'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 && mounted) {
        final data = json.decode(response.body);
        final dateTimeStr = data['utc_datetime'];
        _atomicTime = DateTime.parse(dateTimeStr);
        
        _calculateDayOfYear(_atomicTime!);
        _calculateMoonPhase(_atomicTime!);
        
        setState(() {
          _apiSource = 'WorldTimeAPI';
        });
        
        return true;
      }
    } catch (e) {
      print('WorldTimeAPI error: $e');
    }
    return false;
  }

  Future<bool> _fetchFromTimeAPI() async {
    try {
      final response = await http.get(
        Uri.parse('https://timeapi.io/api/Time/current/zone?timeZone=UTC'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 && mounted) {
        final data = json.decode(response.body);
        final dateTimeStr = data['dateTime'];
        _atomicTime = DateTime.parse(dateTimeStr);
        
        _calculateDayOfYear(_atomicTime!);
        _calculateMoonPhase(_atomicTime!);
        
        setState(() {
          _apiSource = 'TimeAPI.io';
        });
        
        return true;
      }
    } catch (e) {
      print('TimeAPI error: $e');
    }
    return false;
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
            icon: _isRefreshing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            onPressed: _isRefreshing ? null : _fetchAtomicTimeWithFallback,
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
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_errorMessage.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade800,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.warning, color: Colors.white, size: 16),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage,
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 16),
                      
                      if (_apiSource.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Source: $_apiSource',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 10,
                              fontStyle: FontStyle.italic,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      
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
                      
                      _buildAdditionalInfoCard(),
                      
                      const SizedBox(height: 20),
                      
                      // Кнопка для ручного обновления с пояснением
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              '💡 Tip',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Atomic time is synchronized via internet. Pull to refresh or tap refresh button.',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      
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
          mainAxisSize: MainAxisSize.min,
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