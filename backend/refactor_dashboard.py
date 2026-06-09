import re
import sys

def main():
    file_path = r"e:\EV-car\lib\screens\admin\dashboard_screen.dart"
    with open(file_path, "r", encoding="utf-8") as f:
        content = f.read()

    # Update BottomNavigationBarItems
    items_replacement = """          items: const [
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
          ],"""
    content = re.sub(r"items: const \[\s*BottomNavigationBarItem\(\s*icon: Icon\(Icons\.dashboard_rounded\),\s*label: 'Dashboard',\s*\),\s*BottomNavigationBarItem\(\s*icon: Icon\(Icons\.person_rounded\),\s*label: 'Profile',\s*\),\s*\],", items_replacement, content)

    # Update Scaffold body
    body_replacement = """        body: SafeArea(
          child: _currentIndex == 0
              ? _buildDriverScreen()
              : _currentIndex == 1
                  ? _buildVehicleScreen()
                  : _currentIndex == 2
                      ? _buildCompanyScreen()
                      : _buildProfileScreen(),
        ),"""
    content = re.sub(r"body: SafeArea\(\s*child: _currentIndex == 0\s*\?\s*_buildDashboardScreen\(\)\s*:\s*_buildProfileScreen\(\),\s*\),", body_replacement, content)

    # We need to create the 3 new methods based on _buildDashboardScreen
    # First, let's remove _buildDashboardScreen
    dashboard_screen_regex = re.compile(r"Widget _buildDashboardScreen\(\) \{.*?(?=Widget _buildMetricCard)", re.DOTALL)
    
    # We will replace it with _buildDriverScreen, _buildVehicleScreen, _buildCompanyScreen
    
    # Common loading state check
    loading_check = """    if (_isLoadingDashboard) {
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
        .toList();"""

    # Driver Screen
    driver_screen = f"""  Widget _buildDriverScreen() {{
{loading_check}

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
                      onChanged: (v) {{
                        setState(() {{
                          _selectedDriver = v;
                          if (v != null && v.startsWith('D')) {{
                            final numPart = v.substring(1);
                            final expectedVehicle = 'EV$numPart';
                            final vehicleList = _dashboardData!['vehicles'] as List;
                            if (!vehicleList.contains(expectedVehicle)) {{
                              vehicleList.add(expectedVehicle);
                            }}
                            _selectedVehicle = expectedVehicle;
                            _fetchVehicleData(expectedVehicle);
                          }}
                        }});
                        if (v != null) _fetchDriverData(v);
                      }},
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
  }}
"""

    vehicle_screen = f"""  Widget _buildVehicleScreen() {{
{loading_check}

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
                            ? 'EV${{_selectedDriver!.substring(1)}}'
                            : 'Select a Vehicle',
                      ),
                      value: _selectedVehicle,
                      items: vehicles.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                      onChanged: (v) {{
                        setState(() {{
                          _selectedVehicle = v;
                        }});
                        if (v != null) _fetchVehicleData(v);
                      }},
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
  }}
"""

    company_screen = f"""  Widget _buildCompanyScreen() {{
{loading_check}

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
  }}
"""

    new_screens = driver_screen + "\n" + vehicle_screen + "\n" + company_screen + "\n"
    content = dashboard_screen_regex.sub(new_screens, content)

    # I also need to update _buildVehicleMetrics to include a chart!
    # Let's see what I can do. Right now _buildVehicleMetrics has a Column with Text and _buildVehicleStatRow
    # I can append some charts below it.
    
    chart_replacement = """        crossAxisAlignment: CrossAxisAlignment.start,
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
  }"""
    
    # Need to properly inject this into _buildVehicleMetrics
    content = re.sub(r"        crossAxisAlignment: CrossAxisAlignment\.start,\s*children: \[\s*Text\(\s*'Performance: \$\{\_vehicleData!\['vehicle_id'\]\}',\s*style: const TextStyle\(fontSize: 16, fontWeight: FontWeight\.w600\),\s*\).*?\]\,\s*\)\,\s*\)\;\s*\}", chart_replacement, content, flags=re.DOTALL)

    with open(file_path, "w", encoding="utf-8") as f:
        f.write(content)
        
    print("Dashboard refactored successfully.")

if __name__ == "__main__":
    main()
