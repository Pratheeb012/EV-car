import sys

NEW_CODE = """  Widget _buildDriverMetrics() {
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
  }"""

with open(r'e:\EV-car\lib\screens\admin\dashboard_screen.dart', 'r', encoding='utf-8') as f:
    content = f.read()

start_idx = content.find('  Widget _buildDriverMetrics() {')
end_idx = content.find('  Widget _buildChartContainer(String title, Widget chart) {')

if start_idx != -1 and end_idx != -1:
    new_content = content[:start_idx] + NEW_CODE + '\n\n' + content[end_idx:]
    
    # Also fix the Vehicle Expense decimal issue
    new_content = new_content.replace("'\\$${_vehicleData!['total_expense']}'", "'\\$${(_vehicleData!['total_expense'] as num).toStringAsFixed(2)}'")
    
    with open(r'e:\EV-car\lib\screens\admin\dashboard_screen.dart', 'w', encoding='utf-8') as f:
        f.write(new_content)
    print("Successfully replaced.")
else:
    print("Could not find the function boundaries.")
