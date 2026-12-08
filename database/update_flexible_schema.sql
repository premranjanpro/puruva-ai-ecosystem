UPDATE ai_persona_task 
SET 
    salary_range = '{"min": 50000, "max": 150000, "unit": "INR/mo"}'::jsonb,
    experience_range = '{"min": 1, "max": 50, "unit": "cabs"}'::jsonb,
    criteria_options = '[
        {"category": "Fleet Tier", "key": "fleet_tier", "options": ["1-10 Cabs", "11-50 Cabs", "50+ Cabs"], "preferred": "10+ Cabs"},
        {"category": "Current Software", "key": "software", "options": ["Manual / WhatsApp", "Legacy Desktop", "Competitor SaaS"], "preferred": "Any"}
    ]'::jsonb,
    questions = '[
        {"id": "q1", "type": "range", "question": "How many active cabs or drivers are operating under your dispatch today?", "min": 5, "max": 100, "unit": "cabs", "weight": 30, "required": true},
        {"id": "q2", "type": "choice", "question": "Which system do you currently use for driver dispatch?", "options": ["Manual / WhatsApp", "Legacy Desktop", "Other App", "None"], "weight": 30, "required": true},
        {"id": "q3", "type": "choice", "question": "Would you prefer a 15-minute live screen demo tomorrow morning or afternoon?", "options": ["Morning (11 AM)", "Afternoon (3 PM)", "Weekend"], "weight": 40, "required": true}
    ]'::jsonb
WHERE task_code = 'whatsapp_crm_sales';

UPDATE ai_persona_task 
SET 
    salary_range = '{"min": 400000, "max": 2500000, "unit": "INR"}'::jsonb,
    experience_range = '{"min": 2, "max": 7, "unit": "years"}'::jsonb,
    criteria_options = '[
        {"category": "Loan Type", "key": "loan_type", "options": ["Commercial Cab Loan", "Vehicle Refinance", "Business Working Capital"], "preferred": "Commercial Cab Loan"},
        {"category": "CIBIL Score", "key": "cibil_bracket", "options": ["Above 750 (Pre-approved)", "700-750", "Below 700"], "preferred": "700+"}
    ]'::jsonb,
    questions = '[
        {"id": "q1", "type": "choice", "question": "Which loan facility are you looking to avail or refinance for your fleet?", "options": ["Commercial Cab Loan", "Vehicle Refinance", "Working Capital"], "weight": 30, "required": true},
        {"id": "q2", "type": "range", "question": "What is the loan amount requirement you are considering?", "min": 300000, "max": 3000000, "unit": "INR", "weight": 40, "required": true},
        {"id": "q3", "type": "choice", "question": "Do you have existing active EMIs or clear repayment history?", "options": ["Clean repayment", "1-2 active EMIs", "None"], "weight": 30, "required": true}
    ]'::jsonb
WHERE task_code = 'personal_loan_eligibility';
