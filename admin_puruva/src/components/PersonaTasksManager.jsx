import React, { useState, useEffect } from 'react';
import { 
  Bot, Plus, PhoneCall, CheckCircle2, AlertCircle, Trash2, Edit3, 
  ExternalLink, Search, RefreshCw, Sparkles, User, Briefcase, 
  ChevronRight, Layers, Target, HelpCircle, PhoneOutgoing, X
} from 'lucide-react';

export const MASTER_PERSONAS = [
  { 
    id: 'franchise_officer', 
    name: 'Franchise Expansion Director', 
    icon: '🏢', 
    category: 'Franchise & Retail',
    description: 'Retail store outlet qualification, investment budget, prime market location leasing' 
  },
  { 
    id: 'sales_officer', 
    name: 'Enterprise SaaS Sales Executive', 
    icon: '💼', 
    category: 'Sales & B2B',
    description: 'Outbound sales pitches, B2B software demos, CRM & dispatch automation' 
  },
  { 
    id: 'software_dev', 
    name: 'Technical Recruiter & HR', 
    icon: '💻', 
    category: 'Hiring & HR',
    description: 'Senior engineering candidate screening, technical interviews, compensation & notice' 
  },
  { 
    id: 'banking_officer', 
    name: 'SME Lending & Credit Officer', 
    icon: '🏦', 
    category: 'Banking & Finance',
    description: 'Business loans, GST working capital lines, pre-approved personal loans' 
  },
  { 
    id: 'travel_agent', 
    name: 'Cab & Fleet Operations Lead', 
    icon: '🚖', 
    category: 'Travel & Logistics',
    description: 'Commercial fleet partner attachment, vehicle verification, corporate cab booking' 
  },
  { 
    id: 'real_estate_advisor', 
    name: 'Commercial Property Consultant', 
    icon: '🏠', 
    category: 'Real Estate & Property',
    description: 'Prime retail shops, office space leasing, luxury residential properties' 
  },
  { 
    id: 'customer_support', 
    name: 'VIP Customer Care & Retention', 
    icon: '🎧', 
    category: 'Support & Retention',
    description: 'VIP client retention, churn recovery, CSAT survey, grievance resolution' 
  },
  { 
    id: 'education_advisor', 
    name: 'EdTech & Career Counselor', 
    icon: '🎓', 
    category: 'Education & Learning',
    description: 'Executive certification counseling, AI / Tech courses, study abroad admissions' 
  }
];

export const CATEGORIES = [
  { id: 'all', name: 'All Categories', icon: '🌐' },
  { id: 'Franchise & Retail', name: 'Franchise & Retail', icon: '🏢' },
  { id: 'Sales & B2B', name: 'Sales & B2B', icon: '💼' },
  { id: 'Hiring & HR', name: 'Hiring & HR', icon: '💻' },
  { id: 'Banking & Finance', name: 'Banking & Finance', icon: '🏦' },
  { id: 'Travel & Logistics', name: 'Travel & Fleet', icon: '🚖' },
  { id: 'Real Estate & Property', name: 'Real Estate', icon: '🏠' },
  { id: 'Support & Retention', name: 'Support & Retention', icon: '🎧' },
  { id: 'Education & Learning', name: 'Education & Learning', icon: '🎓' }
];

export const DOMAIN_PRESETS = [
  {
    id: 'franchise',
    icon: '🏢',
    name: 'Franchise Partner Pitch',
    category: 'Franchise & Retail',
    personaId: 'franchise_officer',
    taskCode: 'franchise_partner_qualification',
    title: 'Franchise Outlet & City Partner Lead Qualification',
    description: 'Call prospective franchise partners to verify investment capital, commercial space availability, target market tier, and retail background.',
    systemPrompt: 'You are a Senior Franchise Expansion Director. You are calling an entrepreneur who inquired about opening our franchise outlet. Speak respectfully, explain our high-margin retail model, and verify their investment capacity, commercial space size, target city location, and prior retail business experience. If qualified, offer to book a confidential franchise discovery meeting.',
    attributes: [
      { id: 'budget', name: 'Investment Capital', type: 'range', min: 15, max: 35, unit: 'Lakhs', required: true },
      { id: 'space', name: 'Commercial Carpet Space', type: 'range', min: 600, max: 2000, unit: 'sq ft', required: true },
      { id: 'tier', name: 'Target Market Tier', type: 'options', optionsText: 'Metro / Tier 1, Tier 2 City, Tier 3 Town', required: true },
      { id: 'prior_exp', name: 'Prior Retail / Franchise Experience', type: 'boolean', required: false }
    ],
    questions: [
      { id: 'q1', type: 'range', question: 'What is your tentative investment budget allocated for setting up this franchise outlet?', weight: 30, required: true },
      { id: 'q2', type: 'range', question: 'Do you currently own or plan to lease commercial retail space, and approximately how many square feet is it?', weight: 30, required: true },
      { id: 'q3', type: 'choice', question: 'Which city and prime commercial market area are you targeting to open the franchise?', weight: 20, required: true },
      { id: 'q4', type: 'text', question: 'Have you previously managed or owned a retail, restaurant, or franchise business?', weight: 20, required: false }
    ]
  },
  {
    id: 'kiosk_franchise',
    icon: '🍕',
    name: 'Food Kiosk & Cloud Kitchen',
    category: 'Franchise & Retail',
    personaId: 'franchise_officer',
    taskCode: 'kiosk_cloud_kitchen_franchise',
    title: 'Express Food Kiosk & Cloud Kitchen Takeaway Franchise',
    description: 'Compact 150-400 sq ft quick-service kiosk franchise qualification for malls, metro stations, and tech parks.',
    systemPrompt: 'You are an Express Food Franchise Manager. Pitch our compact takeout kiosk format with low setup capital and fast 6-month breakeven.',
    attributes: [
      { id: 'budget', name: 'Setup Investment', type: 'range', min: 6, max: 14, unit: 'Lakhs', required: true },
      { id: 'space', name: 'Kiosk Area', type: 'range', min: 120, max: 400, unit: 'sq ft', required: true },
      { id: 'venue', name: 'Target Footfall Venue', type: 'options', optionsText: 'Shopping Mall, Metro Station, IT Tech Park, High Street', required: true }
    ],
    questions: [
      { id: 'q1', type: 'range', question: 'What is your tentative budget for setting up an express food kiosk?', weight: 35, required: true },
      { id: 'q2', type: 'choice', question: 'Do you have access to a high-footfall location such as a mall, metro hub or tech park?', weight: 35, required: true },
      { id: 'q3', type: 'text', question: 'What is your expected timeline for launching operations?', weight: 30, required: true }
    ]
  },
  {
    id: 'software_sales',
    icon: '💼',
    name: 'Enterprise SaaS Demo Booking',
    category: 'Sales & B2B',
    personaId: 'sales_officer',
    taskCode: 'b2b_saas_demo_booking',
    title: 'Enterprise Fleet & Dispatch Software Demo Booking',
    description: 'Call business owners and managers to qualify operations size, current manual bottlenecks, software budget, and book a live demo.',
    systemPrompt: 'You are an Enterprise Solutions Consultant for our automated platform. Connect warmly with the business decision maker, understand how they currently manage their dispatch/operations, verify team size and software budget, and invite them to a 15-minute live screen demo this week.',
    attributes: [
      { id: 'team_size', name: 'Operations Team Size', type: 'range', min: 10, max: 200, unit: 'employees', required: true },
      { id: 'software_budget', name: 'Annual Software Budget', type: 'range', min: 2, max: 12, unit: 'Lakhs', required: false },
      { id: 'current_stack', name: 'Current Tool / System', type: 'options', optionsText: 'Manual Excel Sheets, Competitor Software, Custom In-House Tool', required: true },
      { id: 'timeline', name: 'Adoption Timeline', type: 'options', optionsText: 'Immediate / Within 15 Days, This Quarter, Exploring', required: true }
    ],
    questions: [
      { id: 'q1', type: 'range', question: 'How many team members or staff are currently handling your daily customer workflows?', weight: 25, required: true },
      { id: 'q2', type: 'choice', question: 'What software or tools are you currently utilizing to manage your operations?', weight: 25, required: true },
      { id: 'q3', type: 'choice', question: 'What is your timeline for implementing an automated digital management platform?', weight: 25, required: true },
      { id: 'q4', type: 'text', question: 'Can we schedule a 15-minute screen share demo for your leadership team this week?', weight: 25, required: true }
    ]
  },
  {
    id: 'whatsapp_crm',
    icon: '💬',
    name: 'WhatsApp Automation & CRM',
    category: 'Sales & B2B',
    personaId: 'sales_officer',
    taskCode: 'whatsapp_crm_sales',
    title: 'WhatsApp Automation & Multi-Agent CRM Sales Pitch',
    description: 'Outbound sales pitch for WhatsApp Business API chatbots, auto-itineraries, and automated customer lead generation.',
    systemPrompt: 'You are a high-performing SaaS Outbound Executive calling SME businesses to automate 70% of customer WhatsApp inquiries.',
    attributes: [
      { id: 'lead_volume', name: 'Monthly Lead Volume', type: 'range', min: 300, max: 5000, unit: 'leads/mo', required: true },
      { id: 'crm_budget', name: 'Monthly Software Budget', type: 'range', min: 5000, max: 30000, unit: 'INR/mo', required: true },
      { id: 'channels', name: 'Target Channels', type: 'options', optionsText: 'WhatsApp Only, Website + WhatsApp, Multi-Channel', required: true }
    ],
    questions: [
      { id: 'q1', type: 'range', question: 'How do you currently handle incoming customer booking inquiries on WhatsApp?', weight: 35, required: true },
      { id: 'q2', type: 'range', question: 'What is your approximate monthly volume of customer inquiries?', weight: 35, required: true },
      { id: 'q3', type: 'text', question: 'Would you be open for a 15-minute live screen-share demo tomorrow?', weight: 30, required: true }
    ]
  },
  {
    id: 'job_screening',
    icon: '💻',
    name: 'Senior React Developer',
    category: 'Hiring & HR',
    personaId: 'software_dev',
    taskCode: 'react_fullstack_screening',
    title: 'Senior Fullstack React & Node.js Developer Screening',
    description: 'Screen engineering candidates for commercial experience, expected compensation CTC, notice period, and technical depth.',
    systemPrompt: 'You are an objective Technical Talent Recruiter. Conduct a structured preliminary interview to verify years of hands-on experience, current and expected CTC, notice period, and core scalable system expertise.',
    attributes: [
      { id: 'experience', name: 'Commercial Experience', type: 'range', min: 3, max: 7, unit: 'years', required: true },
      { id: 'salary', name: 'Expected Salary (CTC)', type: 'range', min: 10, max: 22, unit: 'LPA', required: true },
      { id: 'notice_period', name: 'Notice Period', type: 'options', optionsText: 'Immediate, 15 Days, 30 Days, 60 Days', required: true },
      { id: 'work_mode', name: 'Work Mode Preference', type: 'options', optionsText: 'Remote, Hybrid, On-site', required: false }
    ],
    questions: [
      { id: 'q1', type: 'range', question: 'How many years of commercial software engineering experience do you have with modern stacks?', weight: 25, required: true },
      { id: 'q2', type: 'range', question: 'What is your current and expected annual CTC in LPA?', weight: 25, required: true },
      { id: 'q3', type: 'choice', question: 'What is your official notice period with your current employer?', weight: 25, required: true },
      { id: 'q4', type: 'text', question: 'Can you describe a challenging architectural or scaling problem you resolved recently?', weight: 25, required: true }
    ]
  },
  {
    id: 'python_ai',
    icon: '🤖',
    name: 'Python & AI Voice Engineer',
    category: 'Hiring & HR',
    personaId: 'software_dev',
    taskCode: 'python_ai_engineer_screening',
    title: 'AI & Python Speech / LLM Engineer Screening',
    description: 'Screening specialized Python engineers experienced with WebRTC, LiveKit, Whisper STT, and real-time voice agents.',
    systemPrompt: 'You are a Principal AI Talent Specialist. Screen candidates for async Python, LiveKit real-time audio pipelines, and generative voice agents.',
    attributes: [
      { id: 'ai_exp', name: 'Python & AI Experience', type: 'range', min: 2, max: 6, unit: 'years', required: true },
      { id: 'ctc', name: 'Expected Annual CTC', type: 'range', min: 15, max: 30, unit: 'LPA', required: true },
      { id: 'webrtc', name: 'Real-Time Audio / WebRTC Familiarity', type: 'boolean', required: true },
      { id: 'notice', name: 'Notice Period', type: 'options', optionsText: 'Immediate, 15 Days, 30 Days', required: true }
    ],
    questions: [
      { id: 'q1', type: 'range', question: 'What hands-on experience do you have building real-time audio or voice AI agents?', weight: 35, required: true },
      { id: 'q2', type: 'text', question: 'Have you worked with WebRTC frameworks like LiveKit or asynchronous Python pipelines?', weight: 35, required: true },
      { id: 'q3', type: 'choice', question: 'What is your current notice period and expected CTC?', weight: 30, required: true }
    ]
  },
  {
    id: 'business_loan',
    icon: '🏦',
    name: 'SME Business Loan',
    category: 'Banking & Finance',
    personaId: 'banking_officer',
    taskCode: 'sme_business_loan_screening',
    title: 'SME Business Loan & Credit Line Screening',
    description: 'Screen small and medium business owners for capital requirements, annual GST turnover, CIBIL score, and business vintage.',
    systemPrompt: 'You are a Senior Business Banking Executive. Guide the business borrower professionally through our unsecured working capital loan program, qualifying required loan amount, annual turnover, CIBIL, and vintage.',
    attributes: [
      { id: 'loan_amount', name: 'Required Loan Amount', type: 'range', min: 5, max: 50, unit: 'Lakhs', required: true },
      { id: 'turnover', name: 'Annual GST Turnover', type: 'range', min: 20, max: 150, unit: 'Lakhs', required: true },
      { id: 'min_cibil', name: 'Minimum CIBIL Score', type: 'number', min: 700, unit: 'points', required: true },
      { id: 'vintage', name: 'Business Vintage', type: 'range', min: 2, max: 15, unit: 'years', required: true }
    ],
    questions: [
      { id: 'q1', type: 'range', question: 'What is the loan or credit capital amount your business is currently looking to secure?', weight: 35, required: true },
      { id: 'q2', type: 'range', question: 'What was your approximate audited GST or annual business turnover during the last financial year?', weight: 35, required: true },
      { id: 'q3', type: 'text', question: 'How many years has your registered business enterprise been actively operating?', weight: 30, required: true }
    ]
  },
  {
    id: 'personal_loan',
    icon: '💳',
    name: 'Pre-Approved Personal Loan',
    category: 'Banking & Finance',
    personaId: 'banking_officer',
    taskCode: 'personal_loan_instant_approval',
    title: 'Pre-Approved Instant Personal Loan Verification',
    description: 'Eligibility check and rate verification for pre-approved low-interest personal loans for salaried employees.',
    systemPrompt: 'You are a friendly Banking Loan Officer verifying customer eligibility for pre-approved instant personal loans.',
    attributes: [
      { id: 'loan_amount', name: 'Required Loan Amount', type: 'range', min: 2, max: 20, unit: 'Lakhs', required: true },
      { id: 'salary', name: 'Monthly In-hand Salary', type: 'range', min: 35000, max: 250000, unit: 'INR/mo', required: true },
      { id: 'cibil', name: 'Target CIBIL Score', type: 'number', min: 720, unit: 'points', required: true }
    ],
    questions: [
      { id: 'q1', type: 'choice', question: 'Are you currently employed with a private company, MNC, or government sector?', weight: 30, required: true },
      { id: 'q2', type: 'range', question: 'What is your approximate monthly in-hand credited salary?', weight: 35, required: true },
      { id: 'q3', type: 'range', question: 'What loan amount are you looking for, and what repayment tenure do you prefer?', weight: 35, required: true }
    ]
  },
  {
    id: 'cab_partner',
    icon: '🚖',
    name: 'Cab Fleet Owner Onboarding',
    category: 'Travel & Logistics',
    personaId: 'travel_agent',
    taskCode: 'cab_fleet_partner_onboarding',
    title: 'Cab Fleet Partner & Driver Onboarding',
    description: 'Call commercial vehicle owners and cab operators to verify fleet count, operating cities, model years, and commercial permits.',
    systemPrompt: 'You are a Fleet Partnerships Lead for the Cab Booking platform. Call vehicle owners to explain partner earnings, verify fleet size, vehicle condition, operating hub, and commercial permits.',
    attributes: [
      { id: 'fleet_size', name: 'Active Fleet Size', type: 'range', min: 1, max: 15, unit: 'cabs', required: true },
      { id: 'vehicle_year', name: 'Vehicle Model Year', type: 'range', min: 2018, max: 2026, unit: 'year', required: true },
      { id: 'operating_city', name: 'Operating Hub City', type: 'options', optionsText: 'Patna, Delhi NCR, Bangalore, Mumbai, Kolkata', required: true },
      { id: 'commercial_permit', name: 'Commercial Yellow Permit & Fitness', type: 'boolean', required: true }
    ],
    questions: [
      { id: 'q1', type: 'range', question: 'How many commercial vehicles or cabs do you currently own or operate in your fleet?', weight: 30, required: true },
      { id: 'q2', type: 'choice', question: 'In which primary city or airport hub are you looking to attach your vehicles?', weight: 30, required: true },
      { id: 'q3', type: 'text', question: 'Are all vehicle commercial permits, tourist fitness, and insurance policies currently valid and active?', weight: 40, required: true }
    ]
  },
  {
    id: 'real_estate_commercial',
    icon: '🏠',
    name: 'Commercial Retail Space Leasing',
    category: 'Real Estate & Property',
    personaId: 'real_estate_advisor',
    taskCode: 'commercial_retail_space_leasing',
    title: 'Prime Retail Shop & Commercial Space Leasing',
    description: 'Lease prime commercial spaces, retail storefronts, and office floors to brands, banks, and retail chains.',
    systemPrompt: 'You are a Commercial Real Estate Advisory Director. Qualify retail brands, verify required square footage, rental budget, and lease duration.',
    attributes: [
      { id: 'area_sqft', name: 'Commercial Floor Space', type: 'range', min: 800, max: 4000, unit: 'sq ft', required: true },
      { id: 'rental_budget', name: 'Monthly Rental Budget', type: 'range', min: 50000, max: 300000, unit: 'INR/mo', required: true },
      { id: 'zone', name: 'Preferred Market Zone', type: 'options', optionsText: 'Main High Street, IT Corridor, Commercial Complex, Mall Frontage', required: true }
    ],
    questions: [
      { id: 'q1', type: 'range', question: 'What commercial carpet area in square feet is required for your brand outlet or office?', weight: 35, required: true },
      { id: 'q2', type: 'range', question: 'What is your planned monthly rental budget allocated for this prime space?', weight: 35, required: true },
      { id: 'q3', type: 'text', question: 'Can we arrange a site visit with our property manager this week?', weight: 30, required: true }
    ]
  },
  {
    id: 'customer_care_churn',
    icon: '🎧',
    name: 'VIP Customer Care & Retention',
    category: 'Support & Retention',
    personaId: 'customer_support',
    taskCode: 'vip_churn_prevention_feedback',
    title: 'VIP Inactive Customer Retention & CSAT Feedback',
    description: 'Call inactive high-value users to resolve previous service issues, gather CSAT feedback, and offer customized loyalty credits.',
    systemPrompt: 'You are a VIP Customer Experience Specialist. Empathize sincerely with any past ride/order grievance, resolve pending concerns, and offer a renewal discount credit.',
    attributes: [
      { id: 'previous_rides', name: 'Past Lifetime Usage', type: 'range', min: 5, max: 50, unit: 'rides', required: true },
      { id: 'satisfaction', name: 'Recent Experience Rating', type: 'range', min: 1, max: 5, unit: 'stars', required: true },
      { id: 'primary_issue', name: 'Reported Feedback Category', type: 'options', optionsText: 'Driver Behavior, High Pricing, App Technical Issue, Vehicle Cleanliness', required: true },
      { id: 'reactivate', name: 'Willing to Re-activate', type: 'boolean', required: true }
    ],
    questions: [
      { id: 'q1', type: 'text', question: 'We noticed you have not booked with us recently. Was there any issue with your last service experience?', weight: 40, required: true },
      { id: 'q2', type: 'range', question: 'How would you rate our overall vehicle comfort and driver punctuality out of 5 stars?', weight: 30, required: true },
      { id: 'q3', type: 'choice', question: 'If we add a flat Rs. 150 loyalty credit to your wallet today, would you be happy to take your next ride with us?', weight: 30, required: true }
    ]
  },
  {
    id: 'edtech_counseling',
    icon: '🎓',
    name: 'Executive AI & Tech Certification',
    category: 'Education & Learning',
    personaId: 'education_advisor',
    taskCode: 'executive_data_science_course',
    title: 'Executive Data Science & AI Certification Counseling',
    description: 'Counsel working professionals for executive certification in AI, Machine Learning, and Big Data Engineering.',
    systemPrompt: 'You are an Executive Admissions Counselor at our Tech Institute. Inquire about current career profile, assess technical aptitude, and schedule a faculty demo.',
    attributes: [
      { id: 'work_exp', name: 'Professional Work Experience', type: 'range', min: 1, max: 8, unit: 'years', required: true },
      { id: 'course_fee', name: 'Program Budget Readiness', type: 'range', min: 50000, max: 150000, unit: 'INR', required: true },
      { id: 'batch_pref', name: 'Class Schedule Preference', type: 'options', optionsText: 'Weekend Live Batches, Evening Weekdays, Self-Paced', required: true }
    ],
    questions: [
      { id: 'q1', type: 'range', question: 'What is your current domain or role, and how many years of work experience do you have?', weight: 35, required: true },
      { id: 'q2', type: 'text', question: 'What is your primary goal for taking up this AI and Data Science specialization?', weight: 35, required: true },
      { id: 'q3', type: 'choice', question: 'Do weekend live interactive cohorts fit your schedule better, or weekday evenings?', weight: 30, required: true }
    ]
  }
];

export default function PersonaTasksManager({ onNavigateToResponses }) {
  const [selectedPersona, setSelectedPersona] = useState('all');
  const [selectedCategory, setSelectedCategory] = useState('all');
  const [tasks, setTasks] = useState([]);
  const [isLoading, setIsLoading] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  
  // Modal / Editor state
  const [isEditorOpen, setIsEditorOpen] = useState(false);
  const [editingTask, setEditingTask] = useState(null);
  const [isDialModalOpen, setIsDialModalOpen] = useState(false);
  const [dialTargetTask, setDialTargetTask] = useState(null);
  const [dialPhone, setDialPhone] = useState('');
  const [dialName, setDialName] = useState('');
  const [isDialing, setIsDialing] = useState(false);
  const [dialResult, setDialResult] = useState(null);

  // Per-Persona RAG Knowledge Base state
  const [ragDocs, setRagDocs] = useState([]);
  const [ragTitle, setRagTitle] = useState('');
  const [ragContent, setRagContent] = useState('');
  const [ragFileName, setRagFileName] = useState('');
  const [ragLanguage, setRagLanguage] = useState('All');
  const [ragSaving, setRagSaving] = useState(false);

  const loadRagDocs = async (personaId) => {
    try {
      const q = personaId && personaId !== 'all' ? `?personaId=${encodeURIComponent(personaId)}` : '';
      const res = await fetch(`/api/admin/persona/rag${q}`);
      if (res.ok) {
        const data = await res.json();
        setRagDocs(data.items || []);
      }
    } catch { /* ignore */ }
  };

  useEffect(() => {
    loadRagDocs(selectedPersona);
  }, [selectedPersona]);

  const handleAddRagDoc = async (e) => {
    e.preventDefault();
    const targetPersona = selectedPersona !== 'all' ? selectedPersona : 'kids';
    if (!ragTitle.trim() || !ragContent.trim()) return;
    setRagSaving(true);
    try {
      const res = await fetch('/api/admin/persona/rag', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          personaId: targetPersona,
          title: ragTitle.trim(),
          fileName: ragFileName || `${ragTitle.trim().toLowerCase().replace(/\s+/g, '_')}.txt`,
          contentText: ragContent.trim(),
          language: ragLanguage,
        }),
      });
      if (res.ok) {
        setRagTitle('');
        setRagContent('');
        setRagFileName('');
        await loadRagDocs(selectedPersona);
      }
    } finally {
      setRagSaving(false);
    }
  };

  const handleDeleteRagDoc = async (id) => {
    await fetch(`/api/admin/persona/rag/${id}`, { method: 'DELETE' });
    await loadRagDocs(selectedPersona);
  };

  // Form states for Create/Edit
  const [formData, setFormData] = useState({
    personaId: 'sales_officer',
    taskCode: '',
    title: '',
    description: '',
    systemPrompt: '',
    attributes: [
      { id: 'budget', name: 'Investment Budget', type: 'range', min: 15, max: 30, unit: 'Lakhs', required: true },
      { id: 'space', name: 'Commercial Space', type: 'range', min: 800, max: 2000, unit: 'sq ft', required: true },
      { id: 'tier', name: 'Target City Tier', type: 'options', optionsText: 'Metro / Tier 1, Tier 2 City, Tier 3 Town', required: true },
      { id: 'prior_exp', name: 'Prior Retail Experience', type: 'boolean', required: false }
    ],
    questions: [
      { id: 'q1', type: 'range', question: 'What is your tentative investment budget allocated for setting up this venture?', weight: 25, required: true },
      { id: 'q2', type: 'range', question: 'How much commercial space in square feet do you own or plan to lease?', weight: 25, required: true },
      { id: 'q3', type: 'choice', question: 'Which city and prime location are you targeting?', weight: 25, required: true },
      { id: 'q4', type: 'text', question: 'Have you previously managed a retail or customer-facing business?', weight: 25, required: false }
    ],
    requirementCriteria: {},
    targetPhoneNumbersText: '',
    telephonyProvider: 'livekit',
    status: 'active'
  });

  const fetchTasks = async () => {
    setIsLoading(true);
    try {
      const res = await fetch('/api/admin/persona/tasks');
      const data = await res.json();
      setTasks(Array.isArray(data) ? data : []);
    } catch (err) {
      console.error('Failed to load persona tasks:', err);
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    fetchTasks();
  }, []);

  const openNewTaskModal = () => {
    setEditingTask(null);
    setFormData({
      personaId: selectedPersona !== 'all' ? selectedPersona : 'sales_officer',
      taskCode: '',
      title: '',
      description: '',
      systemPrompt: 'You are an objective and professional voice agent calling candidates/clients. Ask questions clearly and evaluate requirements.',
      attributes: [
        { id: 'budget', name: 'Investment Budget', type: 'range', min: 15, max: 30, unit: 'Lakhs', required: true },
        { id: 'space', name: 'Commercial Space', type: 'range', min: 800, max: 2000, unit: 'sq ft', required: true },
        { id: 'tier', name: 'Target City Tier', type: 'options', optionsText: 'Metro / Tier 1, Tier 2 City, Tier 3 Town', required: true },
        { id: 'prior_exp', name: 'Prior Retail Experience', type: 'boolean', required: false }
      ],
      questions: [
        { id: 'q1', type: 'range', question: 'What is your tentative investment budget allocated for setting up this venture?', weight: 25, required: true },
        { id: 'q2', type: 'range', question: 'How much commercial space in square feet do you own or plan to lease?', weight: 25, required: true },
        { id: 'q3', type: 'choice', question: 'Which city and prime location are you targeting?', weight: 25, required: true },
        { id: 'q4', type: 'text', question: 'Have you previously managed a retail or customer-facing business?', weight: 25, required: false }
      ],
      requirementCriteria: {},
      targetPhoneNumbersText: '+919876543210\n+919811223344',
      telephonyProvider: 'livekit',
      status: 'active'
    });
    setIsEditorOpen(true);
  };

  const applyPreset = (preset) => {
    setFormData(prev => ({
      ...prev,
      personaId: preset.personaId,
      taskCode: preset.taskCode,
      title: preset.title,
      description: preset.description,
      systemPrompt: preset.systemPrompt,
      attributes: JSON.parse(JSON.stringify(preset.attributes)),
      questions: JSON.parse(JSON.stringify(preset.questions))
    }));
  };

  const openEditTaskModal = (task) => {
    setEditingTask(task);
    
    // Parse questions safely
    let questions = [];
    try {
      questions = typeof task.questions === 'string' ? JSON.parse(task.questions) : task.questions;
      if (!Array.isArray(questions)) questions = [];
    } catch {
      questions = [];
    }

    // Parse attributes or migrate gracefully from legacy salary_range/experience_range/criteria_options
    let attributes = [];
    try {
      attributes = typeof task.attributes === 'string' ? JSON.parse(task.attributes) : (task.attributes || []);
    } catch {
      attributes = [];
    }

    if (!Array.isArray(attributes) || attributes.length === 0) {
      attributes = [];
      let sal = null;
      try {
        sal = typeof task.salary_range === 'string' ? JSON.parse(task.salary_range) : task.salary_range;
      } catch {}
      if (sal && (sal.min || sal.max)) {
        attributes.push({
          id: 'salary_budget',
          name: 'Budget / Compensation',
          type: 'range',
          min: sal.min || 0,
          max: sal.max || 0,
          unit: sal.unit || 'LPA',
          required: true
        });
      }

      let exp = null;
      try {
        exp = typeof task.experience_range === 'string' ? JSON.parse(task.experience_range) : task.experience_range;
      } catch {}
      if (exp && (exp.min || exp.max)) {
        attributes.push({
          id: 'experience_req',
          name: 'Experience Requirement',
          type: 'range',
          min: exp.min || 0,
          max: exp.max || 0,
          unit: exp.unit || 'years',
          required: true
        });
      }

      let rawOpts = [];
      try {
        rawOpts = typeof task.criteria_options === 'string' ? JSON.parse(task.criteria_options) : (task.criteria_options || []);
      } catch {}
      if (Array.isArray(rawOpts)) {
        rawOpts.forEach((o, i) => {
          attributes.push({
            id: `opt_${i}`,
            name: o.category || `Criteria ${i + 1}`,
            type: 'options',
            optionsText: Array.isArray(o.options) ? o.options.join(', ') : (o.optionsText || ''),
            required: true
          });
        });
      }
    }

    let targets = [];
    try {
      targets = typeof task.target_phone_numbers === 'string' ? JSON.parse(task.target_phone_numbers) : (task.target_phone_numbers || []);
    } catch {
      targets = [];
    }

    setFormData({
      personaId: task.persona_id,
      taskCode: task.task_code,
      title: task.title,
      description: task.description || '',
      systemPrompt: task.system_prompt || '',
      attributes: attributes.length ? attributes : [
        { id: 'attr_1', name: 'Primary Requirement', type: 'range', min: 10, max: 20, unit: 'Lakhs', required: true }
      ],
      questions: questions.length ? questions : [{ id: 'q1', type: 'text', question: '', weight: 100, required: true }],
      requirementCriteria: task.requirement_criteria || {},
      targetPhoneNumbersText: Array.isArray(targets) ? targets.join('\n') : '',
      telephonyProvider: task.telephony_provider || 'livekit',
      status: task.status || 'active'
    });
    setIsEditorOpen(true);
  };

  const handleAddQuestion = () => {
    setFormData(prev => ({
      ...prev,
      questions: [
        ...prev.questions,
        { id: `q${prev.questions.length + 1}`, type: 'text', question: '', weight: 25, required: true }
      ]
    }));
  };

  const handleUpdateQuestion = (index, field, value) => {
    setFormData(prev => {
      const updated = [...prev.questions];
      updated[index] = { ...updated[index], [field]: value };
      return { ...prev, questions: updated };
    });
  };

  const handleRemoveQuestion = (index) => {
    setFormData(prev => ({
      ...prev,
      questions: prev.questions.filter((_, i) => i !== index)
    }));
  };

  const handleAddAttribute = () => {
    setFormData(prev => ({
      ...prev,
      attributes: [
        ...prev.attributes,
        {
          id: `attr_${Date.now()}`,
          name: `Custom Requirement ${prev.attributes.length + 1}`,
          type: 'range',
          min: 0,
          max: 0,
          unit: 'units',
          optionsText: '',
          required: true
        }
      ]
    }));
  };

  const handleUpdateAttribute = (index, field, value) => {
    setFormData(prev => {
      const updated = [...prev.attributes];
      updated[index] = { ...updated[index], [field]: value };
      return { ...prev, attributes: updated };
    });
  };

  const handleRemoveAttribute = (index) => {
    setFormData(prev => ({
      ...prev,
      attributes: prev.attributes.filter((_, i) => i !== index)
    }));
  };

  const handleSaveTask = async (e) => {
    e.preventDefault();
    if (!formData.title || !formData.taskCode) {
      alert('Task Title and Task Code are required');
      return;
    }

    // Parse target phones
    const targets = formData.targetPhoneNumbersText
      .split(/[\n,]+/)
      .map(p => p.trim())
      .filter(p => p.length > 5);

    // Derive fallback salary and experience range if present in attributes
    const salAttr = formData.attributes.find(a => 
      a.id?.toLowerCase().includes('salary') || 
      a.id?.toLowerCase().includes('budget') || 
      a.name?.toLowerCase().includes('salary') || 
      a.name?.toLowerCase().includes('budget') ||
      a.unit === 'LPA'
    );
    const expAttr = formData.attributes.find(a => 
      a.id?.toLowerCase().includes('exp') || 
      a.name?.toLowerCase().includes('exp') ||
      a.unit === 'years'
    );

    const payload = {
      PersonaId: formData.personaId,
      TaskCode: formData.taskCode.toLowerCase().replace(/\s+/g, '_'),
      Title: formData.title,
      Description: formData.description,
      SystemPrompt: formData.systemPrompt,
      Attributes: formData.attributes,
      // Backward compatibility fallback for legacy readers
      SalaryRange: salAttr ? { min: salAttr.min || 0, max: salAttr.max || 0, unit: salAttr.unit || 'LPA' } : { min: 0, max: 0, unit: 'LPA' },
      ExperienceRange: expAttr ? { min: expAttr.min || 0, max: expAttr.max || 0, unit: expAttr.unit || 'years' } : { min: 0, max: 0, unit: 'years' },
      CriteriaOptions: formData.attributes.filter(a => a.type === 'options').map(a => ({
        category: a.name,
        key: (a.id || a.name).toLowerCase().replace(/[^a-z0-9]/g, '_'),
        options: (a.optionsText || '').split(',').map(s => s.trim()).filter(Boolean)
      })),
      Questions: formData.questions.filter(q => q.question.trim()),
      RequirementCriteria: formData.requirementCriteria,
      TargetPhoneNumbers: targets,
      TelephonyProvider: formData.telephonyProvider || 'livekit',
      Status: formData.status
    };

    try {
      const url = editingTask 
        ? `/api/admin/persona/tasks/${editingTask.id}` 
        : '/api/admin/persona/tasks';
      const method = editingTask ? 'PUT' : 'POST';

      const res = await fetch(url, {
        method,
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload)
      });

      if (!res.ok) {
        const errData = await res.json();
        throw new Error(errData.error || 'Failed to save task');
      }

      setIsEditorOpen(false);
      fetchTasks();
    } catch (err) {
      alert('Error saving task: ' + err.message);
    }
  };

  const handleDeleteTask = async (id, title) => {
    if (!confirm(`Are you sure you want to delete task "${title}"?`)) return;
    try {
      const res = await fetch(`/api/admin/persona/tasks/${id}`, { method: 'DELETE' });
      if (res.ok) {
        fetchTasks();
      } else {
        alert('Failed to delete task');
      }
    } catch (err) {
      alert('Error deleting task: ' + err.message);
    }
  };

  const handleTriggerSingleCall = async (e) => {
    e.preventDefault();
    if (!dialPhone.trim() || !dialTargetTask) return;
    setIsDialing(true);
    setDialResult(null);

    try {
      const res = await fetch(`/api/admin/persona/tasks/${dialTargetTask.id}/trigger-call`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          PhoneNumber: dialPhone.trim(),
          UserName: dialName.trim() || undefined
        })
      });

      const data = await res.json();
      if (!res.ok) throw new Error(data.error || 'Call dispatch failed');
      setDialResult({
        success: true,
        message: data.message,
        roomName: data.roomName,
        callSessionId: data.callSessionId
      });
    } catch (err) {
      setDialResult({
        success: false,
        message: err.message
      });
    } finally {
      setIsDialing(false);
    }
  };

  const visiblePersonas = selectedCategory === 'all'
    ? MASTER_PERSONAS
    : MASTER_PERSONAS.filter(m => m.category === selectedCategory);

  const filteredTasks = tasks.filter(t => {
    const q = searchQuery.toLowerCase();
    const matchSearch = !q || 
      t.title?.toLowerCase().includes(q) || 
      t.task_code?.toLowerCase().includes(q) || 
      t.persona_id?.toLowerCase().includes(q) ||
      t.description?.toLowerCase().includes(q);

    const master = MASTER_PERSONAS.find(m => m.id === t.persona_id);
    const matchCategory = selectedCategory === 'all' || (master && master.category === selectedCategory);
    const matchPersona = selectedPersona === 'all' || t.persona_id === selectedPersona;

    return matchSearch && matchCategory && matchPersona;
  });

  return (
    <div style={{ padding: '16px 20px', maxWidth: '1440px', margin: '0 auto', color: '#1e293b' }}>
      {/* Per-Persona RAG Knowledge Base & Public Chat URL */}
      <div style={{ background: '#ffffff', border: '1px solid #e2e8f0', borderRadius: '12px', padding: '16px', marginBottom: '20px', boxShadow: '0 1px 3px rgba(15,23,42,0.05)' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px', marginBottom: '12px' }}>
          <div>
            <h3 style={{ margin: 0, fontSize: '16px', color: '#0f172a' }}>📚 Persona RAG Knowledge Base ({selectedPersona === 'all' ? 'kids (default)' : selectedPersona})</h3>
            <div style={{ fontSize: '12px', color: '#64748b', marginTop: '2px' }}>
              Upload multiple RAG files/knowledge docs per persona. Public Chat URL:{' '}
              <a href={`#/chat/${selectedPersona === 'all' ? 'kids' : selectedPersona}`} style={{ color: '#2563eb', fontWeight: 600 }}>
                {window.location.origin}/#/chat/{selectedPersona === 'all' ? 'kids' : selectedPersona}
              </a>
            </div>
          </div>
          <span style={{ fontSize: '12px', fontWeight: 600, color: '#059669', background: '#ecfdf5', padding: '4px 10px', borderRadius: '999px' }}>
            {ragDocs.length} RAG Docs
          </span>
        </div>

        <form onSubmit={handleAddRagDoc} style={{ display: 'grid', gridTemplateColumns: '1fr 140px 180px auto', gap: '8px', alignItems: 'center', marginBottom: '10px' }}>
          <input
            type="text"
            placeholder="RAG Document Title (e.g. Kids Science Facts)"
            value={ragTitle}
            onChange={(e) => setRagTitle(e.target.value)}
            style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px' }}
            required
          />
          <select value={ragLanguage} onChange={(e) => setRagLanguage(e.target.value)} style={{ padding: '8px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px' }}>
            <option value="All">All Languages</option>
            <option value="English">English</option>
            <option value="Hindi">Hindi</option>
            <option value="Hinglish">Hinglish</option>
          </select>
          <input
            type="file"
            accept=".txt,.md,.json,.csv"
            onChange={(e) => {
              const file = e.target.files?.[0];
              if (!file) return;
              setRagFileName(file.name);
              if (!ragTitle) setRagTitle(file.name.replace(/\.[^/.]+$/, ''));
              const reader = new FileReader();
              reader.onload = (ev) => setRagContent(String(ev.target?.result || ''));
              reader.readAsText(file);
            }}
            style={{ fontSize: '12px' }}
          />
          <button type="submit" disabled={ragSaving} style={{ padding: '8px 14px', borderRadius: '8px', border: 'none', background: '#2563eb', color: '#fff', fontWeight: 600, fontSize: '13px', cursor: 'pointer' }}>
            {ragSaving ? 'Saving...' : '+ Add RAG'}
          </button>
        </form>

        <textarea
          rows={2}
          placeholder="Or paste RAG knowledge text directly here..."
          value={ragContent}
          onChange={(e) => setRagContent(e.target.value)}
          style={{ width: '100%', padding: '8px 10px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '12.5px', marginBottom: '10px', boxSizing: 'border-box' }}
        />

        {ragDocs.length > 0 && (
          <div style={{ display: 'flex', flexWrap: 'wrap', gap: '8px' }}>
            {ragDocs.map((doc) => (
              <div key={doc.id} style={{ display: 'flex', alignItems: 'center', gap: '8px', background: '#f8fafc', border: '1px solid #e2e8f0', borderRadius: '8px', padding: '6px 10px', fontSize: '12px' }}>
                <span style={{ fontWeight: 600, color: '#0f172a' }}>{doc.title}</span>
                <span style={{ color: '#64748b' }}>({doc.persona_id} • {doc.language})</span>
                <button type="button" onClick={() => handleDeleteRagDoc(doc.id)} style={{ border: 'none', background: 'transparent', color: '#ef4444', cursor: 'pointer', fontWeight: 700 }}>✕</button>
              </div>
            ))}
          </div>
        )}
      </div>
      {/* Header Banner (Clean White Card) */}
      <div style={{
        background: '#ffffff',
        border: '1px solid #e2e8f0',
        borderRadius: '12px',
        padding: '16px 22px',
        marginBottom: '18px',
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center',
        boxShadow: '0 1px 3px rgba(0,0,0,0.04)'
      }}>
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '4px' }}>
            <span style={{ fontSize: '22px' }}>🎯</span>
            <h1 style={{ margin: 0, fontSize: '18px', fontWeight: 800, color: '#0f172a' }}>
              Persona Tasks & Questionnaire Engine
            </h1>
          </div>
          <p style={{ margin: 0, fontSize: '12.5px', color: '#64748b', maxWidth: '800px', lineHeight: 1.4 }}>
            Each Master Persona (Software Dev, Sales Officer, Banking, etc.) can run multiple specialized sub-tasks.
            Define interview/pitch questionnaires, specify requirement criteria, paste contact lists, and auto-score every call out of 100%.
          </p>
        </div>

        <div style={{ display: 'flex', gap: '8px' }}>
          <button 
            onClick={openNewTaskModal}
            className="btn-primary"
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '6px',
              padding: '8px 16px',
              background: '#2563eb',
              borderRadius: '8px',
              fontWeight: 700,
              fontSize: '12.5px',
              border: 'none',
              cursor: 'pointer',
              color: '#ffffff'
            }}
          >
            <Plus size={15} /> Create New Persona Task
          </button>
          
          <button 
            onClick={() => onNavigateToResponses && onNavigateToResponses()}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '6px',
              padding: '8px 14px',
              background: '#f8fafc',
              border: '1px solid #cbd5e1',
              borderRadius: '8px',
              fontWeight: 600,
              fontSize: '12.5px',
              color: '#2563eb',
              cursor: 'pointer'
            }}
          >
            <ExternalLink size={14} /> View Call Responses & Scores
          </button>
        </div>
      </div>

      {/* Category Filter Tabs */}
      <div style={{ marginBottom: '10px' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '6px' }}>
          <span style={{ fontSize: '11px', fontWeight: 700, color: '#64748b', textTransform: 'uppercase', letterSpacing: '0.5px' }}>
            Browse By Category
          </span>
          <span style={{ fontSize: '11px', color: '#94a3b8' }}>•</span>
          <span style={{ fontSize: '11px', color: '#64748b' }}>
            {selectedCategory === 'all' ? 'Showing all business domains' : selectedCategory}
          </span>
        </div>
        <div style={{ display: 'flex', flexWrap: 'wrap', gap: '6px', paddingBottom: '4px' }}>
          {CATEGORIES.map(cat => {
            const isSelected = selectedCategory === cat.id;
            const count = cat.id === 'all' 
              ? tasks.length 
              : tasks.filter(t => {
                  const m = MASTER_PERSONAS.find(p => p.id === t.persona_id);
                  return m && m.category === cat.id;
                }).length;

            return (
              <button
                key={cat.id}
                onClick={() => {
                  setSelectedCategory(cat.id);
                  setSelectedPersona('all');
                }}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: '6px',
                  padding: '5px 12px',
                  borderRadius: '20px',
                  border: isSelected ? '1.5px solid #2563eb' : '1px solid #e2e8f0',
                  background: isSelected ? '#eff6ff' : '#ffffff',
                  color: isSelected ? '#1d4ed8' : '#475569',
                  fontWeight: isSelected ? 700 : 500,
                  fontSize: '11.5px',
                  cursor: 'pointer',
                  whiteSpace: 'nowrap',
                  transition: 'all 0.15s ease'
                }}
              >
                <span>{cat.icon}</span>
                <span>{cat.name}</span>
                <span style={{
                  fontSize: '10px',
                  padding: '1px 6px',
                  borderRadius: '10px',
                  background: isSelected ? '#2563eb' : '#f1f5f9',
                  color: isSelected ? '#ffffff' : '#64748b',
                  fontWeight: 700
                }}>
                  {count}
                </span>
              </button>
            );
          })}
        </div>
      </div>

      {/* Master Persona Sub-Filter Tabs */}
      <div style={{ display: 'flex', flexWrap: 'wrap', gap: '6px', marginBottom: '16px', paddingBottom: '4px' }}>
        <button
          onClick={() => setSelectedPersona('all')}
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: '6px',
            padding: '5px 12px',
            borderRadius: '8px',
            border: selectedPersona === 'all' ? '1px solid #2563eb' : '1px solid #e2e8f0',
            background: selectedPersona === 'all' ? '#2563eb' : '#ffffff',
            color: selectedPersona === 'all' ? '#ffffff' : '#475569',
            fontWeight: 600,
            fontSize: '11.5px',
            cursor: 'pointer',
            whiteSpace: 'nowrap'
          }}
        >
          <span>🌐</span> All Personas {selectedCategory !== 'all' ? `in ${selectedCategory}` : ''}
        </button>

        {visiblePersonas.map(mp => {
          const isSelected = selectedPersona === mp.id;
          const count = tasks.filter(t => t.persona_id === mp.id).length;
          return (
            <button
              key={mp.id}
              onClick={() => setSelectedPersona(mp.id)}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '6px',
                padding: '5px 12px',
                borderRadius: '8px',
                border: isSelected ? '1px solid #2563eb' : '1px solid #e2e8f0',
                background: isSelected ? '#2563eb' : '#ffffff',
                color: isSelected ? '#ffffff' : '#475569',
                fontWeight: 600,
                fontSize: '11.5px',
                cursor: 'pointer',
                whiteSpace: 'nowrap'
              }}
            >
              <span>{mp.icon}</span>
              <span>{mp.name}</span>
              <span style={{
                fontSize: '10px',
                padding: '1px 5px',
                borderRadius: '10px',
                background: isSelected ? 'rgba(255,255,255,0.25)' : '#f1f5f9',
                color: isSelected ? '#ffffff' : '#64748b',
                fontWeight: 700
              }}>
                {count}
              </span>
            </button>
          );
        })}
      </div>

      {/* Search & Stats Bar */}
      <div style={{
        display: 'flex',
        justifyContent: 'space-between',
        alignItems: 'center',
        marginBottom: '16px',
        gap: '12px',
        flexWrap: 'wrap',
        background: '#ffffff',
        padding: '10px 14px',
        borderRadius: '10px',
        border: '1px solid #e2e8f0',
        boxShadow: '0 1px 3px rgba(0,0,0,0.03)'
      }}>
        <div style={{ position: 'relative', minWidth: '280px', flex: '1', maxWidth: '420px' }}>
          <Search size={14} style={{ position: 'absolute', left: '10px', top: '9px', color: '#94a3b8' }} />
          <input 
            type="text"
            placeholder="Search sub-tasks by title, code, or keyword..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            style={{
              width: '100%',
              padding: '6px 10px 6px 30px',
              background: '#ffffff',
              border: '1px solid #cbd5e1',
              borderRadius: '6px',
              color: '#0f172a',
              fontSize: '11.5px',
              outline: 'none',
              boxSizing: 'border-box'
            }}
          />
        </div>

        <div style={{ display: 'flex', gap: '8px', alignItems: 'center' }}>
          <span style={{ fontSize: '11.5px', color: '#64748b' }}>
            Showing <strong>{filteredTasks.length}</strong> tasks
          </span>
          <button
            onClick={fetchTasks}
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '4px',
              padding: '5px 10px',
              background: '#f8fafc',
              border: '1px solid #cbd5e1',
              borderRadius: '6px',
              color: '#334155',
              fontSize: '11.5px',
              cursor: 'pointer'
            }}
          >
            <RefreshCw size={12} className={isLoading ? 'spin' : ''} /> Refresh
          </button>
        </div>
      </div>

      {/* Task List Data Table (Clean White Background) */}
      {isLoading ? (
        <div style={{ textAlign: 'center', padding: '40px', color: '#64748b', fontSize: '12px' }}>
          Loading persona tasks...
        </div>
      ) : filteredTasks.length === 0 ? (
        <div style={{
          textAlign: 'center',
          padding: '40px 20px',
          background: '#ffffff',
          border: '1px dashed #cbd5e1',
          borderRadius: '10px',
          color: '#64748b',
          fontSize: '12px'
        }}>
          <Target size={32} style={{ margin: '0 auto 12px', color: '#2563eb' }} />
          <h3 style={{ margin: '0 0 6px', color: '#0f172a', fontSize: '15px' }}>No Tasks Found for this Persona</h3>
          <p style={{ margin: '0 0 16px', fontSize: '12px' }}>
            Create sub-tasks like "WhatsApp Sales Pitch" or "Senior React Dev Screening" to start calling contacts.
          </p>
          <button 
            onClick={openNewTaskModal}
            style={{
              padding: '6px 14px',
              background: '#2563eb',
              border: 'none',
              borderRadius: '6px',
              color: '#ffffff',
              fontWeight: 600,
              fontSize: '12px',
              cursor: 'pointer'
            }}
          >
            + Create First Sub-Task
          </button>
        </div>
      ) : (
        <div style={{
          background: '#ffffff',
          border: '1px solid #e2e8f0',
          borderRadius: '10px',
          overflow: 'hidden',
          boxShadow: '0 1px 4px rgba(0,0,0,0.04)'
        }}>
          <table style={{ width: '100%', borderCollapse: 'collapse', textAlign: 'left', fontSize: '11.5px', background: '#ffffff' }}>
            <thead>
              <tr style={{ background: '#f8fafc', borderBottom: '1px solid #e2e8f0', color: '#475569' }}>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>MASTER PERSONA</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>SUB-TASK TITLE & CODE</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>🎯 TASK ATTRIBUTES & CRITERIA</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>EVALUATION QUESTIONS</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>TARGET CONTACTS</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px' }}>STATUS</th>
                <th style={{ padding: '9px 12px', fontWeight: 700, fontSize: '11px', textAlign: 'right' }}>ACTIONS</th>
              </tr>
            </thead>
            <tbody>
              {filteredTasks.map((task, idx) => {
                let questions = [];
                try {
                  questions = typeof task.questions === 'string' ? JSON.parse(task.questions) : (task.questions || []);
                } catch { questions = []; }

                let targets = [];
                try {
                  targets = typeof task.target_phone_numbers === 'string' ? JSON.parse(task.target_phone_numbers) : (task.target_phone_numbers || []);
                } catch { targets = []; }

                let attributes = [];
                try {
                  attributes = typeof task.attributes === 'string' ? JSON.parse(task.attributes) : (task.attributes || []);
                } catch {}

                if (!Array.isArray(attributes) || attributes.length === 0) {
                  attributes = [];
                  let sal = null;
                  try { sal = typeof task.salary_range === 'string' ? JSON.parse(task.salary_range) : task.salary_range; } catch {}
                  if (sal && (sal.min || sal.max)) {
                    attributes.push({ name: 'Budget / CTC', type: 'range', min: sal.min, max: sal.max, unit: sal.unit || 'LPA' });
                  }
                  let exp = null;
                  try { exp = typeof task.experience_range === 'string' ? JSON.parse(task.experience_range) : task.experience_range; } catch {}
                  if (exp && (exp.min || exp.max)) {
                    attributes.push({ name: 'Experience', type: 'range', min: exp.min, max: exp.max, unit: exp.unit || 'years' });
                  }
                  let rawOpts = [];
                  try { rawOpts = typeof task.criteria_options === 'string' ? JSON.parse(task.criteria_options) : (task.criteria_options || []); } catch {}
                  if (Array.isArray(rawOpts)) {
                    rawOpts.forEach(o => {
                      attributes.push({ name: o.category || 'Option', type: 'options', optionsText: Array.isArray(o.options) ? o.options.join(', ') : o.optionsText });
                    });
                  }
                }

                const master = MASTER_PERSONAS.find(m => m.id === task.persona_id);

                return (
                  <tr 
                    key={task.id || idx}
                    style={{
                      borderBottom: '1px solid #f1f5f9',
                      background: '#ffffff',
                      transition: 'background 0.15s ease'
                    }}
                    onMouseEnter={e => e.currentTarget.style.background = '#f8fafc'}
                    onMouseLeave={e => e.currentTarget.style.background = '#ffffff'}
                  >
                    {/* Master Persona */}
                    <td style={{ padding: '9px 12px' }}>
                      <div style={{ display: 'flex', flexDirection: 'column', gap: '3px', alignItems: 'flex-start' }}>
                        <span style={{
                          padding: '2px 8px',
                          borderRadius: '6px',
                          background: '#f1f5f9',
                          border: '1px solid #e2e8f0',
                          color: '#1e293b',
                          fontSize: '11px',
                          fontWeight: 700,
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '5px'
                        }}>
                          <span>{master?.icon || '🤖'}</span>
                          <span>{master?.name ? master.name.split('(')[0].trim() : task.persona_id}</span>
                        </span>
                        {master?.category && (
                          <span style={{
                            fontSize: '9.5px',
                            color: '#64748b',
                            fontWeight: 600,
                            padding: '1px 6px',
                            borderRadius: '4px',
                            background: '#f8fafc',
                            border: '1px solid #e2e8f0'
                          }}>
                            {master.category}
                          </span>
                        )}
                      </div>
                    </td>

                    {/* Sub-Task Title & Code */}
                    <td style={{ padding: '9px 12px' }}>
                      <div style={{ fontWeight: 700, color: '#0f172a', fontSize: '12px' }}>
                        {task.title}
                      </div>
                      <div style={{ color: '#64748b', fontSize: '10.5px' }}>
                        <code>{task.task_code}</code>
                      </div>
                      <div style={{ marginTop: '4px' }}>
                        <span style={{
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '3px',
                          padding: '2px 7px',
                          borderRadius: '4px',
                          fontSize: '10px',
                          fontWeight: 700,
                          background: (task.telephony_provider === 'twilio') ? '#fef2f2' : (task.telephony_provider === 'exotel') ? '#f0fdf4' : '#f5f3ff',
                          color: (task.telephony_provider === 'twilio') ? '#dc2626' : (task.telephony_provider === 'exotel') ? '#16a34a' : '#7c3aed',
                          border: `1px solid ${(task.telephony_provider === 'twilio') ? '#fecaca' : (task.telephony_provider === 'exotel') ? '#bbf7d0' : '#ddd6fe'}`
                        }}>
                          {(task.telephony_provider === 'twilio') ? '📞 Twilio PSTN' : (task.telephony_provider === 'exotel') ? '☁️ Exotel Cloud' : '📡 LiveKit WebRTC'}
                        </span>
                      </div>
                    </td>

                    {/* Dynamic Task Attributes & Criteria Badges */}
                    <td style={{ padding: '9px 12px', maxWidth: '280px' }}>
                      {attributes && attributes.length > 0 ? (
                        <div style={{ display: 'flex', flexWrap: 'wrap', gap: '4px' }}>
                          {attributes.map((attr, i) => {
                            let label = attr.name || `Attr #${i + 1}`;
                            let badgeContent = '';
                            let badgeBg = '#eff6ff';
                            let badgeBorder = '#bfdbfe';
                            let badgeColor = '#1d4ed8';

                            if (attr.type === 'range') {
                              badgeContent = `${attr.min || 0} - ${attr.max || 0} ${attr.unit || ''}`.trim();
                              badgeBg = '#f0fdf4';
                              badgeBorder = '#bbf7d0';
                              badgeColor = '#15803d';
                            } else if (attr.type === 'options') {
                              const opts = attr.optionsText || (Array.isArray(attr.options) ? attr.options.join('/') : '');
                              badgeContent = opts.length > 18 ? opts.slice(0, 18) + '...' : opts;
                              badgeBg = '#fefce8';
                              badgeBorder = '#fef08a';
                              badgeColor = '#a16207';
                            } else if (attr.type === 'number') {
                              badgeContent = `≥ ${attr.min || 0} ${attr.unit || ''}`.trim();
                              badgeBg = '#f5f3ff';
                              badgeBorder = '#ddd6fe';
                              badgeColor = '#6d28d9';
                            } else if (attr.type === 'boolean') {
                              badgeContent = 'Required Condition';
                              badgeBg = '#fff1f2';
                              badgeBorder = '#fecdd3';
                              badgeColor = '#e11d48';
                            } else {
                              badgeContent = 'Evaluated';
                              badgeBg = '#f8fafc';
                              badgeBorder = '#cbd5e1';
                              badgeColor = '#334155';
                            }

                            return (
                              <span 
                                key={i}
                                style={{
                                  padding: '2px 6px',
                                  borderRadius: '5px',
                                  background: badgeBg,
                                  border: `1px solid ${badgeBorder}`,
                                  color: badgeColor,
                                  fontSize: '10px',
                                  fontWeight: 600,
                                  display: 'inline-flex',
                                  alignItems: 'center',
                                  gap: '3px'
                                }}
                                title={`${label}: ${attr.type === 'range' ? `${attr.min} to ${attr.max} ${attr.unit}` : (attr.optionsText || badgeContent)}`}
                              >
                                <strong>{label}:</strong> {badgeContent}
                              </span>
                            );
                          })}
                        </div>
                      ) : (
                        <span style={{ color: '#94a3b8', fontSize: '10.5px' }}>Open Criteria</span>
                      )}
                    </td>

                    {/* Questions */}
                    <td style={{ padding: '9px 12px' }}>
                      <span 
                        onClick={() => openEditTaskModal(task)}
                        title="Click to view full questionnaire modal"
                        style={{
                          padding: '2px 8px',
                          borderRadius: '8px',
                          background: '#f1f5f9',
                          border: '1px solid #e2e8f0',
                          color: '#334155',
                          fontWeight: 700,
                          fontSize: '10.5px',
                          cursor: 'pointer'
                        }}
                      >
                        📋 {questions.length} Questions
                      </span>
                    </td>

                    {/* Target Contacts */}
                    <td style={{ padding: '9px 12px' }}>
                      <span 
                        onClick={() => {
                          setDialTargetTask(task);
                          setDialPhone(targets[0] || '');
                          setDialName('');
                          setDialResult(null);
                          setIsDialModalOpen(true);
                        }}
                        title="Click to dial contacts"
                        style={{
                          padding: '2px 8px',
                          borderRadius: '8px',
                          background: '#eff6ff',
                          border: '1px solid #bfdbfe',
                          color: '#1d4ed8',
                          fontWeight: 700,
                          fontSize: '10.5px',
                          cursor: 'pointer'
                        }}
                      >
                        📞 {targets.length} Numbers
                      </span>
                    </td>

                    {/* Status */}
                    <td style={{ padding: '9px 12px' }}>
                      <span style={{
                        padding: '2px 6px',
                        borderRadius: '4px',
                        background: task.status === 'active' ? '#f0fdf4' : '#f8fafc',
                        border: task.status === 'active' ? '1px solid #bbf7d0' : '1px solid #e2e8f0',
                        color: task.status === 'active' ? '#15803d' : '#64748b',
                        fontWeight: 700,
                        fontSize: '10px'
                      }}>
                        {task.status?.toUpperCase() || 'ACTIVE'}
                      </span>
                    </td>

                    {/* Actions */}
                    <td style={{ padding: '9px 12px', textAlign: 'right' }}>
                      <div style={{ display: 'inline-flex', gap: '6px' }}>
                        <button
                          onClick={() => {
                            setDialTargetTask(task);
                            setDialPhone(targets[0] || '');
                            setDialName('');
                            setDialResult(null);
                            setIsDialModalOpen(true);
                          }}
                          style={{
                            padding: '4px 8px',
                            background: '#f0fdf4',
                            border: '1px solid #86efac',
                            borderRadius: '6px',
                            color: '#15803d',
                            fontSize: '11px',
                            fontWeight: 700,
                            cursor: 'pointer',
                            display: 'flex',
                            alignItems: 'center',
                            gap: '4px'
                          }}
                        >
                          <PhoneOutgoing size={12} /> Dial
                        </button>

                        <button
                          onClick={() => openEditTaskModal(task)}
                          style={{
                            padding: '4px 8px',
                            background: '#eff6ff',
                            border: '1px solid #bfdbfe',
                            borderRadius: '6px',
                            color: '#1d4ed8',
                            fontSize: '11px',
                            fontWeight: 600,
                            cursor: 'pointer',
                            display: 'flex',
                            alignItems: 'center',
                            gap: '4px'
                          }}
                          title="Edit Task & Questions in Modal"
                        >
                          <Edit3 size={12} /> Edit
                        </button>

                        <button
                          onClick={() => onNavigateToResponses && onNavigateToResponses(task.task_code)}
                          style={{
                            padding: '4px 8px',
                            background: '#f8fafc',
                            border: '1px solid #cbd5e1',
                            borderRadius: '6px',
                            color: '#334155',
                            fontSize: '11px',
                            fontWeight: 600,
                            cursor: 'pointer'
                          }}
                          title="View user call responses for this task"
                        >
                          Responses
                        </button>

                        <button
                          onClick={() => handleDeleteTask(task.id, task.title)}
                          style={{
                            padding: '4px 6px',
                            background: '#fef2f2',
                            border: '1px solid #fecaca',
                            borderRadius: '6px',
                            color: '#dc2626',
                            cursor: 'pointer'
                          }}
                          title="Delete Task"
                        >
                          <Trash2 size={12} />
                        </button>
                      </div>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}

      {/* CREATE / EDIT TASK MODAL */}
      {isEditorOpen && (
        <div style={{
          position: 'fixed',
          top: 0, left: 0, right: 0, bottom: 0,
          background: 'rgba(0, 0, 0, 0.8)',
          backdropFilter: 'blur(8px)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          zIndex: 9999,
          padding: '20px'
        }}>
          <div style={{
            background: '#1e293b',
            border: '1px solid rgba(129, 140, 248, 0.4)',
            borderRadius: '20px',
            width: '100%',
            maxWidth: '840px',
            maxHeight: '90vh',
            overflowY: 'auto',
            padding: '32px',
            boxShadow: '0 20px 60px rgba(0,0,0,0.6)',
            color: '#e2e8f0'
          }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '24px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <span style={{ fontSize: '24px' }}>⚙️</span>
                <h2 style={{ margin: 0, fontSize: '22px', fontWeight: 800, color: '#ffffff' }}>
                  {editingTask ? 'Edit Persona Sub-Task' : 'Create New Persona Sub-Task'}
                </h2>
              </div>
              <button 
                onClick={() => setIsEditorOpen(false)}
                style={{ background: 'transparent', border: 'none', color: '#94a3b8', cursor: 'pointer' }}
              >
                <X size={22} />
              </button>
            </div>

            <form onSubmit={handleSaveTask}>
              {/* Persona Selector */}
              <div style={{ marginBottom: '18px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, marginBottom: '6px', color: '#cbd5e1' }}>
                  Master Persona Role
                </label>
                <select
                  value={formData.personaId}
                  onChange={(e) => setFormData({ ...formData, personaId: e.target.value })}
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    background: '#0f172a',
                    border: '1px solid rgba(255,255,255,0.2)',
                    borderRadius: '8px',
                    color: '#ffffff',
                    fontSize: '14px'
                  }}
                >
                  {MASTER_PERSONAS.map(mp => (
                    <option key={mp.id} value={mp.id}>
                      {mp.icon} {mp.name}
                    </option>
                  ))}
                </select>
              </div>

              {/* Title & Task Code */}
              <div style={{ display: 'grid', gridTemplateColumns: '2fr 1fr', gap: '16px', marginBottom: '18px' }}>
                <div>
                  <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, marginBottom: '6px', color: '#cbd5e1' }}>
                    Task Title (e.g. WhatsApp Marketing API Sales / React Frontend Screening)
                  </label>
                  <input 
                    type="text"
                    required
                    placeholder="e.g. React 19 & TypeScript Screening"
                    value={formData.title}
                    onChange={(e) => setFormData({ ...formData, title: e.target.value })}
                    style={{
                      width: '100%',
                      padding: '10px 14px',
                      background: '#0f172a',
                      border: '1px solid rgba(255,255,255,0.2)',
                      borderRadius: '8px',
                      color: '#ffffff',
                      fontSize: '14px'
                    }}
                  />
                </div>

                <div>
                  <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, marginBottom: '6px', color: '#cbd5e1' }}>
                    Task Code (Unique Identifier)
                  </label>
                  <input 
                    type="text"
                    required
                    placeholder="e.g. react_screening"
                    value={formData.taskCode}
                    onChange={(e) => setFormData({ ...formData, taskCode: e.target.value })}
                    style={{
                      width: '100%',
                      padding: '10px 14px',
                      background: '#0f172a',
                      border: '1px solid rgba(255,255,255,0.2)',
                      borderRadius: '8px',
                      color: '#ffffff',
                      fontSize: '14px'
                    }}
                  />
                </div>
              </div>

              {/* Telephony Provider Selection */}
              <div style={{ marginBottom: '18px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, marginBottom: '8px', color: '#cbd5e1' }}>
                  Select Telephony Carrier / Call Provider
                </label>
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: '10px' }}>
                  {[
                    { id: 'livekit', name: 'LiveKit WebRTC', icon: '📡', desc: 'In-app real-time browser & app calling' },
                    { id: 'twilio', name: 'Twilio PSTN', icon: '📞', desc: 'Global carrier mobile PSTN dialer' },
                    { id: 'exotel', name: 'Exotel Cloud', icon: '☁️', desc: 'Indian enterprise PSTN virtual lines' }
                  ].map(p => {
                    const isSelected = (formData.telephonyProvider || 'livekit') === p.id;
                    return (
                      <div
                        key={p.id}
                        onClick={() => setFormData({ ...formData, telephonyProvider: p.id })}
                        style={{
                          padding: '12px',
                          borderRadius: '10px',
                          background: isSelected ? '#1e1b4b' : '#0f172a',
                          border: isSelected ? '2px solid #818cf8' : '1px solid rgba(255,255,255,0.15)',
                          cursor: 'pointer',
                          transition: 'all 0.2s',
                          boxShadow: isSelected ? '0 0 12px rgba(129, 140, 248, 0.3)' : 'none'
                        }}
                      >
                        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '4px' }}>
                          <span style={{ fontSize: '16px' }}>{p.icon}</span>
                          <span style={{ fontWeight: 700, fontSize: '13px', color: isSelected ? '#ffffff' : '#94a3b8' }}>{p.name}</span>
                          {isSelected && <span style={{ marginLeft: 'auto', fontSize: '12px', color: '#818cf8' }}>✓</span>}
                        </div>
                        <div style={{ fontSize: '11px', color: '#64748b', lineHeight: 1.3 }}>{p.desc}</div>
                      </div>
                    );
                  })}
                </div>
              </div>

              {/* Description */}
              <div style={{ marginBottom: '18px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, marginBottom: '6px', color: '#cbd5e1' }}>
                  Task Purpose & Description
                </label>
                <textarea 
                  rows={2}
                  placeholder="Explain what this task assesses or sells..."
                  value={formData.description}
                  onChange={(e) => setFormData({ ...formData, description: e.target.value })}
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    background: '#0f172a',
                    border: '1px solid rgba(255,255,255,0.2)',
                    borderRadius: '8px',
                    color: '#ffffff',
                    fontSize: '13px'
                  }}
                />
              </div>

              {/* System Prompt Guideline */}
              <div style={{ marginBottom: '22px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, marginBottom: '6px', color: '#cbd5e1' }}>
                  AI Voice Guidance & Pitch Script Extension
                </label>
                <textarea 
                  rows={3}
                  placeholder="Instructions for how the voice AI should introduce the task, ask questions, and steer the call..."
                  value={formData.systemPrompt}
                  onChange={(e) => setFormData({ ...formData, systemPrompt: e.target.value })}
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    background: '#0f172a',
                    border: '1px solid rgba(255,255,255,0.2)',
                    borderRadius: '8px',
                    color: '#ffffff',
                    fontSize: '13px',
                    fontFamily: 'monospace'
                  }}
                />
              </div>

              {/* DOMAIN TEMPLATES & PRESET SELECTOR */}
              <div style={{
                background: 'rgba(30, 41, 59, 0.7)',
                borderRadius: '12px',
                padding: '14px 18px',
                marginBottom: '20px',
                border: '1px solid rgba(148, 163, 184, 0.2)'
              }}>
                <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '10px', flexWrap: 'wrap', gap: '8px' }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                    <Sparkles size={16} color="#38bdf8" />
                    <span style={{ fontSize: '13px', fontWeight: 700, color: '#ffffff' }}>
                      1-Click Domain Presets / Templates:
                    </span>
                  </div>
                  <span style={{ fontSize: '11px', color: '#94a3b8' }}>
                    Auto-fills relevant attributes & questions for your business domain
                  </span>
                </div>

                <div style={{ display: 'flex', flexWrap: 'wrap', gap: '8px' }}>
                  {DOMAIN_PRESETS.map((preset) => (
                    <button
                      key={preset.id}
                      type="button"
                      onClick={() => applyPreset(preset)}
                      style={{
                        display: 'flex',
                        alignItems: 'center',
                        gap: '6px',
                        padding: '6px 12px',
                        background: 'rgba(255, 255, 255, 0.06)',
                        border: '1px solid rgba(255, 255, 255, 0.15)',
                        borderRadius: '8px',
                        color: '#f1f5f9',
                        fontSize: '11.5px',
                        fontWeight: 600,
                        cursor: 'pointer',
                        transition: 'all 0.15s ease'
                      }}
                      onMouseEnter={e => {
                        e.currentTarget.style.background = 'rgba(56, 189, 248, 0.15)';
                        e.currentTarget.style.borderColor = '#38bdf8';
                        e.currentTarget.style.color = '#38bdf8';
                      }}
                      onMouseLeave={e => {
                        e.currentTarget.style.background = 'rgba(255, 255, 255, 0.06)';
                        e.currentTarget.style.borderColor = 'rgba(255, 255, 255, 0.15)';
                        e.currentTarget.style.color = '#f1f5f9';
                      }}
                    >
                      <span>{preset.icon}</span>
                      <span>{preset.name}</span>
                    </button>
                  ))}
                </div>
              </div>

              {/* DYNAMIC ATTRIBUTES & EVALUATION CRITERIA BUILDER */}
              <div style={{
                background: 'rgba(15, 23, 42, 0.7)',
                borderRadius: '12px',
                padding: '20px',
                marginBottom: '22px',
                border: '1px solid rgba(56, 189, 248, 0.3)'
              }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px', flexWrap: 'wrap', gap: '10px' }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                    <span style={{ fontSize: '20px' }}>🎯</span>
                    <div>
                      <h4 style={{ margin: 0, fontSize: '15px', color: '#ffffff', fontWeight: 700 }}>
                        Dynamic Task Attributes & Evaluation Criteria
                      </h4>
                      <p style={{ margin: '3px 0 0', fontSize: '12px', color: '#94a3b8' }}>
                        Define 1, 2, 3, 4, or any number of custom criteria (Budget, Space, Team Size, Location, CIBIL, etc.) for AI evaluation.
                      </p>
                    </div>
                  </div>

                  <button 
                    type="button" 
                    onClick={handleAddAttribute}
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: '6px',
                      background: '#0284c7',
                      border: 'none',
                      color: '#ffffff',
                      borderRadius: '8px',
                      padding: '6px 14px',
                      fontSize: '12px',
                      fontWeight: 700,
                      cursor: 'pointer',
                      boxShadow: '0 2px 6px rgba(2, 132, 199, 0.4)'
                    }}
                  >
                    <Plus size={14} /> Add Custom Attribute
                  </button>
                </div>

                {/* Attributes List */}
                <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
                  {formData.attributes.map((attr, idx) => (
                    <div 
                      key={attr.id || idx}
                      style={{
                        background: 'rgba(255, 255, 255, 0.03)',
                        borderRadius: '10px',
                        padding: '14px 16px',
                        border: '1px solid rgba(255, 255, 255, 0.1)'
                      }}
                    >
                      {/* Top Row: Index, Name, Type, Required & Delete */}
                      <div style={{ display: 'flex', gap: '10px', alignItems: 'center', marginBottom: '10px', flexWrap: 'wrap' }}>
                        <span style={{
                          padding: '2px 8px',
                          borderRadius: '6px',
                          background: 'rgba(56, 189, 248, 0.2)',
                          color: '#38bdf8',
                          fontSize: '11px',
                          fontWeight: 700
                        }}>
                          #{idx + 1}
                        </span>

                        <input 
                          type="text"
                          placeholder="Attribute Name (e.g. Investment Budget, Space, Fleet Size)"
                          value={attr.name}
                          onChange={(e) => handleUpdateAttribute(idx, 'name', e.target.value)}
                          style={{
                            flex: 1,
                            minWidth: '220px',
                            padding: '7px 12px',
                            background: '#0f172a',
                            border: '1px solid rgba(255,255,255,0.2)',
                            borderRadius: '6px',
                            color: '#ffffff',
                            fontSize: '13px',
                            fontWeight: 600
                          }}
                        />

                        <select
                          value={attr.type || 'range'}
                          onChange={(e) => handleUpdateAttribute(idx, 'type', e.target.value)}
                          style={{
                            padding: '7px 10px',
                            background: '#0f172a',
                            border: '1px solid rgba(255,255,255,0.2)',
                            borderRadius: '6px',
                            color: '#ffffff',
                            fontSize: '12.5px'
                          }}
                        >
                          <option value="range">📏 Numerical Range (Min - Max)</option>
                          <option value="options">🔘 Multi-Choice Options</option>
                          <option value="number">🔢 Minimum Threshold</option>
                          <option value="boolean">⚖️ Yes / No Condition</option>
                          <option value="text">📝 Free Text / Qualitative</option>
                        </select>

                        <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '12px', color: '#e2e8f0', cursor: 'pointer' }}>
                          <input 
                            type="checkbox"
                            checked={attr.required !== false}
                            onChange={(e) => handleUpdateAttribute(idx, 'required', e.target.checked)}
                          />
                          Required
                        </label>

                        <button 
                          type="button" 
                          onClick={() => handleRemoveAttribute(idx)}
                          title="Remove this attribute"
                          style={{
                            background: 'transparent',
                            border: 'none',
                            color: '#f87171',
                            cursor: 'pointer',
                            padding: '4px',
                            marginLeft: 'auto'
                          }}
                        >
                          <Trash2 size={16} />
                        </button>
                      </div>

                      {/* Bottom Row: Controls Depending on Attribute Type */}
                      {attr.type === 'range' && (
                        <div style={{ display: 'flex', gap: '8px', alignItems: 'center', flexWrap: 'wrap' }}>
                          <span style={{ fontSize: '11.5px', color: '#94a3b8' }}>Target Range:</span>
                          <input 
                            type="number" 
                            placeholder="Min" 
                            value={attr.min ?? 0}
                            onChange={(e) => handleUpdateAttribute(idx, 'min', parseFloat(e.target.value) || 0)}
                            style={{ width: '85px', padding: '6px 10px', background: '#0f172a', border: '1px solid rgba(255,255,255,0.2)', borderRadius: '6px', color: '#ffffff', fontSize: '12.5px' }}
                          />
                          <span style={{ color: '#94a3b8', fontSize: '12px' }}>to</span>
                          <input 
                            type="number" 
                            placeholder="Max" 
                            value={attr.max ?? 0}
                            onChange={(e) => handleUpdateAttribute(idx, 'max', parseFloat(e.target.value) || 0)}
                            style={{ width: '85px', padding: '6px 10px', background: '#0f172a', border: '1px solid rgba(255,255,255,0.2)', borderRadius: '6px', color: '#ffffff', fontSize: '12.5px' }}
                          />
                          <input 
                            type="text" 
                            placeholder="Unit (e.g. Lakhs, sq ft, years, cabs, LPA)" 
                            value={attr.unit || ''}
                            onChange={(e) => handleUpdateAttribute(idx, 'unit', e.target.value)}
                            style={{ width: '160px', padding: '6px 10px', background: '#0f172a', border: '1px solid rgba(255,255,255,0.2)', borderRadius: '6px', color: '#ffffff', fontSize: '12.5px' }}
                          />
                        </div>
                      )}

                      {attr.type === 'options' && (
                        <div style={{ display: 'flex', gap: '8px', alignItems: 'center' }}>
                          <span style={{ fontSize: '11.5px', color: '#94a3b8', whiteSpace: 'nowrap' }}>Allowed Options:</span>
                          <input 
                            type="text"
                            placeholder="Comma-separated options (e.g. Metro / Tier 1, Tier 2 City, Tier 3 Town)"
                            value={attr.optionsText || (Array.isArray(attr.options) ? attr.options.join(', ') : '')}
                            onChange={(e) => handleUpdateAttribute(idx, 'optionsText', e.target.value)}
                            style={{ flex: 1, padding: '6px 10px', background: '#0f172a', border: '1px solid rgba(255,255,255,0.2)', borderRadius: '6px', color: '#ffffff', fontSize: '12.5px' }}
                          />
                        </div>
                      )}

                      {attr.type === 'number' && (
                        <div style={{ display: 'flex', gap: '8px', alignItems: 'center' }}>
                          <span style={{ fontSize: '11.5px', color: '#94a3b8' }}>Minimum Target Value:</span>
                          <input 
                            type="number" 
                            placeholder="Minimum Value" 
                            value={attr.min ?? 0}
                            onChange={(e) => handleUpdateAttribute(idx, 'min', parseFloat(e.target.value) || 0)}
                            style={{ width: '120px', padding: '6px 10px', background: '#0f172a', border: '1px solid rgba(255,255,255,0.2)', borderRadius: '6px', color: '#ffffff', fontSize: '12.5px' }}
                          />
                          <input 
                            type="text" 
                            placeholder="Unit (e.g. points, %, employees)" 
                            value={attr.unit || ''}
                            onChange={(e) => handleUpdateAttribute(idx, 'unit', e.target.value)}
                            style={{ width: '160px', padding: '6px 10px', background: '#0f172a', border: '1px solid rgba(255,255,255,0.2)', borderRadius: '6px', color: '#ffffff', fontSize: '12.5px' }}
                          />
                        </div>
                      )}

                      {attr.type === 'boolean' && (
                        <div style={{ fontSize: '12px', color: '#38bdf8' }}>
                          ℹ️ The AI will actively check during the conversation whether the contact meets or possesses this requirement (Yes / No).
                        </div>
                      )}

                      {attr.type === 'text' && (
                        <div style={{ fontSize: '12px', color: '#94a3b8' }}>
                          ℹ️ The AI will qualitatively evaluate spoken responses against this requirement and score depth of alignment.
                        </div>
                      )}
                    </div>
                  ))}

                  {formData.attributes.length === 0 && (
                    <div style={{ textAlign: 'center', padding: '20px', color: '#94a3b8', fontSize: '12px' }}>
                      No attributes configured yet. Click "+ Add Custom Attribute" or pick a preset template above.
                    </div>
                  )}
                </div>
              </div>

              {/* Dynamic Questions Builder */}
              <div style={{
                background: 'rgba(15, 23, 42, 0.7)',
                borderRadius: '12px',
                padding: '20px',
                marginBottom: '22px',
                border: '1px solid rgba(129, 140, 248, 0.2)'
              }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
                  <div>
                    <h4 style={{ margin: 0, fontSize: '15px', color: '#ffffff', fontWeight: 700 }}>
                      📋 Evaluation Questionnaire (Questions & Weightage %)
                    </h4>
                    <p style={{ margin: '4px 0 0', fontSize: '12px', color: '#94a3b8' }}>
                      The voice AI will ask these questions during the call and score candidate/client answers against criteria.
                    </p>
                  </div>
                  <button 
                    type="button"
                    onClick={handleAddQuestion}
                    style={{
                      background: '#4f46e5',
                      border: 'none',
                      color: '#ffffff',
                      padding: '6px 14px',
                      borderRadius: '6px',
                      fontSize: '12px',
                      fontWeight: 600,
                      cursor: 'pointer',
                      display: 'flex',
                      alignItems: 'center',
                      gap: '4px'
                    }}
                  >
                    <Plus size={14} /> Add Question
                  </button>
                </div>

                {formData.questions.map((q, idx) => (
                  <div key={idx} style={{ background: 'rgba(255,255,255,0.02)', border: '1px solid rgba(255,255,255,0.08)', borderRadius: '8px', padding: '10px 12px', marginBottom: '10px' }}>
                    <div style={{ display: 'flex', gap: '10px', alignItems: 'center', marginBottom: q.type === 'choice' || q.type === 'range' ? '8px' : '0' }}>
                      <span style={{ fontSize: '12px', fontWeight: 700, color: '#818cf8', width: '28px' }}>
                        #{idx + 1}
                      </span>
                      <select
                        value={q.type || 'text'}
                        onChange={(e) => handleUpdateQuestion(idx, 'type', e.target.value)}
                        style={{
                          width: '120px',
                          padding: '7px 10px',
                          background: '#0f172a',
                          border: '1px solid rgba(255,255,255,0.2)',
                          borderRadius: '6px',
                          color: '#38bdf8',
                          fontSize: '12px',
                          fontWeight: 700
                        }}
                      >
                        <option value="text">📝 Text</option>
                        <option value="range">🔢 Range</option>
                        <option value="choice">🔘 Choice</option>
                      </select>
                      <input 
                        type="text"
                        placeholder="e.g. What is your current notice period or expected CTC?"
                        value={q.question}
                        onChange={(e) => handleUpdateQuestion(idx, 'question', e.target.value)}
                        style={{
                          flex: 1,
                          padding: '8px 12px',
                          background: '#1e293b',
                          border: '1px solid rgba(255,255,255,0.2)',
                          borderRadius: '6px',
                          color: '#ffffff',
                          fontSize: '13px'
                        }}
                      />
                      <div style={{ display: 'flex', alignItems: 'center', gap: '4px', width: '90px' }}>
                        <input 
                          type="number"
                          min="5"
                          max="100"
                          value={q.weight || 25}
                          onChange={(e) => handleUpdateQuestion(idx, 'weight', parseInt(e.target.value) || 25)}
                          style={{
                            width: '50px',
                            padding: '8px',
                            background: '#1e293b',
                            border: '1px solid rgba(255,255,255,0.2)',
                            borderRadius: '6px',
                            color: '#ffffff',
                            fontSize: '13px',
                            textAlign: 'center'
                          }}
                        />
                        <span style={{ fontSize: '12px', color: '#94a3b8' }}>%</span>
                      </div>

                      {formData.questions.length > 1 && (
                        <button 
                          type="button"
                          onClick={() => handleRemoveQuestion(idx)}
                          style={{ background: 'transparent', border: 'none', color: '#f87171', cursor: 'pointer', padding: '4px' }}
                        >
                          <Trash2 size={16} />
                        </button>
                      )}
                    </div>

                    {/* Sub-inputs if type is choice */}
                    {q.type === 'choice' && (
                      <div style={{ display: 'flex', alignItems: 'center', gap: '8px', paddingLeft: '38px', marginTop: '6px' }}>
                        <span style={{ fontSize: '11px', color: '#facc15', fontWeight: 600 }}>Allowed Options:</span>
                        <input 
                          type="text"
                          placeholder="Options separated by comma (e.g. Immediate, 15 Days, 30 Days)"
                          value={q.optionsText || (Array.isArray(q.options) ? q.options.join(', ') : '')}
                          onChange={(e) => {
                            const val = e.target.value;
                            handleUpdateQuestion(idx, 'optionsText', val);
                            handleUpdateQuestion(idx, 'options', val.split(',').map(s => s.trim()).filter(Boolean));
                          }}
                          style={{
                            flex: 1,
                            padding: '6px 10px',
                            background: '#0f172a',
                            border: '1px dashed rgba(250, 204, 21, 0.4)',
                            borderRadius: '6px',
                            color: '#facc15',
                            fontSize: '12px'
                          }}
                        />
                      </div>
                    )}

                    {/* Sub-inputs if type is range */}
                    {q.type === 'range' && (
                      <div style={{ display: 'flex', alignItems: 'center', gap: '8px', paddingLeft: '38px', marginTop: '6px' }}>
                        <span style={{ fontSize: '11px', color: '#34d399', fontWeight: 600 }}>Acceptable Range:</span>
                        <input 
                          type="number"
                          placeholder="Min"
                          value={q.min ?? ''}
                          onChange={(e) => handleUpdateQuestion(idx, 'min', parseFloat(e.target.value) || 0)}
                          style={{ width: '70px', padding: '5px 8px', background: '#0f172a', border: '1px dashed rgba(52, 211, 153, 0.4)', borderRadius: '6px', color: '#34d399', fontSize: '12px' }}
                        />
                        <span style={{ color: '#94a3b8', fontSize: '11px' }}>to</span>
                        <input 
                          type="number"
                          placeholder="Max"
                          value={q.max ?? ''}
                          onChange={(e) => handleUpdateQuestion(idx, 'max', parseFloat(e.target.value) || 0)}
                          style={{ width: '70px', padding: '5px 8px', background: '#0f172a', border: '1px dashed rgba(52, 211, 153, 0.4)', borderRadius: '6px', color: '#34d399', fontSize: '12px' }}
                        />
                        <input 
                          type="text"
                          placeholder="Unit (e.g. LPA, Yrs)"
                          value={q.unit || ''}
                          onChange={(e) => handleUpdateQuestion(idx, 'unit', e.target.value)}
                          style={{ width: '90px', padding: '5px 8px', background: '#0f172a', border: '1px dashed rgba(52, 211, 153, 0.4)', borderRadius: '6px', color: '#34d399', fontSize: '12px' }}
                        />
                      </div>
                    )}
                  </div>
                ))}
              </div>

              {/* Target Phone Numbers Bulk Input */}
              <div style={{ marginBottom: '24px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, marginBottom: '6px', color: '#cbd5e1' }}>
                  Target Phone Numbers to Dial (Enter numbers separated by newline or comma)
                </label>
                <textarea 
                  rows={4}
                  placeholder="+919876543210&#10;+919123456789&#10;+919988776655"
                  value={formData.targetPhoneNumbersText}
                  onChange={(e) => setFormData({ ...formData, targetPhoneNumbersText: e.target.value })}
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    background: '#0f172a',
                    border: '1px solid rgba(255,255,255,0.2)',
                    borderRadius: '8px',
                    color: '#ffffff',
                    fontSize: '13px',
                    fontFamily: 'monospace'
                  }}
                />
                <div style={{ fontSize: '12px', color: '#94a3b8', marginTop: '4px' }}>
                  💡 Paste candidate phone numbers from Excel/Google Sheets directly here.
                </div>
              </div>

              {/* Footer Actions */}
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '12px' }}>
                <button 
                  type="button"
                  onClick={() => setIsEditorOpen(false)}
                  style={{
                    padding: '10px 20px',
                    background: 'rgba(255,255,255,0.08)',
                    border: '1px solid rgba(255,255,255,0.2)',
                    borderRadius: '8px',
                    color: '#cbd5e1',
                    fontWeight: 600,
                    cursor: 'pointer'
                  }}
                >
                  Cancel
                </button>
                <button 
                  type="submit"
                  style={{
                    padding: '10px 24px',
                    background: 'linear-gradient(135deg, #4f46e5 0%, #7c3aed 100%)',
                    border: 'none',
                    borderRadius: '8px',
                    color: '#ffffff',
                    fontWeight: 700,
                    cursor: 'pointer',
                    boxShadow: '0 4px 14px rgba(79, 70, 229, 0.4)'
                  }}
                >
                  {editingTask ? 'Update Sub-Task' : 'Save & Publish Task'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* DIAL TARGET USER MODAL */}
      {isDialModalOpen && dialTargetTask && (
        <div style={{
          position: 'fixed',
          top: 0, left: 0, right: 0, bottom: 0,
          background: 'rgba(0, 0, 0, 0.8)',
          backdropFilter: 'blur(8px)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          zIndex: 9999,
          padding: '20px'
        }}>
          <div style={{
            background: '#1e293b',
            border: '1px solid rgba(16, 185, 129, 0.4)',
            borderRadius: '20px',
            width: '100%',
            maxWidth: '520px',
            padding: '28px',
            boxShadow: '0 20px 60px rgba(0,0,0,0.6)',
            color: '#e2e8f0'
          }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '20px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <span style={{ fontSize: '24px' }}>📞</span>
                <div>
                  <h3 style={{ margin: 0, fontSize: '18px', fontWeight: 800, color: '#ffffff' }}>
                    Trigger Outbound Task Call
                  </h3>
                  <span style={{ fontSize: '12px', color: '#34d399' }}>Task: {dialTargetTask.title}</span>
                </div>
              </div>
              <button 
                onClick={() => setIsDialModalOpen(false)}
                style={{ background: 'transparent', border: 'none', color: '#94a3b8', cursor: 'pointer' }}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleTriggerSingleCall}>
              <div style={{ marginBottom: '16px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, marginBottom: '6px', color: '#cbd5e1' }}>
                  Target Phone Number (with Country Code)
                </label>
                <input 
                  type="text"
                  required
                  placeholder="+919876543210"
                  value={dialPhone}
                  onChange={(e) => setDialPhone(e.target.value)}
                  style={{
                    width: '100%',
                    padding: '12px 14px',
                    background: '#0f172a',
                    border: '1px solid rgba(255,255,255,0.2)',
                    borderRadius: '8px',
                    color: '#ffffff',
                    fontSize: '15px',
                    fontWeight: 600
                  }}
                />
              </div>

              <div style={{ marginBottom: '20px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 700, marginBottom: '6px', color: '#cbd5e1' }}>
                  Contact Name (Optional)
                </label>
                <input 
                  type="text"
                  placeholder="e.g. Aman Sharma / Rahul Verma"
                  value={dialName}
                  onChange={(e) => setDialName(e.target.value)}
                  style={{
                    width: '100%',
                    padding: '10px 14px',
                    background: '#0f172a',
                    border: '1px solid rgba(255,255,255,0.2)',
                    borderRadius: '8px',
                    color: '#ffffff',
                    fontSize: '14px'
                  }}
                />
              </div>

              <div style={{
                background: 'rgba(16, 185, 129, 0.1)',
                border: '1px solid rgba(16, 185, 129, 0.3)',
                borderRadius: '10px',
                padding: '12px 14px',
                marginBottom: '20px',
                fontSize: '12px',
                color: '#6ee7b7'
              }}>
                ✅ <strong>Caller-Pays Rule Active:</strong> Outbound AI calls from Admin are <strong>100% Free</strong> for the recipient user. 
                Full conversation dialogue and match score will be logged to <code>/#/settings/persona/task/user</code>.
              </div>

              {dialResult && (
                <div style={{
                  background: dialResult.success ? 'rgba(34, 197, 94, 0.2)' : 'rgba(239, 68, 68, 0.2)',
                  border: dialResult.success ? '1px solid #22c55e' : '1px solid #ef4444',
                  borderRadius: '8px',
                  padding: '12px',
                  marginBottom: '16px',
                  fontSize: '13px',
                  color: dialResult.success ? '#4ade80' : '#f87171'
                }}>
                  {dialResult.message}
                </div>
              )}

              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px' }}>
                <button 
                  type="button"
                  onClick={() => setIsDialModalOpen(false)}
                  style={{
                    padding: '10px 18px',
                    background: 'rgba(255,255,255,0.08)',
                    border: '1px solid rgba(255,255,255,0.2)',
                    borderRadius: '8px',
                    color: '#cbd5e1',
                    cursor: 'pointer'
                  }}
                >
                  Close
                </button>
                <button 
                  type="submit"
                  disabled={isDialing}
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    gap: '8px',
                    padding: '10px 22px',
                    background: 'linear-gradient(135deg, #10b981 0%, #059669 100%)',
                    border: 'none',
                    borderRadius: '8px',
                    color: '#ffffff',
                    fontWeight: 700,
                    cursor: isDialing ? 'not-allowed' : 'pointer'
                  }}
                >
                  <PhoneOutgoing size={16} /> {isDialing ? 'Connecting AI...' : 'Start Outbound Call'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
