import pandas as pd
from flask import Blueprint, request, jsonify

analytics_bp = Blueprint('analytics', __name__)

DATASET_PATH = 'EV_Fleet_Synthetic_Dataset_v2.csv'

# Load the dataset
try:
    df = pd.read_csv(DATASET_PATH)
    df['Timestamp'] = pd.to_datetime(df['Timestamp'])
    df['Month'] = df['Timestamp'].dt.to_period('M').astype(str)
except Exception as e:
    print(f"Failed to load dataset: {e}")
    df = pd.DataFrame()

def get_admin_id(email):
    # Map the specific email to A001
    if email.lower() == 'harishramanan4415@gmail.com' or email.lower() == 'harishramananoffical@gmail.com':
        return 'A001'
    # For testing, return A001 by default if unknown
    return 'A001'

@analytics_bp.route('/dashboard', methods=['GET'])
def get_dashboard():
    email = request.args.get('email', '')
    admin_id = get_admin_id(email)
    
    admin_df = df[df['Admin_ID'] == admin_id]
    if admin_df.empty:
        return jsonify({"error": "No data found for this admin"}), 404
        
    # Active drivers (unique drivers in the dataset)
    active_drivers = int(admin_df['Driver_ID'].nunique())
    
    # Active vehicles (unique vehicles that are running)
    active_vehicles = int(admin_df[admin_df['Vehicle_Status'] == 'Running']['Vehicle_ID'].nunique())
    
    # Charging vehicles
    charging_vehicles = int(admin_df[admin_df['Vehicle_Status'] == 'Charging']['Vehicle_ID'].nunique())
    
    # Drivers and Vehicles list for dropdowns
    drivers_list = admin_df['Driver_ID'].dropna().unique().tolist()
    vehicles_list = admin_df['Vehicle_ID'].dropna().unique().tolist()
    
    return jsonify({
        "active_drivers": active_drivers,
        "active_vehicles": active_vehicles,
        "charging_vehicles": charging_vehicles,
        "total_vehicles": int(admin_df['Vehicle_ID'].nunique()),
        "drivers": drivers_list,
        "vehicles": vehicles_list
    })

@analytics_bp.route('/company', methods=['GET'])
def get_company_metrics():
    email = request.args.get('email', '')
    admin_id = get_admin_id(email)
    
    admin_df = df[df['Admin_ID'] == admin_id]
    
    # Month wise expense, revenue, breakdowns
    monthly_data = admin_df.groupby('Month').agg({
        'Total_Expense': 'sum',
        'Income_Generated': 'sum',
        'Breakdown': lambda x: (x == 'Yes').sum()
    }).reset_index()
    
    # Format for chart
    result = []
    for _, row in monthly_data.iterrows():
        result.append({
            "month": row['Month'],
            "expense": float(row['Total_Expense']),
            "revenue": float(row['Income_Generated']),
            "breakdowns": int(row['Breakdown'])
        })
        
    return jsonify({"monthly_performance": result})

@analytics_bp.route('/vehicle/<vehicle_id>', methods=['GET'])
def get_vehicle_metrics(vehicle_id):
    email = request.args.get('email', '')
    admin_id = get_admin_id(email)
    
    v_df = df[(df['Admin_ID'] == admin_id) & (df['Vehicle_ID'] == vehicle_id)]
    if v_df.empty:
        return jsonify({"error": "Vehicle not found"}), 404
        
    # Summing stats for the entire available period (or last 3 months if filtered)
    # We will just sum up over all records for simplicity (assuming dataset is 3 months)
    charging_count = int((v_df['Charging_Status'] == 'Yes').sum())
    total_passengers = int(v_df['Passenger_Count'].sum())
    workshop_visits = int((v_df['Workshop_Visit'] == 'Yes').sum())
    total_expense = float(v_df['Total_Expense'].sum())
    overspeed_count = int((v_df['Overspeed'] == 'Yes').sum())
    
    return jsonify({
        "vehicle_id": vehicle_id,
        "charging_sessions": charging_count,
        "total_passengers": total_passengers,
        "workshop_visits": workshop_visits,
        "total_expense": total_expense,
        "overspeed_instances": overspeed_count
    })

@analytics_bp.route('/driver/<driver_id>', methods=['GET'])
def get_driver_metrics(driver_id):
    email = request.args.get('email', '')
    admin_id = get_admin_id(email)
    
    d_df = df[(df['Admin_ID'] == admin_id) & (df['Driver_ID'] == driver_id)]
    if d_df.empty:
        return jsonify({"error": "Driver not found"}), 404
        
    # Month wise overspeed
    monthly_overspeed = d_df[d_df['Overspeed'] == 'Yes'].groupby('Month').size().reset_index(name='overspeed_count')
    
    # Fill missing months with 0
    all_months = pd.DataFrame({'Month': d_df['Month'].unique()})
    monthly_overspeed = all_months.merge(monthly_overspeed, on='Month', how='left').fillna(0)
    monthly_overspeed = monthly_overspeed.sort_values('Month')
    
    result = []
    for _, row in monthly_overspeed.iterrows():
        result.append({
            "month": row['Month'],
            "overspeed_count": int(row['overspeed_count'])
        })
        
    driver_vehicles = d_df['Vehicle_ID'].dropna().unique().tolist()
        
    return jsonify({
        "driver_id": driver_id,
        "vehicles": driver_vehicles,
        "monthly_overspeed": result
    })
