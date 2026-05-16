import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';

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
  String _timezone = 'Detecting...';
  String _dayOfYear = '';
  String _moonPhase = '';
  bool _isLoading = true;
  String _errorMessage = '';
  String _apiSource = '';
  Timer? _timer;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _detectTimezone();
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

  void _detectTimezone() {
    // Определяем таймзону через смещение UTC
    final now = DateTime.now();
    final offset = now.timeZoneOffset;
    final hours = offset.inHours;
    final minutes = (offset.inMinutes % 60).abs();
    
    String timezoneName = 'UTC${hours >= 0 ? '+' : ''}$hours';
    if (minutes > 0) {
      timezoneName += ':$minutes';
    }
    
    // Примерные названия для популярных таймзон
    String fullName = timezoneName;
    if (hours == 3 && minutes == 0) fullName = 'UTC+3 (Moscow)';
    else if (hours == 1 && minutes == 0) fullName = 'UTC+1 (Berlin)';
    else if (hours == -5 && minutes == 0) fullName = 'UTC-5 (New York)';
    else if (hours == -8 && minutes == 0) fullName = 'UTC-8 (Los Angeles)';
    else if (hours == 9 && minutes == 0) fullName = 'UTC+9 (Tokyo)';
    else if (hours == 8 && minutes == 0) fullName = 'UTC+8 (Beijing)';
    else if (hours == 0 && minutes == 0) fullName = 'UTC (London)';
    else fullName = 'UTC${hours >= 0 ? '+' : ''}$hours';
    
    setState(() {
      _timezone = fullName;
    });
  }

  Future<void> _fetchAtomicTimeWithFallback() async {
    if (mounted && !_isRefreshing) {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
        _isRefreshing = true;
      });
    }

    bool success = await _fetchFromWorldTimeAPI();
    
    if (!success) {
      success = await _fetchFromTimeAPI();
    }
    
    if (!success) {
      success = await _fetchFromNTP();
    }
    
    if (!success && mounted) {
      setState(() {
        _errorMessage = 'Using system UTC time (offline mode)';
        _atomicTime = DateTime.now().toUtc();
        _calculateDayOfYear(_atomicTime!);
        _calculateMoonPhase(_atomicTime!);
      });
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
        Uri.parse('https://worldtimeapi.org/api/timezone/Etc/UTC'),
        headers: {'User-Agent': 'AtomicTimeApp/1.0'},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 && mounted) {
        final data = json.decode(response.body);
        final dateTimeStr = data['utc_datetime'];
        _atomicTime = DateTime.parse(dateTimeStr);
        
        _calculateDayOfYear(_atomicTime!);
        _calculateMoonPhase(_atomicTime!);
        
        setState(() {
          _apiSource = 'WorldTimeAPI';
          _errorMessage = '';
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
          _errorMessage = '';
        });
        
        return true;
      }
    } catch (e) {
      print('TimeAPI error: $e');
    }
    return false;
  }

  Future<bool> _fetchFromNTP() async {
    try {
      // Используем Google NTP сервер как fallback
      final response = await http.get(
        Uri.parse('https://google.com'),
      ).timeout(const Duration(seconds: 5));
      
      if (response.statusCode == 200 && mounted) {
        final dateHeader = response.headers['date'];
        if (dateHeader != null) {
          final dateTime = DateTime.parse(dateHeader);
          _atomicTime = dateTime.toUtc();
          
          _calculateDayOfYear(_atomicTime!);
          _calculateMoonPhase(_atomicTime!);
          
          setState(() {
            _apiSource = 'NTP (Google)';
            _errorMessage = '';
          });
          
          return true;
        }
      }
    } catch (e) {
      print('NTP error: $e');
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
                            '✓ Source: $_apiSource',
                            style: const TextStyle(
                              color: Colors.green,
                              fontSize: 11,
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