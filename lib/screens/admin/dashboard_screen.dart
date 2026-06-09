import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../auth/auth_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> adminData;

  const AdminDashboardScreen({super.key, required this.adminData});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _currentIndex = 0;
  bool _isEditing = false;
  bool _isLoadingProfile = false;

  late TextEditingController _mobileController;
  late TextEditingController _passwordController;

  // Analytics state
  bool _isLoadingDashboard = true;
  Map<String, dynamic>? _dashboardData;
  Map<String, dynamic>? _companyData;
  List<dynamic> _driversList = [];

  String? _selectedDriver;
  Map<String, dynamic>? _driverData;
  bool _isLoadingDriver = false;

  String? _selectedVehicle;
  Map<String, dynamic>? _vehicleData;
  bool _isLoadingVehicle = false;

  String _driverSortFilter = 'None';

  @override
  void initState() {
    super.initState();
    _mobileController = TextEditingController(
      text: widget.adminData['mobile_number'],
    );
    _passwordController = TextEditingController(
      text: widget.adminData['password'],
    );
    _fetchDashboardData();
  }

  @override
  void dispose() {
    _mobileController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _fetchDashboardData() async {
    setState(() => _isLoadingDashboard = true);
    final email =
        widget.adminData['admin_email'] ?? widget.adminData['mobile_number'];
    try {
      final dashRes = await http.get(
        Uri.parse(
          'http://10.206.69.236:5000/api/analytics/dashboard?email=$email',
        ),
      );
      final compRes = await http.get(
        Uri.parse(
          'http://10.206.69.236:5000/api/analytics/company?email=$email',
        ),
      );
      final listRes = await http.get(
        Uri.parse(
          'http://10.206.69.236:5000/api/analytics/drivers/list?email=$email',
        ),
      );

      if (dashRes.statusCode == 200 && compRes.statusCode == 200) {
        setState(() {
          _dashboardData = jsonDecode(dashRes.body);
          _companyData = jsonDecode(compRes.body);
          if (listRes.statusCode == 200) {
            _driversList = jsonDecode(listRes.body)['drivers'] ?? [];
          }
        });
      }
    } catch (e) {
      debugPrint("Error fetching dashboard data: $e");
    } finally {
      setState(() => _isLoadingDashboard = false);
    }
  }

  Future<void> _fetchDriverData(String driverId) async {
    setState(() => _isLoadingDriver = true);
    final email = widget.adminData['mobile_number'];
    try {
      final res = await http.get(
        Uri.parse(
          'http://10.206.69.236:5000/api/analytics/driver/$driverId?email=$email',
        ),
      );
      if (res.statusCode == 200) {
        setState(() {
          _driverData = jsonDecode(res.body);
          // Auto-select the first vehicle associated with this driver
          final driverVehicles = _driverData!['vehicles'] as List?;
          if (driverVehicles != null && driverVehicles.isNotEmpty) {
            _selectedVehicle = driverVehicles.first.toString();
            _fetchVehicleData(_selectedVehicle!);
          }
        });
      }
    } catch (e) {
      debugPrint("Error fetching driver data: $e");
    } finally {
      setState(() => _isLoadingDriver = false);
    }
  }

  Future<void> _fetchVehicleData(String vehicleId) async {
    setState(() => _isLoadingVehicle = true);
    final email = widget.adminData['mobile_number'];
    try {
      final res = await http.get(
        Uri.parse(
          'http://10.206.69.236:5000/api/analytics/vehicle/$vehicleId?email=$email',
        ),
      );
      if (res.statusCode == 200) {
        setState(() {
          _vehicleData = jsonDecode(res.body);
        });
      }
    } catch (e) {
      debugPrint("Error fetching vehicle data: $e");
    } finally {
      setState(() => _isLoadingVehicle = false);
    }
  }

  Future<void> _updateProfile() async {
    final mobile = _mobileController.text.trim();
    final password = _passwordController.text;

    if (mobile.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please fill all fields')));
      return;
    }

    setState(() {
      _isLoadingProfile = true;
    });

    try {
      await Supabase.instance.client
          .from('admins')
          .update({'mobile_number': mobile, 'password': password})
          .eq('id', widget.adminData['id']);

      if (!mounted) return;

      setState(() {
        _isEditing = false;
        widget.adminData['mobile_number'] = mobile;
        widget.adminData['password'] = password;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Admin Profile updated successfully!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingProfile = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F7FA),
        primaryColor: const Color(0xFF0056FF),
        colorScheme: const ColorScheme.light(primary: Color(0xFF0056FF)),
        textTheme: GoogleFonts.interTextTheme(),
      ),
      child: Scaffold(
                body: SafeArea(
          child: _currentIndex == 0
              ? _buildDriverScreen()
              : _currentIndex == 1
                  ? _buildVehicleScreen()
                  : _currentIndex == 2
                      ? _buildCompanyScreen()
                      : _buildProfileScreen(),
        ),
        bottomNavigationBar: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          backgroundColor: Colors.white,
          selectedItemColor: const Color(0xFF0056FF),
          unselectedItemColor: Colors.grey.shade400,
          elevation: 16,
                    items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.people_alt),
              label: 'Driver',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.directions_car),
              label: 'Vehicle',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.business),
              label: 'Company',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }

    Widget _buildDriverScreen() {
    if (_isLoadingDashboard) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_dashboardData == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('No data found for this admin.'),
            TextButton(
              onPressed: _fetchDashboardData,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    
    final drivers = (_dashboardData!['drivers'] as List)
        .map((e) => e.toString())
        .toList();
    final vehicles = (_dashboardData!['vehicles'] as List)
        .map((e) => e.toString())
        .toList();

    return RefreshIndicator(
      onRefresh: _fetchDashboardData,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Driver Analysis',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.black87),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      hint: const Text('Select a Driver'),
                      value: _selectedDriver,
                      items: drivers.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
                      onChanged: (v) {
                        setState(() {
                          _selectedDriver = v;
                          if (v != null && v.startsWith('D')) {
                            final numPart = v.substring(1);
                            final expectedVehicle = 'EV$numPart';
                            final vehicleList = _dashboardData!['vehicles'] as List;
                            if (!vehicleList.contains(expectedVehicle)) {
                              vehicleList.add(expectedVehicle);
                            }
                            _selectedVehicle = expectedVehicle;
                            _fetchVehicleData(expectedVehicle);
                          }
                        });
                        if (v != null) _fetchDriverData(v);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _buildDriverMetrics(),
                const SizedBox(height: 40),
                _buildDriversTable(),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVehicleScreen() {
    if (_isLoadingDashboard) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_dashboardData == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('No data found for this admin.'),
            TextButton(
              onPressed: _fetchDashboardData,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    
    final drivers = (_dashboardData!['drivers'] as List)
        .map((e) => e.toString())
        .toList();
    final vehicles = (_dashboardData!['vehicles'] as List)
        .map((e) => e.toString())
        .toList();

    return RefreshIndicator(
      onRefresh: _fetchDashboardData,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Vehicle Analysis',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.black87),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      hint: Text(
                        _selectedDriver != null
                            ? 'EV${_selectedDriver!.substring(1)}'
                            : 'Select a Vehicle',
                      ),
                      value: _selectedVehicle,
                      items: vehicles.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                      onChanged: (v) {
                        setState(() {
                          _selectedVehicle = v;
                        });
                        if (v != null) _fetchVehicleData(v);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _buildVehicleMetrics(),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompanyScreen() {
    if (_isLoadingDashboard) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_dashboardData == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('No data found for this admin.'),
            TextButton(
              onPressed: _fetchDashboardData,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    
    final drivers = (_dashboardData!['drivers'] as List)
        .map((e) => e.toString())
        .toList();
    final vehicles = (_dashboardData!['vehicles'] as List)
        .map((e) => e.toString())
        .toList();

    return RefreshIndicator(
      onRefresh: _fetchDashboardData,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Company Dashboard',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.black87),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(child: _buildMetricCard('Active Drivers', _dashboardData!['active_drivers'].toString(), Icons.people_alt, Colors.blue)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildMetricCard('Active Vehicles', _dashboardData!['active_vehicles'].toString(), Icons.directions_car, Colors.green)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _buildMetricCard('Charging Now', _dashboardData!['charging_vehicles'].toString(), Icons.ev_station, Colors.orange)),
                    const SizedBox(width: 12),
                    Expanded(child: _buildMetricCard('Total Fleet', _dashboardData!['total_vehicles'].toString(), Icons.electric_car, Colors.purple)),
                  ],
                ),
                const SizedBox(height: 32),
                const Text(
                  'Company Performance',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                _buildCompanyMetrics(),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

Widget _buildMetricCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDriversTable() {
    if (_driversList.isEmpty) return const SizedBox();

    List<dynamic> sortedList = List.from(_driversList);
    if (_driverSortFilter == 'Highest Violations') {
      sortedList.sort((a, b) => (b['overspeed_count'] ?? 0).compareTo(a['overspeed_count'] ?? 0));
    } else if (_driverSortFilter == 'Highest Income') {
      sortedList.sort((a, b) => (b['total_income'] ?? 0).compareTo(a['total_income'] ?? 0));
    } else if (_driverSortFilter == 'Lowest Safety Score') {
      sortedList.sort((a, b) => (a['safety_score'] ?? 100).compareTo(b['safety_score'] ?? 100));
    } else if (_driverSortFilter == 'Driver ID') {
      sortedList.sort((a, b) => (a['driver_id'] ?? '').toString().compareTo((b['driver_id'] ?? '').toString()));
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Driver List & Performance',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                DropdownButton<String>(
                  value: _driverSortFilter,
                  items: ['None', 'Driver ID', 'Highest Violations', 'Highest Income', 'Lowest Safety Score']
                      .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _driverSortFilter = v);
                  },
                ),
              ],
            ),
          ),
          if (_driverSortFilter != 'None' && _driverSortFilter != 'Driver ID')
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: _buildDriverFilterChart(sortedList),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(Colors.grey.shade50),
              columns: const [
                DataColumn(
                  label: Text(
                    'Driver ID',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Safety Score',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Violations',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Total Distance',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Income Generated',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Total Expense',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
              rows: sortedList.map((driver) {
                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            driver['driver_id']?.toString() ?? 'N/A',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0056FF),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            '${driver['safety_score']?.toStringAsFixed(1) ?? '0'} / 100',
                          ),
                        ),
                        DataCell(
                          Text(
                            '${driver['overspeed_count'] ?? 0}',
                            style: TextStyle(
                              color: Colors.orange.shade800,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            '${driver['total_distance']?.toStringAsFixed(0) ?? '0'} km',
                          ),
                        ),
                        DataCell(
                          Text(
                            '\$${driver['total_income']?.toStringAsFixed(2) ?? '0'}',
                            style: TextStyle(
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            '\$${driver['total_expense']?.toStringAsFixed(2) ?? '0'}',
                            style: TextStyle(color: Colors.red.shade500),
                          ),
                        ),
                      ],
                    );
                  })
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDriverFilterChart(List<dynamic> sortedList) {
    List<BarChartGroupData> groups = [];
    List<String> labels = [];
    double maxVal = 0;

    for (int i = 0; i < sortedList.length; i++) {
      final d = sortedList[i];
      double val = 0;
      if (_driverSortFilter == 'Highest Violations') val = (d['overspeed_count'] ?? 0).toDouble();
      else if (_driverSortFilter == 'Highest Income') val = (d['total_income'] ?? 0).toDouble();
      else if (_driverSortFilter == 'Lowest Safety Score') val = (d['safety_score'] ?? 0).toDouble();

      if (val > maxVal) maxVal = val;
      
      groups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: val,
              color: _driverSortFilter == 'Highest Income' ? Colors.green : (_driverSortFilter == 'Highest Violations' ? Colors.orange : Colors.blue),
              width: 16,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ],
        )
      );
      labels.add((d['driver_id'] ?? '').toString());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$_driverSortFilter Overview',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 200,
          width: double.infinity,
          child: _buildBarChart(groups, labels, maxVal),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildCompanyMetrics() {
    if (_companyData == null) return const SizedBox();
    final months = _companyData!['monthly_performance'] as List;
    if (months.isEmpty)
      return const Text(
        'No data for that driver in admin',
        style: TextStyle(color: Colors.grey),
      );

    List<FlSpot> revenueSpots = [];
    List<FlSpot> expenseSpots = [];
    List<String> monthLabels = [];

    for (int i = 0; i < months.length; i++) {
      final m = months[i];
      revenueSpots.add(FlSpot(i.toDouble(), m['revenue'].toDouble()));
      expenseSpots.add(FlSpot(i.toDouble(), m['expense'].toDouble()));
      monthLabels.add(
        m['month'].toString().split('-').last,
      ); // just take the month number or short name
    }

    double maxVal = 0;
    for (var spot in revenueSpots) {
      if (spot.y > maxVal) maxVal = spot.y;
    }
    for (var spot in expenseSpots) {
      if (spot.y > maxVal) maxVal = spot.y;
    }

    return Container(
      height: 300,
      padding: const EdgeInsets.fromLTRB(16, 24, 24, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: const BoxDecoration(
                  color: Colors.green,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              const Text('Revenue', style: TextStyle(fontSize: 12)),
              const SizedBox(width: 16),
              Container(
                width: 12,
                height: 12,
                decoration: const BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              const Text('Expense', style: TextStyle(fontSize: 12)),
            ],
          ),
          const SizedBox(height: 24),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                titlesData: FlTitlesData(
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        int index = value.toInt();
                        if (index >= 0 && index < monthLabels.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              monthLabels[index],
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          );
                        }
                        return const Text('');
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          '\$${(value / 1000).toStringAsFixed(1)}k',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.grey,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: (months.length - 1).toDouble(),
                minY: 0,
                maxY: maxVal * 1.2,
                lineBarsData: [
                  LineChartBarData(
                    spots: revenueSpots,
                    isCurved: true,
                    color: Colors.green,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: Colors.green.withValues(alpha: 0.1),
                    ),
                  ),
                  LineChartBarData(
                    spots: expenseSpots,
                    isCurved: true,
                    color: Colors.red,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: Colors.red.withValues(alpha: 0.1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDriverMetrics() {
    if (_isLoadingDriver)
      return const Center(child: CircularProgressIndicator());
    if (_driverData == null) return const SizedBox();

    final monthlyStats = _driverData!['monthly_stats'] as List?;
    if (monthlyStats == null || monthlyStats.isEmpty) return const Text('No driver data available');

    final financials = _driverData!['financials'] as Map<String, dynamic>;
    final roadTypes = _driverData!['road_types'] as List;

    List<FlSpot> overspeedSpots = [];
    List<FlSpot> distanceSpots = [];
    List<BarChartGroupData> energyBars = [];
    List<String> monthLabels = [];
    double maxOverspeed = 0;
    double maxDistance = 0;
    double maxEnergy = 0;

    for (int i = 0; i < monthlyStats.length; i++) {
      final d = monthlyStats[i];
      monthLabels.add(d['month'].toString().split('-').last);
      
      final oCount = (d['overspeed_count'] as num).toDouble();
      if (oCount > maxOverspeed) maxOverspeed = oCount;
      overspeedSpots.add(FlSpot(i.toDouble(), oCount));

      final dist = (d['distance'] as num).toDouble();
      if (dist > maxDistance) maxDistance = dist;
      distanceSpots.add(FlSpot(i.toDouble(), dist));

      final energy = (d['energy'] as num).toDouble();
      if (energy > maxEnergy) maxEnergy = energy;
      energyBars.add(
        BarChartGroupData(
          x: i,
          barRods: [BarChartRodData(toY: energy, color: Colors.blueAccent, width: 14, borderRadius: const BorderRadius.vertical(top: Radius.circular(4)))],
        ),
      );
    }

    final income = (financials['income'] as num).toDouble();
    final expense = (financials['expense'] as num).toDouble();
    
    final bool isMobile = MediaQuery.of(context).size.width < 800;

    Widget buildResponsiveRow(Widget child1, Widget child2) {
      if (isMobile) {
        return Column(
          children: [
            child1,
            const SizedBox(height: 16),
            child2,
          ],
        );
      } else {
        return Row(
          children: [
            Expanded(child: child1),
            const SizedBox(width: 16),
            Expanded(child: child2),
          ],
        );
      }
    }

    return Column(
      children: [
        buildResponsiveRow(
          _buildChartContainer('Violations (Overspeed)', _buildLineChart(overspeedSpots, monthLabels, maxOverspeed, Colors.redAccent)),
          _buildChartContainer('Distance Travelled (km)', _buildLineChart(distanceSpots, monthLabels, maxDistance, Colors.teal)),
        ),
        const SizedBox(height: 16),
        buildResponsiveRow(
          _buildChartContainer('Energy Consumed (kWh)', _buildBarChart(energyBars, monthLabels, maxEnergy)),
          _buildChartContainer('Financials (Income vs Expense)', _buildPieChart([
            PieChartSectionData(value: income, color: Colors.green, title: 'Inc', radius: 60, titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
            PieChartSectionData(value: expense, color: Colors.redAccent, title: 'Exp', radius: 60, titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
          ])),
        ),
        const SizedBox(height: 16),
        buildResponsiveRow(
          _buildChartContainer('Road Type Distribution', _buildPieChart(
            roadTypes.map((rt) {
              final name = rt['type'].toString();
              final count = (rt['count'] as num).toDouble();
              Color c = Colors.orange;
              if (name == 'Highway') c = Colors.blue;
              if (name == 'City') c = Colors.purple;
              return PieChartSectionData(value: count, color: c, title: name, radius: 60, titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white));
            }).toList()
          )),
          isMobile ? const SizedBox() : const SizedBox(), // Placeholder for web alignment
        ),
      ],
    );
  }

  Widget _buildChartContainer(String title, Widget chart) {
    return Container(
      height: 250,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          Expanded(child: chart),
        ],
      ),
    );
  }

  Widget _buildLineChart(List<FlSpot> spots, List<String> monthLabels, double maxY, Color color) {
    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (v, m) {
            int idx = v.toInt();
            if (idx >= 0 && idx < monthLabels.length) return Padding(padding: const EdgeInsets.only(top: 8.0), child: Text(monthLabels[idx], style: const TextStyle(fontSize: 10, color: Colors.grey)));
            return const Text('');
          })),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        minX: 0, 
        maxX: math.max(1.0, (monthLabels.length - 1).toDouble()), 
        minY: 0, 
        maxY: maxY == 0 ? 5 : maxY * 1.2,
        lineBarsData: [
          LineChartBarData(
            spots: spots, 
            isCurved: true, 
            color: color, 
            barWidth: 3, 
            isStrokeCapRound: true, 
            belowBarData: BarAreaData(
              show: true, 
              color: color.withValues(alpha: 0.1),
            )
          ),
        ],
      ),
    );
  }

  Widget _buildBarChart(List<BarChartGroupData> groups, List<String> monthLabels, double maxY) {
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY == 0 ? 5 : maxY * 1.2,
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (v, m) {
            int idx = v.toInt();
            if (idx >= 0 && idx < monthLabels.length) return Padding(padding: const EdgeInsets.only(top: 8.0), child: Text(monthLabels[idx], style: const TextStyle(fontSize: 10, color: Colors.grey)));
            return const Text('');
          })),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barGroups: groups,
      ),
    );
  }

  Widget _buildPieChart(List<PieChartSectionData> sections) {
    return PieChart(
      PieChartData(
        sectionsSpace: 2,
        centerSpaceRadius: 40,
        sections: sections,
      ),
    );
  }

  Widget _buildVehicleMetrics() {
    if (_isLoadingVehicle)
      return const Center(child: CircularProgressIndicator());
    if (_vehicleData == null) return const SizedBox();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Performance: ${_vehicleData!['vehicle_id']}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          _buildVehicleStatRow('Charging Sessions', _vehicleData!['charging_sessions'].toString(), Icons.ev_station, Colors.blue),
          _buildVehicleStatRow('Total Passengers', _vehicleData!['total_passengers'].toString(), Icons.people, Colors.purple),
          _buildVehicleStatRow('Workshop Visits', _vehicleData!['workshop_visits'].toString(), Icons.build, Colors.orange),
          _buildVehicleStatRow('Total Expense', '\$${(_vehicleData!['total_expense'] as num).toStringAsFixed(2)}', Icons.attach_money, Colors.red),
          _buildVehicleStatRow('Overspeed Instances', _vehicleData!['overspeed_instances'].toString(), Icons.speed, Colors.redAccent),
          const SizedBox(height: 32),
          if (_vehicleData!['monthly_stats'] != null && (_vehicleData!['monthly_stats'] as List).isNotEmpty)
            _buildVehicleCharts(_vehicleData!['monthly_stats'] as List),
        ],
      ),
    );
  }

  Widget _buildVehicleCharts(List<dynamic> monthlyStats) {
    List<FlSpot> expenseSpots = [];
    List<String> labels = [];
    double maxExpense = 0;

    for (int i = 0; i < monthlyStats.length; i++) {
      final stat = monthlyStats[i];
      final expense = (stat['expense'] as num).toDouble();
      expenseSpots.add(FlSpot(i.toDouble(), expense));
      labels.add(stat['month'].toString());
      if (expense > maxExpense) maxExpense = expense;
    }

    return _buildChartContainer('Monthly Expense (\$) - Last 3 Months', _buildLineChart(expenseSpots, labels, maxExpense, Colors.redAccent));
  }

  Widget _buildVehicleStatRow(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileScreen() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Admin Profile',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _isEditing = !_isEditing;
                        if (!_isEditing) {
                          _mobileController.text =
                              widget.adminData['mobile_number'];
                          _passwordController.text =
                              widget.adminData['password'];
                        }
                      });
                    },
                    icon: Icon(_isEditing ? Icons.close : Icons.edit_rounded),
                    color: const Color(0xFF0056FF),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              _buildEditableField(
                'Email / ID',
                _mobileController,
                Icons.email_outlined,
              ),
              const SizedBox(height: 16),
              _buildEditableField(
                'Password',
                _passwordController,
                Icons.lock_outline,
                isPassword: true,
              ),

              const SizedBox(height: 40),

              if (_isEditing)
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _isLoadingProfile ? null : _updateProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0056FF),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: _isLoadingProfile
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Save Changes',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.clear();
                      if (!mounted) return;
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AuthScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.logout_rounded, size: 20),
                    label: const Text(
                      'Logout',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade50,
                      foregroundColor: Colors.red.shade600,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditableField(
    String hint,
    TextEditingController controller,
    IconData icon, {
    bool isPassword = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _isEditing ? Colors.white : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _isEditing ? Colors.blue.shade300 : Colors.grey.shade200,
        ),
      ),
      child: TextField(
        controller: controller,
        enabled: _isEditing,
        obscureText: isPassword && !_isEditing,
        decoration: InputDecoration(
          labelText: hint,
          labelStyle: TextStyle(color: Colors.grey.shade600),
          prefixIcon: Icon(icon, color: Colors.grey.shade400, size: 22),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
        ),
      ),
    );
  }
}
