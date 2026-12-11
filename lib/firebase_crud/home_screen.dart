import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../menu/back_to_menu_button.dart';
import 'auth_service.dart';
import 'edit_measurement.dart';
import 'firestore_service.dart';
import 'measurement.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final FirestoreService _firestore = FirestoreService();
  final AuthService _auth = AuthService();
  late final Stream<List<Measurement>> _dashboardStream;
  late final Stream<List<Measurement>> _riwayatStream;

  // Form tambah data (tab 3)
  final TextEditingController _kwhController = TextEditingController();
  final TextEditingController _teganganController = TextEditingController();
  final TextEditingController _arusController = TextEditingController();
  final TextEditingController _perangkatController = TextEditingController();
  String _status = 'normal';

  // Filter tab Dashboard
  String? _dashboardStatus; // null = semua
  late DateTime _dashboardStartDate;
  late DateTime _dashboardEndDate;

  // Filter tab Riwayat
  String? _selectedStatus; // null = semua
  DateTime? _startDate;
  DateTime? _endDate;

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy');

  DateTime get _firstDayOfCurrentMonth {
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month, 1);
  }

  DateTime get _lastDayOfCurrentMonth {
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month + 1, 0, 23, 59, 59);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get _isDashboardDefaultMonth =>
      _dashboardStatus == null &&
      _sameDay(_dashboardStartDate, _firstDayOfCurrentMonth) &&
      _sameDay(_dashboardEndDate, _lastDayOfCurrentMonth);

  bool get _hasActiveDashboardFilter => !_isDashboardDefaultMonth;

  bool get _hasActiveFilter =>
      _selectedStatus != null || _startDate != null || _endDate != null;

  String get _filterSummary {
    final List<String> parts = <String>[];
    if (_selectedStatus != null) parts.add(_selectedStatus!.toUpperCase());
    if (_startDate != null || _endDate != null) parts.add('Periode');
    return parts.isEmpty ? 'Semua Data' : parts.join(' • ');
  }

  String get _dashboardFilterSummary {
    final List<String> parts = <String>[];
    if (_dashboardStatus != null) parts.add(_dashboardStatus!.toUpperCase());
    final String startText = _dateFormat.format(_dashboardStartDate);
    final String endText = _dateFormat.format(_dashboardEndDate);
    final bool defaultRange =
        _sameDay(_dashboardStartDate, _firstDayOfCurrentMonth) &&
            _sameDay(_dashboardEndDate, _lastDayOfCurrentMonth);
    parts.add(defaultRange ? 'Bulan Ini' : '$startText - $endText');
    return parts.join(' • ');
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _dashboardStartDate = _firstDayOfCurrentMonth;
    _dashboardEndDate = _lastDayOfCurrentMonth;
    _dashboardStream = _firestore.getMeasurements();
    _riwayatStream = _firestore.getMeasurements();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _kwhController.dispose();
    _teganganController.dispose();
    _arusController.dispose();
    _perangkatController.dispose();
    super.dispose();
  }

  double? _parse(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  // ================= CREATE =================
  Future<void> _addMeasurement() async {
    final String? uid = _auth.currentUser?.uid;
    if (uid == null) {
      _showMessage('User tidak login');
      return;
    }
    final double? kwh = _parse(_kwhController.text);
    if (kwh == null) {
      _showMessage('Isi kWh dengan angka yang valid');
      return;
    }
    final String perangkat = _perangkatController.text.trim();
    if (perangkat.isEmpty) {
      _showMessage('Nama perangkat wajib diisi');
      return;
    }

    final Measurement measurement = Measurement(
      userId: uid,
      tanggal: DateTime.now(),
      kwh: kwh,
      tegangan: _parse(_teganganController.text) ?? 0,
      arus: _parse(_arusController.text) ?? 0,
      status: _status,
      perangkat: perangkat,
    );

    try {
      await _firestore.addMeasurement(measurement);
      _clearForm();
      _showMessage('Data berhasil ditambahkan');
    } catch (e) {
      _showMessage('Gagal menambah data: $e');
    }
  }

  void _clearForm() {
    _kwhController.clear();
    _teganganController.clear();
    _arusController.clear();
    _perangkatController.clear();
    if (mounted) setState(() => _status = 'normal');
  }

  // ================= UPDATE / DELETE =================
  Future<void> _editMeasurement(Measurement m) async {
    final String? id = m.id;
    if (id == null) return;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => EditMeasurementDialog(
        measurement: m,
        onSave: (Measurement updated) async {
          try {
            await _firestore.updateMeasurement(id, updated);
            _showMessage('Data berhasil diupdate');
          } catch (e) {
            _showMessage('Gagal update data: $e');
          }
        },
      ),
    );
  }

  Future<void> _deleteMeasurement(Measurement m) async {
    final String? id = m.id;
    if (id == null) return;
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Hapus?'),
        content: const Text('Data ini akan dihapus permanen.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await _firestore.deleteMeasurement(id);
      _showMessage('Data dihapus');
    } catch (e) {
      _showMessage('Gagal menghapus data: $e');
    }
  }

  // ================= FILTER =================
  List<Measurement> _applyDashboardFilter(List<Measurement> data) {
    final DateTime start = DateTime(
      _dashboardStartDate.year,
      _dashboardStartDate.month,
      _dashboardStartDate.day,
    );
    final DateTime end = DateTime(
      _dashboardEndDate.year,
      _dashboardEndDate.month,
      _dashboardEndDate.day,
      23,
      59,
      59,
    );
    final List<Measurement> filtered = data.where((Measurement m) {
      final bool inRange = !m.tanggal.isBefore(start) && !m.tanggal.isAfter(end);
      final bool statusMatch =
          _dashboardStatus == null || m.status == _dashboardStatus;
      return inRange && statusMatch;
    }).toList();
    filtered.sort((Measurement a, Measurement b) => a.tanggal.compareTo(b.tanggal));
    return filtered;
  }

  List<Measurement> _applyRiwayatFilter(List<Measurement> data) {
    List<Measurement> result = List<Measurement>.of(data);
    if (_selectedStatus != null) {
      result = result.where((Measurement m) => m.status == _selectedStatus).toList();
    }
    if (_startDate != null) {
      final DateTime start =
          DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
      result = result.where((Measurement m) => !m.tanggal.isBefore(start)).toList();
    }
    if (_endDate != null) {
      final DateTime end = DateTime(
        _endDate!.year,
        _endDate!.month,
        _endDate!.day,
        23,
        59,
        59,
      );
      result = result.where((Measurement m) => !m.tanggal.isAfter(end)).toList();
    }
    result.sort((Measurement a, Measurement b) => b.tanggal.compareTo(a.tanggal));
    return result;
  }

  void _resetDashboardToCurrentMonth() {
    setState(() {
      _dashboardStatus = null;
      _dashboardStartDate = _firstDayOfCurrentMonth;
      _dashboardEndDate = _lastDayOfCurrentMonth;
    });
  }

  void _clearAllFilters() {
    setState(() {
      _selectedStatus = null;
      _startDate = null;
      _endDate = null;
    });
  }

  Widget _statusChip({
    required String label,
    required String value,
    required MaterialColor color,
    required String? selected,
    required ValueChanged<String?> onChanged,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected == value,
      backgroundColor: color.shade100,
      selectedColor: color.shade300,
      onSelected: (_) => onChanged(value),
    );
  }

  Widget _statusChips(String? selected, ValueChanged<String?> onChanged) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        ChoiceChip(
          label: const Text('Semua'),
          selected: selected == null,
          onSelected: (_) => onChanged(null),
        ),
        _statusChip(
          label: 'Normal',
          value: 'normal',
          color: Colors.green,
          selected: selected,
          onChanged: onChanged,
        ),
        _statusChip(
          label: 'Warning',
          value: 'warning',
          color: Colors.orange,
          selected: selected,
          onChanged: onChanged,
        ),
        _statusChip(
          label: 'Error',
          value: 'error',
          color: Colors.red,
          selected: selected,
          onChanged: onChanged,
        ),
      ],
    );
  }

  void _showDashboardFilterBottomSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) {
        String? tempStatus = _dashboardStatus;
        DateTime tempStart = _dashboardStartDate;
        DateTime tempEnd = _dashboardEndDate;

        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            Future<void> pickStartDate() async {
              final DateTime? picked = await showDatePicker(
                context: context,
                initialDate: tempStart,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setModalState(() {
                  tempStart = DateTime(picked.year, picked.month, picked.day);
                  if (tempStart.isAfter(tempEnd)) {
                    tempEnd = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
                  }
                });
              }
            }

            Future<void> pickEndDate() async {
              final DateTime? picked = await showDatePicker(
                context: context,
                initialDate: tempEnd,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setModalState(() {
                  tempEnd = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
                  if (tempEnd.isBefore(tempStart)) {
                    tempStart = DateTime(picked.year, picked.month, picked.day);
                  }
                });
              }
            }

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                24,
                24,
                24,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'Filter Dashboard',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 24),
                  const Text('Status', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  _statusChips(
                    tempStatus,
                    (String? v) => setModalState(() => tempStatus = v),
                  ),
                  const SizedBox(height: 24),
                  const Text('Periode', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: pickStartDate,
                          child: Text(_dateFormat.format(tempStart)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text('–'),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: pickEndDate,
                          child: Text(_dateFormat.format(tempEnd)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      TextButton(
                        onPressed: () {
                          setModalState(() {
                            tempStatus = null;
                            tempStart = _firstDayOfCurrentMonth;
                            tempEnd = _lastDayOfCurrentMonth;
                          });
                        },
                        child: const Text('Reset bulan ini'),
                      ),
                      FilledButton(
                        onPressed: () {
                          setState(() {
                            _dashboardStatus = tempStatus;
                            _dashboardStartDate = tempStart;
                            _dashboardEndDate = tempEnd;
                          });
                          Navigator.pop(sheetContext);
                        },
                        child: const Text('Terapkan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) {
        String? tempStatus = _selectedStatus;
        DateTime? tempStart = _startDate;
        DateTime? tempEnd = _endDate;

        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                24,
                24,
                24,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'Filter Riwayat',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 24),
                  const Text('Status', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  _statusChips(
                    tempStatus,
                    (String? v) => setModalState(() => tempStatus = v),
                  ),
                  const SizedBox(height: 24),
                  const Text('Periode', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final DateTime? picked = await showDatePicker(
                              context: context,
                              initialDate: tempStart ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              setModalState(() => tempStart = picked);
                            }
                          },
                          child: Text(
                            tempStart == null ? 'Mulai' : _dateFormat.format(tempStart!),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text('–'),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final DateTime? picked = await showDatePicker(
                              context: context,
                              initialDate: tempEnd ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              setModalState(() => tempEnd = picked);
                            }
                          },
                          child: Text(
                            tempEnd == null ? 'Selesai' : _dateFormat.format(tempEnd!),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      TextButton(
                        onPressed: () {
                          setModalState(() {
                            tempStatus = null;
                            tempStart = null;
                            tempEnd = null;
                          });
                        },
                        child: const Text('Reset di sini'),
                      ),
                      FilledButton(
                        onPressed: () {
                          setState(() {
                            _selectedStatus = tempStatus;
                            _startDate = tempStart;
                            _endDate = tempEnd;
                          });
                          Navigator.pop(sheetContext);
                        },
                        child: const Text('Terapkan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const BackToMenuButton(),
        title: const Text('Elektro Dashboard'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const <Widget>[
            Tab(icon: Icon(Icons.dashboard), text: 'Dashboard'),
            Tab(icon: Icon(Icons.history), text: 'Riwayat'),
            Tab(icon: Icon(Icons.add_circle), text: 'Tambah'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: <Widget>[
          _buildDashboardTab(),
          _buildRiwayatTab(),
          _buildTambahTab(),
        ],
      ),
    );
  }

  Widget _errorView(Object? error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Terjadi kesalahan: $error',
          style: const TextStyle(color: Colors.red),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildDashboardTab() {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Dashboard ($_dashboardFilterSummary)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_hasActiveDashboardFilter)
                TextButton.icon(
                  icon: const Icon(Icons.restart_alt, size: 18, color: Colors.redAccent),
                  label: const Text('Bulan Ini', style: TextStyle(color: Colors.redAccent)),
                  onPressed: _resetDashboardToCurrentMonth,
                ),
              TextButton.icon(
                icon: const Icon(Icons.filter_list, size: 20),
                label: const Text('Filter'),
                onPressed: _showDashboardFilterBottomSheet,
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<Measurement>>(
            stream: _dashboardStream,
            builder: (BuildContext context, AsyncSnapshot<List<Measurement>> snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) return _errorView(snapshot.error);

              final List<Measurement> measurements =
                  _applyDashboardFilter(snapshot.data ?? <Measurement>[]);

              if (measurements.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const Icon(Icons.insights_outlined, size: 72, color: Colors.grey),
                      const SizedBox(height: 16),
                      Text(
                        'Belum ada data untuk dashboard',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(color: Colors.grey.shade700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _dashboardFilterSummary,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                );
              }

              final double totalKwh =
                  measurements.fold<double>(0, (double sum, Measurement m) => sum + m.kwh);
              final double averageVoltage = measurements.fold<double>(
                      0, (double sum, Measurement m) => sum + m.tegangan) /
                  measurements.length;
              final double averageCurrent = measurements.fold<double>(
                      0, (double sum, Measurement m) => sum + m.arus) /
                  measurements.length;
              final double maxKwh = measurements
                  .fold<double>(0, (double mx, Measurement m) => math.max(mx, m.kwh));
              final double maxY = maxKwh > 0 ? maxKwh * 1.2 : 1;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Ringkasan Pemakaian',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _dashboardFilterSummary,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: Colors.grey.shade600),
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: <Widget>[
                                _buildSummaryTile(
                                  title: 'Total kWh',
                                  value: '${totalKwh.toStringAsFixed(2)} kWh',
                                  icon: Icons.bolt,
                                ),
                                _buildSummaryTile(
                                  title: 'Rata-rata Tegangan',
                                  value: '${averageVoltage.toStringAsFixed(1)} V',
                                  icon: Icons.electric_meter,
                                ),
                                _buildSummaryTile(
                                  title: 'Rata-rata Arus',
                                  value: '${averageCurrent.toStringAsFixed(2)} A',
                                  icon: Icons.power,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Grafik Pemakaian kWh',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Data ditampilkan sesuai filter dashboard.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: Colors.grey.shade600),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 280,
                              child: _buildChart(measurements, maxY),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildChart(List<Measurement> measurements, double maxY) {
    final int count = measurements.length;
    final double interval = count > 8 ? (count / 6).ceilToDouble() : 1.0;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(1, count - 1).toDouble(),
        minY: 0,
        maxY: maxY,
        gridData: const FlGridData(show: true),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: interval,
              reservedSize: 32,
              getTitlesWidget: (double value, TitleMeta meta) {
                final int index = value.toInt();
                if (index < 0 || index >= count || value != index.toDouble()) {
                  return const Text('');
                }
                final DateTime date = measurements[index].tanggal;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    DateFormat('dd/MM').format(date),
                    style: const TextStyle(fontSize: 10),
                  ),
                );
              },
            ),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 44),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: true),
        lineBarsData: <LineChartBarData>[
          LineChartBarData(
            spots: List<FlSpot>.generate(
              count,
              (int i) => FlSpot(i.toDouble(), measurements[i].kwh),
            ),
            isCurved: true,
            color: Colors.amber,
            barWidth: 3,
            dotData: const FlDotData(show: true),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryTile({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return SizedBox(
      width: 220,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Colors.amber.withValues(alpha: 0.10),
          border: Border.all(color: Colors.amber.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, color: Colors.amber.shade800),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRiwayatTab() {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Riwayat ($_filterSummary)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_hasActiveFilter)
                TextButton.icon(
                  icon: const Icon(Icons.clear, size: 18, color: Colors.redAccent),
                  label: const Text('Clear', style: TextStyle(color: Colors.redAccent)),
                  onPressed: _clearAllFilters,
                ),
              TextButton.icon(
                icon: const Icon(Icons.filter_list, size: 20),
                label: const Text('Filter'),
                onPressed: _showFilterBottomSheet,
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<Measurement>>(
            stream: _riwayatStream,
            builder: (BuildContext context, AsyncSnapshot<List<Measurement>> snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) return _errorView(snapshot.error);

              final List<Measurement> measurements =
                  _applyRiwayatFilter(snapshot.data ?? <Measurement>[]);

              if (measurements.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const Icon(Icons.filter_list_off, size: 72, color: Colors.grey),
                      const SizedBox(height: 16),
                      Text(
                        'Tidak ada data sesuai filter',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(color: Colors.grey.shade700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _filterSummary,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: Colors.grey.shade600),
                      ),
                      if (!_hasActiveFilter) ...<Widget>[
                        const SizedBox(height: 16),
                        const Text(
                          '(Belum ada pengukuran yang tercatat sama sekali)',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                itemCount: measurements.length,
                itemBuilder: (BuildContext context, int index) {
                  final Measurement m = measurements[index];
                  final Color statusColor = m.status == 'normal'
                      ? Colors.green
                      : m.status == 'warning'
                          ? Colors.orange
                          : Colors.red;
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: statusColor,
                        child: Text(
                          m.status.isEmpty ? '?' : m.status[0].toUpperCase(),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      title: Text('${m.perangkat} - ${m.kwh.toStringAsFixed(2)} kWh'),
                      subtitle: Text(DateFormat('dd MMM yyyy • HH:mm').format(m.tanggal)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            tooltip: 'Edit',
                            onPressed: () => _editMeasurement(m),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            tooltip: 'Hapus',
                            onPressed: () => _deleteMeasurement(m),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTambahTab() {
    const TextInputType numberType = TextInputType.numberWithOptions(decimal: true);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 16),
          const Icon(Icons.electric_meter_rounded, size: 100, color: Colors.amber),
          const SizedBox(height: 24),
          Text(
            'Tambah Pengukuran Baru',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          TextFormField(
            controller: _kwhController,
            decoration: const InputDecoration(
              labelText: 'kWh',
              border: OutlineInputBorder(),
            ),
            keyboardType: numberType,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _teganganController,
            decoration: const InputDecoration(
              labelText: 'Tegangan (V)',
              border: OutlineInputBorder(),
            ),
            keyboardType: numberType,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _arusController,
            decoration: const InputDecoration(
              labelText: 'Arus (A)',
              border: OutlineInputBorder(),
            ),
            keyboardType: numberType,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _perangkatController,
            decoration: const InputDecoration(
              labelText: 'Nama Perangkat',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _status,
            decoration: const InputDecoration(
              labelText: 'Status',
              border: OutlineInputBorder(),
            ),
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(value: 'normal', child: Text('Normal')),
              DropdownMenuItem<String>(value: 'warning', child: Text('Peringatan')),
              DropdownMenuItem<String>(value: 'error', child: Text('Error')),
            ],
            onChanged: (String? value) {
              if (value != null) setState(() => _status = value);
            },
          ),
          const SizedBox(height: 32),
          FilledButton.icon(
            icon: const Icon(Icons.save),
            label: const Text('Simpan Pengukuran'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            onPressed: _addMeasurement,
          ),
        ],
      ),
    );
  }
}
