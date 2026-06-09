import pandas as pd
from flask import Blueprint, request, jsonify

analytics_bp = Blueprint('analytics', __name__)

DATASET_PATH = 'ev_fleet_dataset_weather.csv'

# Load the dataset
try:
    df = pd.read_csv(DATASET_PATH)
    df['Timestamp'] = pd.to_datetime(df['Timestamp'])
    df['Month'] = df['Timestamp'].dt.to_period('M').astype(str)
except Exception as e:
    print(f"Failed to load dataset: {e}")
    df = pd.DataFrame()

import os
from supabase import create_client, Client

SUPABASE_URL = os.environ.get("SUPABASE_URL", "https://kldsshdoiivclyecwuat.supabase.co")
SUPABASE_KEY = os.environ.get("SUPABASE_KEY", "sb_publishable_BpvIl53h19C2jShT_RqEiQ_2Wg0CMpc")
supabase: Client = create_client(SUPABASE_URL, SUPABASE_KEY)

def get_admin_id(email):
    try:
        # Fetch from supabase admins table using admin_email
        res = supabase.table("admins").select("admin_id").eq("admin_email", email).execute()
        if res.data and len(res.data) > 0:
            return res.data[0]['admin_id']
    except Exception as e:
        print(f"Error fetching admin ID for {email}: {e}")
    # Fallback
    return 'A011'

@analytics_bp.route('/dashboard', methods=['GET'])
def get_dashboard():
    email = request.args.get('email', '')
    admin_id = get_admin_id(email)
    
    try:
        # Active drivers from drivers table
        drivers_res = supabase.table("drivers").select("driver_id").eq("admin_id", admin_id).execute()
        assigned_drivers = drivers_res.data
        active_drivers = len(assigned_drivers)
        drivers_list = [d.get('driver_id') for d in assigned_drivers if d.get('driver_id')]
        
        # Vehicle and status data from driver_stats
        stats_res = supabase.table("driver_stats").select("vehicle_id, vehicle_status").eq("admin_id", admin_id).execute()
        
        vehicles_set = set()
        active_vehicles_set = set()
        charging_vehicles_set = set()
        
        for row in stats_res.data:
            vid = row.get('vehicle_id')
            if vid:
                vehicles_set.add(vid)
                status = row.get('vehicle_status', '')
                if status == 'Running':
                    active_vehicles_set.add(vid)
                elif status == 'Charging':
                    charging_vehicles_set.add(vid)
                    
        return jsonify({
            "active_drivers": active_drivers,
            "active_vehicles": len(active_vehicles_set),
            "charging_vehicles": len(charging_vehicles_set),
            "total_vehicles": len(vehicles_set),
            "drivers": drivers_list,
            "vehicles": list(vehicles_set)
        })
    except Exception as e:
        print(f"Error fetching dashboard data: {e}")
        return jsonify({"error": "Failed to fetch dashboard data"}), 500

@analytics_bp.route('/company', methods=['GET'])
def get_company_metrics():
    email = request.args.get('email', '')
    admin_id = get_admin_id(email)
    
    result = []
    try:
        # Fetch stats directly from driver_stats table
        stats_res = supabase.table("driver_stats").select("*").eq("admin_id", admin_id).execute()
        
        # Aggregate stats since the table now contains raw time-series rows
        # We will group by driver_id and sum expense and revenue
        stats_dict = {}
        for row in stats_res.data:
            raw_d_id = str(row.get('driver_id', 'Unknown'))
            if raw_d_id.isdigit():
                d_id = f"D{int(raw_d_id):03d}"
            elif raw_d_id != 'Unknown':
                d_id = raw_d_id if raw_d_id.startswith('D') else f"D{raw_d_id}"
            else:
                d_id = 'Unknown'
                
            if d_id not in stats_dict:
                stats_dict[d_id] = {'expense': 0.0, 'revenue': 0.0}
            stats_dict[d_id]['expense'] += float(row.get('total_expense', 0.0))
            stats_dict[d_id]['revenue'] += float(row.get('income_generated', 0.0))
        
        # We will use driver_id as the 'month' label for the chart so it plots per driver
        for d_id, aggs in stats_dict.items():
            result.append({
                "month": d_id,
                "expense": aggs['expense'],
                "revenue": aggs['revenue'],
                "breakdowns": 0
            })
            
    except Exception as e:
        print(f"Error fetching company metrics: {e}")
        
    return jsonify({"monthly_performance": result})

@analytics_bp.route('/vehicle/<vehicle_id>', methods=['GET'])
def get_vehicle_metrics(vehicle_id):
    email = request.args.get('email', '')
    admin_id = get_admin_id(email)
    
    try:
        res = supabase.table("driver_stats").select("*").eq("admin_id", admin_id).eq("vehicle_id", vehicle_id).execute()
        if not res.data:
            return jsonify({"error": "Vehicle not found"}), 404
            
        charging_count = 0
        total_passengers = 0
        workshop_visits = 0
        total_expense = 0.0
        overspeed_count = 0
        
        monthly_data = {}
        for row in res.data:
            if row.get('charging_status') == 'Yes':
                charging_count += 1
            total_passengers += int(row.get('passenger_count', 0))
            if row.get('workshop_visit') == 'Yes':
                workshop_visits += 1
            total_expense += float(row.get('total_expense', 0.0))
            if row.get('overspeed') == 'Yes':
                overspeed_count += 1
                
            date_str = row.get('date', '')
            if len(date_str) >= 10:
                month = date_str[:10] # YYYY-MM-DD
                if month not in monthly_data:
                    monthly_data[month] = {
                        'expense': 0.0,
                        'charging': 0,
                        'passengers': 0
                    }
                monthly_data[month]['expense'] += float(row.get('total_expense', 0.0))
                if row.get('charging_status') == 'Yes':
                    monthly_data[month]['charging'] += 1
                monthly_data[month]['passengers'] += int(row.get('passenger_count', 0))

        monthly_list = []
        for m, stats in monthly_data.items():
            monthly_list.append({
                "month": m,
                "expense": round(stats['expense'], 2),
                "charging": stats['charging'],
                "passengers": stats['passengers']
            })
        monthly_list = sorted(monthly_list, key=lambda x: x['month'])

        return jsonify({
            "vehicle_id": vehicle_id,
            "charging_sessions": charging_count,
            "total_passengers": total_passengers,
            "workshop_visits": workshop_visits,
            "total_expense": total_expense,
            "overspeed_instances": overspeed_count,
            "monthly_stats": monthly_list
        })
    except Exception as e:
        print(f"Error fetching vehicle metrics: {e}")
        return jsonify({"error": "Failed to fetch vehicle metrics"}), 500

@analytics_bp.route('/driver/<driver_id>', methods=['GET'])
def get_driver_metrics(driver_id):
    email = request.args.get('email', '')
    admin_id = get_admin_id(email)
    
    try:
        res = supabase.table("driver_stats").select("*").eq("admin_id", admin_id).eq("driver_id", driver_id).execute()
        if not res.data:
            return jsonify({"error": "Driver not found"}), 404
            
        driver_vehicles = list(set([row.get('vehicle_id') for row in res.data if row.get('vehicle_id')]))
        
        # Month wise stats and overall aggregations
        monthly_data = {}
        total_income = 0.0
        total_expense = 0.0
        road_types = {}
        
        for row in res.data:
            date_str = row.get('date', '')
            # Aggregate income/expense
            total_income += float(row.get('income_generated', 0.0))
            total_expense += float(row.get('total_expense', 0.0))
            
            # Aggregate Road Type
            r_type = row.get('road_type', 'Unknown')
            road_types[r_type] = road_types.get(r_type, 0) + 1
            
            if len(date_str) >= 10:
                month = date_str[:10] # YYYY-MM-DD
                if month not in monthly_data:
                    monthly_data[month] = {
                        'overspeed': 0,
                        'distance': 0.0,
                        'energy': 0.0
                    }
                
                if row.get('overspeed') == 'Yes':
                    monthly_data[month]['overspeed'] += 1
                
                monthly_data[month]['distance'] += float(row.get('distance_travelled_km', 0.0))
                monthly_data[month]['energy'] += float(row.get('energy_consumed_kwh', 0.0))
                    
        monthly_list = []
        for m, stats in monthly_data.items():
            monthly_list.append({
                "month": m, 
                "overspeed_count": stats['overspeed'],
                "distance": round(stats['distance'], 2),
                "energy": round(stats['energy'], 2)
            })
            
        # Sort by month
        monthly_list = sorted(monthly_list, key=lambda x: x['month'])
        
        road_type_list = [{"type": k, "count": v} for k, v in road_types.items()]
        
        return jsonify({
            "driver_id": driver_id,
            "vehicles": driver_vehicles,
            "monthly_stats": monthly_list,
            "financials": {
                "income": round(total_income, 2),
                "expense": round(total_expense, 2)
            },
            "road_types": road_type_list
        })
    except Exception as e:
        print(f"Error fetching driver metrics: {e}")
        return jsonify({"error": "Failed to fetch driver metrics"}), 500

@analytics_bp.route('/drivers/list', methods=['GET'])
def get_drivers_list():
    email = request.args.get('email', '')
    admin_id = get_admin_id(email)
    
    result = []
    
    # Fetch drivers assigned to this admin from Supabase
    try:
        users_res = supabase.table("drivers").select("*").eq("admin_id", admin_id).execute()
        assigned_drivers = users_res.data
        
        # We can also fetch the aggregated stats from driver_stats if they exist
        stats_res = supabase.table("driver_stats").select("*").eq("admin_id", admin_id).execute()
        
        # Convert stats list to a dictionary for quick lookup by driver_id (if we used users id as driver_id or mapped it)
        # Assuming the driver_id in driver_stats matches the id in users table or we fallback
        # Let's just create a mock if they don't have stats yet
        
        # Aggregate stats since it's raw time-series data
        stats_dict = {}
        for s in stats_res.data:
            raw_d_id = str(s.get('driver_id', ''))
            # Format raw integer '1' to 'D001' to match drivers table
            if raw_d_id.isdigit():
                d_id = f"D{int(raw_d_id):03d}"
            else:
                d_id = raw_d_id if raw_d_id.startswith('D') else f"D{raw_d_id}"
                
            if d_id not in stats_dict:
                stats_dict[d_id] = {
                    'total_expense': 0.0, 
                    'income_generated': 0.0, 
                    'distance_travelled_km': 0.0, 
                    'overspeed_count': 0,
                    'total_records': 0
                }
            stats_dict[d_id]['total_expense'] += float(s.get('total_expense', 0.0))
            stats_dict[d_id]['income_generated'] += float(s.get('income_generated', 0.0))
            stats_dict[d_id]['distance_travelled_km'] += float(s.get('distance_travelled_km', 0.0))
            stats_dict[d_id]['total_records'] += 1
            if s.get('overspeed') == 'Yes':
                stats_dict[d_id]['overspeed_count'] += 1
        
        for user in assigned_drivers:
            d_id = str(user.get('driver_id', ''))
            user_stats = stats_dict.get(d_id, {})
            
            # Calculate safety score based on overspeed
            avg_safety = 100.0
            if user_stats.get('total_records', 0) > 0:
                overspeed_penalty = (user_stats['overspeed_count'] / user_stats['total_records']) * 100
                avg_safety = max(0.0, 100.0 - overspeed_penalty)
            
            result.append({
                "driver_id": d_id if d_id else user.get('full_name', 'Unknown'),
                "total_expense": round(user_stats.get('total_expense', 0.0), 2),
                "total_income": round(user_stats.get('income_generated', 0.0), 2),
                "total_distance": round(user_stats.get('distance_travelled_km', 0.0), 2),
                "safety_score": round(avg_safety, 1),
                "overspeed_count": user_stats.get('overspeed_count', 0)
            })
            
    except Exception as e:
        print(f"Error fetching dynamic driver list: {e}")
        
    return jsonify({"drivers": result})
