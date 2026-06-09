import os
import math
import pandas as pd
from supabase import create_client, Client

SUPABASE_URL = os.environ.get("SUPABASE_URL", "https://kldsshdoiivclyecwuat.supabase.co")
SUPABASE_KEY = os.environ.get("SUPABASE_KEY", "sb_publishable_BpvIl53h19C2jShT_RqEiQ_2Wg0CMpc")
supabase: Client = create_client(SUPABASE_URL, SUPABASE_KEY)

DATASET_PATH = 'ev_fleet_dataset_weather.csv'

def store_driver_data():
    print("Loading dataset...")
    try:
        df = pd.read_csv(DATASET_PATH)
        # Convert column names to lowercase to match standard postgres naming convention
        df.columns = [c.lower() for c in df.columns]
    except Exception as e:
        print(f"Failed to load dataset: {e}")
        return

    print(f"Loaded {len(df)} rows. Formatting driver_id and inserting into Supabase 'driver_stats' table in chunks...")
    
    # We drop any NaN values where critical, or fill them
    df = df.fillna(0) # Simple fallback for numeric data
    
    # Format driver_id to D001, D002, etc.
    df['driver_id'] = df['driver_id'].apply(lambda x: f"D{int(x):03d}" if str(x).isdigit() else (str(x) if str(x).startswith('D') else f"D{str(x)}"))
    
    records = df.to_dict(orient='records')
    chunk_size = 500
    total_chunks = math.ceil(len(records) / chunk_size)
    
    success_count = 0
    for i in range(total_chunks):
        chunk = records[i * chunk_size : (i + 1) * chunk_size]
        try:
            # We assume driver_stats has been updated with these exact columns
            supabase.table("driver_stats").insert(chunk).execute()
            success_count += len(chunk)
            print(f"Inserted chunk {i+1}/{total_chunks} ({success_count} rows)")
        except Exception as e:
            print(f"Error inserting chunk {i+1}: {e}")

    print(f"Successfully stored {success_count} rows to Supabase.")

if __name__ == "__main__":
    store_driver_data()
