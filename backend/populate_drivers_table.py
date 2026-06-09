import os
import pandas as pd
from supabase import create_client, Client
import random

SUPABASE_URL = os.environ.get("SUPABASE_URL", "https://kldsshdoiivclyecwuat.supabase.co")
SUPABASE_KEY = os.environ.get("SUPABASE_KEY", "sb_publishable_BpvIl53h19C2jShT_RqEiQ_2Wg0CMpc")
supabase: Client = create_client(SUPABASE_URL, SUPABASE_KEY)

DATASET_PATH = 'ev_fleet_dataset_weather.csv'

def populate_drivers():
    print("Loading dataset...")
    try:
        df = pd.read_csv(DATASET_PATH)
        df.columns = [c.lower() for c in df.columns]
    except Exception as e:
        print(f"Failed to load dataset: {e}")
        return

    print("Extracting unique drivers...")
    # Get unique combinations of admin_id and driver_id
    unique_drivers = df[['admin_id', 'driver_id']].drop_duplicates().sort_values(by='driver_id')
    
    # First Names and Last Names for random generation
    first_names = ["Arjun", "Rahul", "Vikram", "Suresh", "Ramesh", "Karthik", "Sanjay", "Manoj", "Vijay", "Prakash", "Amit", "Ravi", "Anil", "Sunil", "Pooja", "Priya", "Neha", "Kavya", "Divya", "Sneha"]
    last_names = ["Kumar", "Sharma", "Singh", "Patel", "Reddy", "Rao", "Nair", "Menon", "Pillai", "Das", "Gupta", "Verma", "Jain", "Bose", "Iyer"]
    
    success_count = 0
    print(f"Found {len(unique_drivers)} unique drivers. Inserting into 'drivers' table...")
    
    records = []
    for _, row in unique_drivers.iterrows():
        admin_id = str(row['admin_id'])
        raw_driver_id = str(row['driver_id'])
        
        # If driver_id is an integer like '1', convert to 'D001'
        if raw_driver_id.isdigit():
            formatted_driver_id = f"D{int(raw_driver_id):03d}"
        else:
            # If it's already D001 just format it if needed, or leave it
            formatted_driver_id = raw_driver_id if raw_driver_id.startswith('D') else f"D{raw_driver_id}"
            
        full_name = f"{random.choice(first_names)} {random.choice(last_names)}"
        mobile_number = f"driver{formatted_driver_id.lower()}@evfleet.com" # email format
        password = "password123"
        
        data = {
            "driver_id": formatted_driver_id,
            "admin_id": admin_id,
            "full_name": full_name,
            "mobile_number": mobile_number,
            "password": password
        }
        records.append(data)

    # Insert sequentially or in chunk
    for r in records:
        try:
            # Check if driver already exists to avoid unique constraint errors
            existing = supabase.table("drivers").select("driver_id").eq("driver_id", r["driver_id"]).execute()
            if not existing.data:
                supabase.table("drivers").insert(r).execute()
                success_count += 1
                print(f"Inserted {r['driver_id']} ({r['full_name']}) under {r['admin_id']}")
            else:
                # Update existing
                supabase.table("drivers").update({
                    "full_name": r["full_name"],
                    "mobile_number": r["mobile_number"],
                    "password": r["password"],
                    "admin_id": r["admin_id"]
                }).eq("driver_id", r["driver_id"]).execute()
                success_count += 1
                print(f"Updated {r['driver_id']} under {r['admin_id']}")
        except Exception as e:
            print(f"Error inserting driver {r['driver_id']}: {e}")

    print(f"Successfully processed {success_count} drivers in Supabase.")

if __name__ == "__main__":
    populate_drivers()
