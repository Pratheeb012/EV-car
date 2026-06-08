import pandas as pd
import numpy as np

# Load the dataset
df = pd.read_csv('EV_Fleet_Synthetic_Dataset_v2.csv')

# We have ~1000 rows. Let's create 100 unique drivers/vehicles, and assign each to 1 of 10 Admins.
# That means each driver/vehicle gets ~10 rows of data.

# Sort by Timestamp just to keep temporal order
df = df.sort_values('Timestamp').reset_index(drop=True)

# Generate 100 unique indices (0 to 99) and repeat them to fill the dataframe
# For 1000 rows, each index appears 10 times.
num_rows = len(df)
num_drivers = 100

# Create an array of driver indices (1 to 100) repeated cyclically or distributed evenly.
# Let's just use modulo arithmetic to assign each row a driver index.
driver_indices = (np.arange(num_rows) % num_drivers) + 1

# Now map driver_index to Driver_ID, Vehicle_ID, and Admin_ID
# Driver_ID format: D0001, D0002...
# Vehicle_ID format: EV0001, EV0002...
# Admin_ID format: A001, A002... (Admin 1 gets Drivers 1-10, Admin 2 gets 11-20, etc.)

def get_admin_for_driver(driver_idx):
    admin_idx = ((driver_idx - 1) // 10) + 1
    # Clamp to 10 just in case
    if admin_idx > 10:
        admin_idx = 10
    return f"A{admin_idx:03d}"

df['Driver_ID'] = [f"D{idx:04d}" for idx in driver_indices]
df['Vehicle_ID'] = [f"EV{idx:04d}" for idx in driver_indices]
df['Admin_ID'] = [get_admin_for_driver(idx) for idx in driver_indices]

# Save back to CSV
df.to_csv('EV_Fleet_Synthetic_Dataset_v2.csv', index=False)
print("Successfully fixed and standardized the dataset mappings!")
