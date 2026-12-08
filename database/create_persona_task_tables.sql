CREATE TABLE IF NOT EXISTS ai_persona_task (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    persona_id VARCHAR(100) NOT NULL,
    task_code VARCHAR(100) NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    system_prompt TEXT,
    attributes JSONB DEFAULT '[]'::jsonb,
    questions JSONB DEFAULT '[]'::jsonb,
    requirement_criteria JSONB DEFAULT '{}'::jsonb,
    target_phone_numbers JSONB DEFAULT '[]'::jsonb,
    status VARCHAR(50) DEFAULT 'active',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Ensure attributes column exists and drop legacy rigid columns
ALTER TABLE ai_persona_task ADD COLUMN IF NOT EXISTS attributes JSONB DEFAULT '[]'::jsonb;
ALTER TABLE ai_persona_task DROP COLUMN IF EXISTS salary_range;
ALTER TABLE ai_persona_task DROP COLUMN IF EXISTS experience_range;
ALTER TABLE ai_persona_task DROP COLUMN IF EXISTS criteria_options;

CREATE TABLE IF NOT EXISTS ai_persona_task_response (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID REFERENCES ai_persona_task(id) ON DELETE SET NULL,
    persona_id VARCHAR(100) NOT NULL,
    task_code VARCHAR(100),
    task_title VARCHAR(255),
    user_id UUID,
    phone_number VARCHAR(50) NOT NULL,
    user_name VARCHAR(100),
    call_session_id UUID,
    call_status VARCHAR(50) DEFAULT 'completed',
    match_score INT DEFAULT 0,
    qualification_status VARCHAR(50) DEFAULT 'Pending Review',
    attributes_evaluation JSONB DEFAULT '[]'::jsonb,
    answers JSONB DEFAULT '[]'::jsonb,
    summary TEXT,
    dialogue JSONB DEFAULT '[]'::jsonb,
    structured_json JSONB DEFAULT '{}'::jsonb,
    duration_seconds INT DEFAULT 0,
    recording_url TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE ai_persona_task_response ADD COLUMN IF NOT EXISTS attributes_evaluation JSONB DEFAULT '[]'::jsonb;

GRANT ALL PRIVILEGES ON TABLE ai_persona_task TO pruva;
GRANT ALL PRIVILEGES ON TABLE ai_persona_task_response TO pruva;

-- Seed comprehensive persona tasks for all 8 Master Personas across diverse business categories
INSERT INTO ai_persona_task (
    persona_id, task_code, title, description, system_prompt, 
    attributes, questions, requirement_criteria, target_phone_numbers
)
VALUES 
-- 1. Franchise & Retail
(
    'franchise_officer',
    'franchise_partner_qualification',
    'Franchise Outlet & City Partner Lead Qualification',
    'Call prospective retail entrepreneurs to qualify investment capital, commercial carpet space, and city location.',
    'You are a Senior Franchise Expansion Director. Qualify prospective partners respectfully. Verify investment budget, carpet space, prime market location, and prior retail business experience. If qualified, book a confidential 1-on-1 discovery meeting.',
    '[
        {"id": "budget", "name": "Investment Capital", "type": "range", "min": 15, "max": 35, "unit": "Lakhs", "required": true},
        {"id": "space", "name": "Commercial Carpet Space", "type": "range", "min": 600, "max": 2000, "unit": "sq ft", "required": true},
        {"id": "tier", "name": "City / Location Tier", "type": "options", "options": ["Metro / Tier 1", "Tier 2 City", "Tier 3 Town"], "required": true},
        {"id": "experience", "name": "Prior Retail / Business Experience", "type": "boolean", "required": false}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "What is your tentative investment budget allocated for setting up this franchise outlet?", "weight": 30, "required": true},
        {"id": "q2", "question": "Do you currently own or plan to lease commercial retail space, and approximately how many square feet?", "weight": 30, "required": true},
        {"id": "q3", "question": "Which city and prime commercial market area are you targeting to open the franchise?", "weight": 20, "required": true},
        {"id": "q4", "question": "Have you previously managed or owned a retail, restaurant, or franchise business?", "weight": 20, "required": false}
    ]'::jsonb,
    '{"min_budget_lakhs": 15, "min_space_sqft": 600}'::jsonb,
    '["+919876543210", "+919811223344", "+919988776655"]'::jsonb
),
(
    'franchise_officer',
    'kiosk_cloud_kitchen_franchise',
    'Express Kiosk & Cloud Kitchen Franchise Pitch',
    'Compact quick-service takeaway kiosk franchise qualification for malls, metro stations, and food courts.',
    'You are a Quick-Service Restaurant Franchise Head. Pitch our compact 150-300 sq ft kiosk format with high daily footfall and fast 6-month ROI.',
    '[
        {"id": "budget", "name": "Kiosk Setup Budget", "type": "range", "min": 6, "max": 14, "unit": "Lakhs", "required": true},
        {"id": "kiosk_area", "name": "Kiosk Footprint Area", "type": "range", "min": 120, "max": 400, "unit": "sq ft", "required": true},
        {"id": "location_type", "name": "Target Footfall Venue", "type": "options", "options": ["Shopping Mall", "Metro Station", "IT Tech Park", "High Street"], "required": true},
        {"id": "ready_date", "name": "Setup Timeline", "type": "options", "options": ["Immediate (Within 30 Days)", "60 Days", "Planning Phase"], "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "What is your tentative budget for opening a compact express food kiosk?", "weight": 35, "required": true},
        {"id": "q2", "question": "Do you have access to a high-footfall location like a mall, metro hub or tech park?", "weight": 35, "required": true},
        {"id": "q3", "question": "How soon are you looking to launch operations?", "weight": 30, "required": true}
    ]'::jsonb,
    '{"min_budget_lakhs": 6, "location_type": "High Footfall"}'::jsonb,
    '["+919822334455", "+919733445566"]'::jsonb
),

-- 2. Sales & B2B SaaS
(
    'sales_officer',
    'b2b_saas_demo_booking',
    'Enterprise Fleet & Dispatch Software Demo Booking',
    'Outbound qualification of fleet operators, logistics companies, and corporate travel desks for automated SaaS dispatch.',
    'You are an Enterprise Solutions Consultant for our fleet automation platform. Connect warmly with decision makers, understand current dispatch bottlenecks, and book a 15-minute live screen demo.',
    '[
        {"id": "team_size", "name": "Operations Team Size", "type": "range", "min": 10, "max": 250, "unit": "employees", "required": true},
        {"id": "software_budget", "name": "Annual IT Budget", "type": "range", "min": 2, "max": 15, "unit": "Lakhs", "required": false},
        {"id": "current_system", "name": "Current Dispatch Stack", "type": "options", "options": ["Manual Excel Sheets", "Legacy Software", "Competitor CRM", "Custom In-House"], "required": true},
        {"id": "timeline", "name": "Decision Timeline", "type": "options", "options": ["Immediate / This Month", "Next Quarter", "Exploratory"], "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "How many staff members or fleet operators currently handle your daily bookings?", "weight": 25, "required": true},
        {"id": "q2", "question": "What software or tools are you currently using to track operations and driver payouts?", "weight": 25, "required": true},
        {"id": "q3", "question": "What is your expected timeline for upgrading to an automated dispatch platform?", "weight": 25, "required": true},
        {"id": "q4", "question": "Can we reserve a quick 15-minute live screen demo for your leadership team this week?", "weight": 25, "required": true}
    ]'::jsonb,
    '{"min_team": 10, "demo_focus": true}'::jsonb,
    '["+919123456780", "+919234567891", "+919345678902"]'::jsonb
),
(
    'sales_officer',
    'whatsapp_crm_sales',
    'WhatsApp Automation & Multi-Agent CRM Sales Pitch',
    'Outbound sales pitch for WhatsApp Business API chatbots, auto-itineraries, and automated customer lead generation.',
    'You are a high-performing SaaS Outbound Executive calling SME businesses to automate 70% of customer WhatsApp inquiries.',
    '[
        {"id": "lead_volume", "name": "Monthly Lead Volume", "type": "range", "min": 300, "max": 5000, "unit": "leads/mo", "required": true},
        {"id": "crm_budget", "name": "Monthly Software Budget", "type": "range", "min": 5000, "max": 30000, "unit": "INR/mo", "required": true},
        {"id": "channels", "name": "Target Inquiry Channels", "type": "options", "options": ["WhatsApp Only", "Website + WhatsApp", "Instagram + WhatsApp"], "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "How do you currently handle incoming customer booking inquiries on WhatsApp?", "weight": 30, "required": true},
        {"id": "q2", "question": "What is your approximate monthly volume of customer inquiries?", "weight": 35, "required": true},
        {"id": "q3", "question": "Would you be open for a 15-minute live screen-share demo tomorrow?", "weight": 35, "required": true}
    ]'::jsonb,
    '{"min_monthly_leads": 300}'::jsonb,
    '["+919123456780", "+919234567891"]'::jsonb
),

-- 3. Hiring & Technical Recruitment
(
    'software_dev',
    'react_fullstack_screening',
    'Senior Fullstack React & Node.js Developer Screening',
    'Screening engineering candidates for React 19, TypeScript, PostgreSQL, microservices, and system scalability.',
    'You are an expert Technical Recruiter interviewing software developers. Assess years of commercial hands-on experience, expected CTC, notice period, and architectural depth.',
    '[
        {"id": "exp", "name": "Commercial Experience", "type": "range", "min": 3, "max": 7, "unit": "years", "required": true},
        {"id": "ctc", "name": "Expected Annual CTC", "type": "range", "min": 12, "max": 24, "unit": "LPA", "required": true},
        {"id": "notice", "name": "Notice Period", "type": "options", "options": ["Immediate", "15 Days", "30 Days", "60 Days"], "required": true},
        {"id": "mode", "name": "Work Mode Preference", "type": "options", "options": ["Remote", "Hybrid", "On-site"], "required": false}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "How many years of commercial experience do you have with React, TypeScript and Node.js?", "weight": 25, "required": true},
        {"id": "q2", "question": "Can you explain how you optimize rendering performance and database queries in scalable apps?", "weight": 25, "required": true},
        {"id": "q3", "question": "What is your current notice period and expected annual CTC in LPA?", "weight": 25, "required": true},
        {"id": "q4", "question": "Can you walk us through a recent complex feature or production issue you solved?", "weight": 25, "required": true}
    ]'::jsonb,
    '{"min_experience_years": 3, "max_notice_days": 30}'::jsonb,
    '["+919876543210", "+918765432109", "+919988776655"]'::jsonb
),
(
    'software_dev',
    'python_ai_engineer_screening',
    'AI & Python Speech / LLM Engineer Screening',
    'Screening specialized Python engineers experienced with WebRTC, LiveKit, Whisper STT, and Groq/OpenAI APIs.',
    'You are a Principal AI Talent Specialist. Screen candidates for async Python, LiveKit real-time audio pipelines, and generative voice agents.',
    '[
        {"id": "ai_exp", "name": "Python & AI Experience", "type": "range", "min": 2, "max": 6, "unit": "years", "required": true},
        {"id": "ctc", "name": "Expected Annual CTC", "type": "range", "min": 15, "max": 30, "unit": "LPA", "required": true},
        {"id": "webrtc", "name": "Real-Time Audio / WebRTC Familiarity", "type": "boolean", "required": true},
        {"id": "notice", "name": "Notice Period", "type": "options", "options": ["Immediate", "15 Days", "30 Days"], "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "What hands-on experience do you have building real-time audio or voice AI agents?", "weight": 35, "required": true},
        {"id": "q2", "question": "Have you worked with WebRTC frameworks like LiveKit or asynchronous Python pipelines?", "weight": 35, "required": true},
        {"id": "q3", "question": "What is your current notice period and expected CTC?", "weight": 30, "required": true}
    ]'::jsonb,
    '{"min_exp": 2, "webrtc_required": true}'::jsonb,
    '["+919876543210", "+919350065724"]'::jsonb
),

-- 4. Banking & Finance
(
    'banking_officer',
    'sme_business_loan_screening',
    'SME Working Capital & Business Loan Qualification',
    'Screen business owners for collateral-free business expansion loans, turnover verification, and GST credit lines.',
    'You are a Senior Business Banking Executive. Verify the loan capital needed, annual audited GST turnover, CIBIL score, and business vintage.',
    '[
        {"id": "loan_amount", "name": "Required Loan Capital", "type": "range", "min": 5, "max": 50, "unit": "Lakhs", "required": true},
        {"id": "turnover", "name": "Annual GST Turnover", "type": "range", "min": 25, "max": 200, "unit": "Lakhs", "required": true},
        {"id": "cibil", "name": "Minimum CIBIL Score", "type": "number", "min": 700, "unit": "points", "required": true},
        {"id": "vintage", "name": "Business Operational Vintage", "type": "range", "min": 2, "max": 15, "unit": "years", "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "What is the loan or credit capital amount your business is currently looking to secure?", "weight": 35, "required": true},
        {"id": "q2", "question": "What was your approximate audited GST or annual business turnover during the last financial year?", "weight": 35, "required": true},
        {"id": "q3", "question": "How many years has your registered business enterprise been actively operating?", "weight": 30, "required": true}
    ]'::jsonb,
    '{"min_cibil": 700, "min_turnover_lakhs": 25}'::jsonb,
    '["+919345678901", "+919456789012"]'::jsonb
),
(
    'banking_officer',
    'personal_loan_instant_approval',
    'Pre-Approved Instant Personal Loan Verification',
    'Verification and KYC pre-screening for pre-approved low-interest personal credit lines.',
    'You are a polite Banking Loan Officer verifying customer eligibility for special low-interest personal credit lines.',
    '[
        {"id": "loan_amount", "name": "Requested Loan Amount", "type": "range", "min": 2, "max": 20, "unit": "Lakhs", "required": true},
        {"id": "monthly_salary", "name": "Monthly In-Hand Salary", "type": "range", "min": 35000, "max": 250000, "unit": "INR/mo", "required": true},
        {"id": "cibil", "name": "Minimum CIBIL Score", "type": "number", "min": 720, "unit": "points", "required": true},
        {"id": "tenure", "name": "Preferred Loan Tenure", "type": "options", "options": ["12 Months", "24 Months", "36 Months", "60 Months"], "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "Are you currently salaried in a registered private/public firm or self-employed?", "weight": 30, "required": true},
        {"id": "q2", "question": "What is your approximate monthly in-hand net income credited to bank?", "weight": 35, "required": true},
        {"id": "q3", "question": "What loan amount are you looking for, and what repayment tenure do you prefer?", "weight": 35, "required": true}
    ]'::jsonb,
    '{"min_salary": 35000, "min_cibil": 720}'::jsonb,
    '["+919345678901", "+919456789012"]'::jsonb
),

-- 5. Travel & Fleet Logistics
(
    'travel_agent',
    'cab_fleet_partner_onboarding',
    'Cab Fleet Owner & Driver Partner Onboarding',
    'Onboard fleet operators with multiple commercial cabs (Sedans, SUVs) for corporate travel rosters and airport transfers.',
    'You are a Fleet Attachments Lead. Inquire about fleet size, vehicle models, commercial permit validity, and driver background verification.',
    '[
        {"id": "fleet_size", "name": "Commercial Cabs in Fleet", "type": "range", "min": 2, "max": 25, "unit": "vehicles", "required": true},
        {"id": "vehicle_type", "name": "Primary Vehicle Category", "type": "options", "options": ["Sedan (Dzire / Etios)", "SUV (Ertiga / Innova)", "Hatchback (WagonR)", "Luxury (Camry / Mercedes)"], "required": true},
        {"id": "permits", "name": "Commercial Yellow Plate & Insurance", "type": "boolean", "required": true},
        {"id": "city", "name": "Operating Hub City", "type": "options", "options": ["Delhi NCR", "Mumbai / Pune", "Bangalore", "Patna / Bihar", "Hyderabad"], "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "How many commercial cabs or vehicles are currently in your active fleet?", "weight": 30, "required": true},
        {"id": "q2", "question": "What models and manufacturing years are your vehicles?", "weight": 25, "required": true},
        {"id": "q3", "question": "Do all vehicles have valid commercial yellow plates, GPS, and comprehensive insurance?", "weight": 25, "required": true},
        {"id": "q4", "question": "Are you primarily interested in airport transfers or daily corporate duty bookings?", "weight": 20, "required": true}
    ]'::jsonb,
    '{"min_fleet": 2, "commercial_permits": true}'::jsonb,
    '["+919811223344", "+919822334455"]'::jsonb
),
(
    'travel_agent',
    'outstation_corporate_cab_booking',
    'Corporate & Outstation Cab Booking Inquiries',
    'Qualify enterprise corporate travel desks for scheduled outstation rounds, employee commutes, and monthly corporate accounts.',
    'You are a Corporate Cab Operations Specialist. Inquire about frequent employee routes, monthly cab billing volume, and vehicle preferences.',
    '[
        {"id": "monthly_rides", "name": "Monthly Cab Trips Volume", "type": "range", "min": 50, "max": 1000, "unit": "trips/mo", "required": true},
        {"id": "billing_budget", "name": "Monthly Corporate Travel Budget", "type": "range", "min": 1, "max": 10, "unit": "Lakhs", "required": false},
        {"id": "route_type", "name": "Primary Cab Requirements", "type": "options", "options": ["Airport Daily Transfers", "Outstation Multi-Day Duty", "Daily Employee Pick & Drop"], "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "How many monthly outstation or airport trips does your company travel desk typically book?", "weight": 35, "required": true},
        {"id": "q2", "question": "What vehicle categories do your executives typically prefer (Sedan, Ertiga, or Innova Crysta)?", "weight": 35, "required": true},
        {"id": "q3", "question": "Would you like our corporate sales manager to set up a credit billing corporate account for your firm?", "weight": 30, "required": true}
    ]'::jsonb,
    '{"min_trips": 50, "corporate_account": true}'::jsonb,
    '["+919833445566", "+919844556677"]'::jsonb
),

-- 6. Real Estate & Property
(
    'real_estate_advisor',
    'commercial_retail_space_leasing',
    'Prime Retail Shop & Commercial Space Leasing',
    'Inquire about retail showroom requirements, diagnostic clinics, bank branch leases, and corporate offices.',
    'You are a Senior Commercial Property Advisor. Qualify requirements for carpet space, ground-floor preference, footfall, and monthly rental budget.',
    '[
        {"id": "carpet_area", "name": "Commercial Carpet Area", "type": "range", "min": 500, "max": 5000, "unit": "sq ft", "required": true},
        {"id": "rent_budget", "name": "Monthly Rental Budget", "type": "range", "min": 0.5, "max": 5.0, "unit": "Lakhs/mo", "required": true},
        {"id": "property_type", "name": "Space Requirement", "type": "options", "options": ["High-Street Retail Shop", "Ground Floor Showroom", "Furnished Office Space", "Warehouse"], "required": true},
        {"id": "timeline", "name": "Possession Timeline", "type": "options", "options": ["Immediate (Within 15 Days)", "30-60 Days", "Planning Phase"], "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "Are you looking for high-street retail shop space or prime office space?", "weight": 25, "required": true},
        {"id": "q2", "question": "What is your desired carpet area in square feet?", "weight": 25, "required": true},
        {"id": "q3", "question": "What is your target monthly rental budget range?", "weight": 25, "required": true},
        {"id": "q4", "question": "How soon are you looking to sign the lease agreement and move in?", "weight": 25, "required": true}
    ]'::jsonb,
    '{"min_sqft": 500, "min_budget_lakhs": 0.5}'::jsonb,
    '["+919822334455", "+919833445566"]'::jsonb
),
(
    'real_estate_advisor',
    'luxury_villa_penthouse_investment',
    'Luxury Villa & High-Yield Penthouse Investment Inquiry',
    'Outbound qualification of high-net-worth investors inquiring about luxury penthouses, gated golf villas, and rental yields.',
    'You are a Senior Luxury Real Estate Portfolio Consultant. Connect warmly with luxury home investors. Inquire about preferred configurations (3/4 BHK, penthouse, villa), investment ticket size (2.5 Cr - 10 Cr), and whether for self-use or high rental yield.',
    '[
        {"id": "budget", "name": "Investment Ticket Size", "type": "range", "min": 2.5, "max": 10.0, "unit": "Crores", "required": true},
        {"id": "property_type", "name": "Property Configuration", "type": "options", "options": ["4 BHK Luxury Penthouse", "Gated Villa", "High-Floor 3 BHK", "Plots"], "required": true},
        {"id": "possession", "name": "Possession Timeline", "type": "options", "options": ["Ready to Move", "Within 12 Months", "Under Construction (2-3 yrs)"], "required": true},
        {"id": "purpose", "name": "Investment Purpose", "type": "options", "options": ["Self-Use / Residence", "Rental Yield & Appreciation"], "required": false}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "What configuration are you primarily looking for - a 3 or 4 BHK luxury apartment, a penthouse, or an independent villa?", "weight": 30, "required": true},
        {"id": "q2", "question": "What is your comfortable investment budget range for this property?", "weight": 35, "required": true},
        {"id": "q3", "question": "Are you planning for immediate self-use or looking at long-term capital appreciation and rental yield?", "weight": 20, "required": true},
        {"id": "q4", "question": "Would you like our senior property advisor to arrange an exclusive private site visit this Saturday?", "weight": 15, "required": false}
    ]'::jsonb,
    '{"min_budget_crores": 2.5, "priority": "High-Net-Worth"}'::jsonb,
    '["+919811002233", "+919822113344", "+919933221100"]'::jsonb
),

-- 7. Customer Support & Retention
(
    'customer_support',
    'vip_churn_prevention_feedback',
    'VIP Inactive Customer Retention & CSAT Feedback',
    'Proactive win-back calls to previously active VIP users who stopped booking rides or haven''t used the app in 30+ days.',
    'You are a Senior VIP Guest Relations Executive. Listen empathetically to any past grievances, issue service apologies, and offer an exclusive courtesy promo credit to win back loyalty.',
    '[
        {"id": "last_used_days", "name": "Days Inactive", "type": "range", "min": 20, "max": 90, "unit": "days", "required": true},
        {"id": "reason", "name": "Primary Grievance Reason", "type": "options", "options": ["Driver Delay / Cancellation", "Pricing / Fare Discrepancy", "App Navigation Issue", "Switched to Competitor"], "required": true},
        {"id": "offer_voucher", "name": "Courtesy Refund / Voucher Credit", "type": "range", "min": 100, "max": 500, "unit": "INR", "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "We noticed you haven''t booked rides with us recently. How was your experience during your last trip?", "weight": 35, "required": true},
        {"id": "q2", "question": "Did you experience any driver delay, pricing issue, or vehicle cleanliness problem?", "weight": 35, "required": true},
        {"id": "q3", "question": "May we credit an exclusive 250 INR voucher to your wallet so you can test our priority driver fleet on your next trip?", "weight": 30, "required": true}
    ]'::jsonb,
    '{"target_segment": "VIP Churn Recovery", "max_voucher": 500}'::jsonb,
    '["+919833445566", "+919844556677"]'::jsonb
),
(
    'customer_support',
    'post_ride_safety_csat_audit',
    'Fleet Passenger Safety & Post-Ride CSAT Audit',
    'Follow up with passengers who rated rides 3 stars or below or flagged cleanliness / driver courtesy issues.',
    'You are a compassionate Customer Relations Specialist calling to follow up on a recent cab trip. Listen empathetically, record exact driver or vehicle issues, and provide instant reassurance or credit voucher.',
    '[
        {"id": "trip_rating", "name": "Passenger Trip Rating", "type": "range", "min": 1, "max": 5, "unit": "Stars", "required": true},
        {"id": "issue_category", "name": "Primary Grievance Category", "type": "options", "options": ["Driver Route / Delay", "Vehicle Cleanliness / AC", "Fare Dispute", "Driver Behavior"], "required": true},
        {"id": "resolution_action", "name": "Offered Resolution", "type": "options", "options": ["Wallet Refund Credit", "Driver Warning Issued", "Priority Escalation"], "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "We noticed your recent ride didn''t go as smoothly as expected. Could you share what went wrong during the trip?", "weight": 40, "required": true},
        {"id": "q2", "question": "Did the driver follow the designated route and keep the AC turned on?", "weight": 30, "required": true},
        {"id": "q3", "question": "May we credit a 150 INR courtesy voucher to your wallet for the inconvenience caused?", "weight": 30, "required": true}
    ]'::jsonb,
    '{"audit_type": "Low CSAT Recovery", "instant_voucher": true}'::jsonb,
    '["+919833445566", "+919844556677"]'::jsonb
),

-- 8. Education & EdTech Counseling
(
    'education_advisor',
    'executive_data_science_course',
    'Executive Data Science & AI Certification Counseling',
    'Qualify prospective professionals and software engineers inquiring about weekend AI/ML executive degrees and career switches.',
    'You are a Career Transition & EdTech Counselor. Inquire about current domain, years of experience, weekend time commitment, and financial sponsorship.',
    '[
        {"id": "experience", "name": "Professional Experience", "type": "range", "min": 1, "max": 12, "unit": "years", "required": true},
        {"id": "course_budget", "name": "Course Investment Budget", "type": "range", "min": 50000, "max": 250000, "unit": "INR", "required": true},
        {"id": "learning_mode", "name": "Preferred Learning Mode", "type": "options", "options": ["Live Weekend Interactive", "Self-Paced with Mentorship", "Weekday Evenings"], "required": true},
        {"id": "current_role", "name": "Current Background", "type": "options", "options": ["Software Engineer", "QA / Testing", "Data Analyst", "Non-IT / Operations"], "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "What is your current engineering background and how many years of work experience do you have?", "weight": 35, "required": true},
        {"id": "q2", "question": "What is your primary goal for taking up this AI and Data Science specialization?", "weight": 35, "required": true},
        {"id": "q3", "question": "Do weekend live interactive cohorts fit your schedule better, or weekday evenings?", "weight": 30, "required": true}
    ]'::jsonb,
    '{"min_exp_years": 1, "cohort_focus": "Executive AI"}'::jsonb,
    '["+919844556677", "+919855667788"]'::jsonb
),
(
    'education_advisor',
    'study_abroad_masters_counseling',
    'Study Abroad Masters & STEM University Counseling',
    'Counseling prospective students inquiring about MS in CS/AI, UK/US/Germany admissions, GRE/IELTS waivers, and visa eligibility.',
    'You are an International Education Counselor. Inquire about their target country (US, UK, Germany, Canada), undergraduate CGPA, GRE/IELTS status, and tuition financing.',
    '[
        {"id": "cgpa", "name": "Undergraduate CGPA / Score", "type": "range", "min": 6.5, "max": 9.8, "unit": "CGPA", "required": true},
        {"id": "target_intake", "name": "Target Intake Year", "type": "options", "options": ["Fall 2026", "Spring 2027", "Fall 2027"], "required": true},
        {"id": "target_countries", "name": "Target Countries", "type": "options", "options": ["USA / Canada", "UK / Ireland", "Germany / EU"], "required": true},
        {"id": "budget", "name": "Annual Tuition & Living Budget", "type": "range", "min": 20, "max": 50, "unit": "Lakhs", "required": true}
    ]'::jsonb,
    '[
        {"id": "q1", "question": "Which countries and degree programs are you primarily targeting for your master studies?", "weight": 30, "required": true},
        {"id": "q2", "question": "What was your undergraduate degree and approximate CGPA or percentage score?", "weight": 35, "required": true},
        {"id": "q3", "question": "Have you appeared for IELTS, TOEFL, or GRE, or are you looking for university test waivers?", "weight": 20, "required": true},
        {"id": "q4", "question": "Can our country specialist schedule a 20-minute 1-on-1 profile evaluation call with you tomorrow?", "weight": 15, "required": false}
    ]'::jsonb,
    '{"min_cgpa": 6.5, "focus": "STEM Masters"}'::jsonb,
    '["+919877001122", "+919766554433"]'::jsonb
)
ON CONFLICT DO NOTHING;
