import os
import random
import smtplib
from datetime import datetime, timezone
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from flask import Flask, request, jsonify
from flask_cors import CORS
from supabase import create_client, Client
from analytics import analytics_bp

app = Flask(__name__)
CORS(app)

# Register analytics endpoints
app.register_blueprint(analytics_bp, url_prefix='/api/analytics')

# Supabase configuration (Replace with your actual URL and Key)
SUPABASE_URL = os.environ.get("SUPABASE_URL", "https://kldsshdoiivclyecwuat.supabase.co")
SUPABASE_KEY = os.environ.get("SUPABASE_KEY", "sb_publishable_BpvIl53h19C2jShT_RqEiQ_2Wg0CMpc")
supabase: Client = create_client(SUPABASE_URL, SUPABASE_KEY)

# Email configuration
SMTP_SERVER = "smtp.gmail.com"
SMTP_PORT = 587
SENDER_EMAIL = "evcars.contact@gmail.com"  # Replace with your email
APP_PASSWORD = "oxytyrmbbwdwsrte"

@app.route('/send-otp', methods=['POST'])
def send_otp():
    data = request.json
    email = data.get('email')
    
    if not email:
        return jsonify({"error": "Email is required"}), 400

    # Generate a random 6-digit OTP
    otp = str(random.randint(100000, 999999))
    
    # Send email
    try:
        msg = MIMEMultipart()
        msg['From'] = SENDER_EMAIL
        msg['To'] = email
        msg['Subject'] = "Your Login OTP"
        
        body = f"Your OTP for login is {otp}. It is valid for 10 minutes."
        msg.attach(MIMEText(body, 'plain'))
        
        server = smtplib.SMTP(SMTP_SERVER, SMTP_PORT)
        server.starttls()
        server.login(SENDER_EMAIL, APP_PASSWORD)
        server.send_message(msg)
        server.quit()
    except Exception as e:
        print(f"Error sending email: {e}")
        return jsonify({"error": f"Failed to send email: {str(e)}"}), 500

    # Save to Supabase (assuming table is 'email_otps')
    try:
        db_data = {
            "email": email,
            "otp": otp,
            "created_at": datetime.now(timezone.utc).isoformat()
        }
        supabase.table("email_otps").upsert(db_data).execute()
    except Exception as e:
        print(f"Error saving OTP to Supabase: {e}")
        return jsonify({"error": f"Failed to save OTP to Supabase: {str(e)}"}), 500

    return jsonify({"message": "OTP sent and saved successfully"}), 200


@app.route('/verify-otp', methods=['POST'])
def verify_otp():
    data = request.json
    email = data.get('email')
    entered_otp = data.get('otp')
    
    if not email or not entered_otp:
        return jsonify({"error": "Email and OTP are required"}), 400
        
    try:
        # Fetch OTP from Supabase
        response = supabase.table("email_otps").select("*").eq("email", email).order("created_at", desc=True).limit(1).execute()
        
        if not response.data:
            return jsonify({"error": "No OTP found for this email"}), 400
            
        saved_record = response.data[0]
        saved_otp = saved_record['otp']
        
        saved_otp_str = str(saved_otp).strip()
        entered_otp_str = str(entered_otp).strip()
        print(f"Comparing saved '{saved_otp_str}' with entered '{entered_otp_str}'")
        
        # Verify OTP
        if saved_otp_str == entered_otp_str:
            # Delete OTP after successful verification so it can't be reused
            supabase.table("email_otps").delete().eq("email", email).execute()
            
            # Login successful! You can return a custom session token here if needed.
            return jsonify({"message": "Login successful", "success": True}), 200
        else:
            return jsonify({"error": "Invalid OTP", "success": False}), 400
            
    except Exception as e:
        print(f"Error verifying OTP: {e}")
        return jsonify({"error": f"Verification failed: {str(e)}"}), 500

@app.route('/get-available-admin', methods=['GET'])
def get_available_admin():
    try:
        # Fetch all admins
        admins_response = supabase.table("admins").select("admin_id, admin_email").execute()
        admins = {admin['admin_id']: admin.get('admin_email', '') for admin in admins_response.data if admin.get('admin_id')}

        if not admins:
            return jsonify({"error": "No admin is free (no admins exist)"}), 400

        # Fetch all drivers and their assigned admin
        drivers_response = supabase.table("drivers").select("admin_id").execute()
        
        # Count drivers per admin
        admin_driver_counts = {admin_id: 0 for admin_id in admins.keys()}
        for driver in drivers_response.data:
            admin_id = driver.get("admin_id")
            if admin_id in admin_driver_counts:
                admin_driver_counts[admin_id] += 1
                
        # Find admins with less than 10 drivers
        available_admins = [admin_id for admin_id, count in admin_driver_counts.items() if count < 10]
        
        if not available_admins:
            return jsonify({"error": "No admin is free"}), 400
            
        # Pick the one with the least drivers
        best_admin_id = min(available_admins, key=lambda a: admin_driver_counts[a])
        best_admin_email = admins[best_admin_id]
        
        return jsonify({
            "admin_id": best_admin_id,
            "admin_email": best_admin_email
        }), 200
    except Exception as e:
        print(f"Error getting available admin: {e}")
        return jsonify({"error": f"Failed: {str(e)}"}), 500

if __name__ == '__main__':
    app.run(debug=True, host='0.0.0.0', port=5000)
