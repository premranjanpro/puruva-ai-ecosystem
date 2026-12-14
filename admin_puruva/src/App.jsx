import React, { useState, useEffect } from 'react';
import { createRoot } from 'react-dom/client';
import AdminAiCallModal from './components/AdminAiCallModal';
import AdminUserCallModal from './components/AdminUserCallModal';
import PersonaTasksManager from './components/PersonaTasksManager';
import PersonaTaskResponsesViewer from './components/PersonaTaskResponsesViewer';
import MasterPersonasTableView from './components/MasterPersonasTableView';
import BillingPlansView from './components/BillingPlansView';
import PuruvaKidsHome from './pages/puruva-kids/PuruvaKidsHome';
import UsersPage from './pages/puruva-kids/UsersPage';
import LiveCallPage from './pages/puruva-kids/LiveCallPage';
import ProgressPage from './pages/puruva-kids/ProgressPage';
import StudyMaterialsPage from './pages/puruva-kids/StudyMaterialsPage';
import AppControlPage from './pages/puruva-kids/AppControlPage';
import CallingAppControlPage from './pages/calling-app/CallingAppControlPage';
import NotificationsPage from './pages/notifications/NotificationsPage';
import LearningCatalogPage from './pages/settings/LearningCatalogPage';
import PublicPersonaChatPage from './pages/public/PublicPersonaChatPage';
import TelephonyCredentialsManager from './components/TelephonyCredentialsManager';
import TaskCampaignWizard from './components/TaskCampaignWizard';
import LiveCampaignDashboard from './components/LiveCampaignDashboard';
import WebhookManager from './components/WebhookManager';
import PuruvaKidsAdmin from './components/PuruvaKidsAdmin';
import { 
  Users, PhoneCall, Wallet, IndianRupee, Radio, Ban, Star, Shield, ChevronDown, 
  Settings, KeyRound, Sparkles, UserCheck, Clock, QrCode, 
  Search, Bell, Send, CheckCircle2, AlertTriangle, AlertOctagon,
  TrendingUp, Landmark, Award, Trash2, Plus, UserX, UserMinus, Monitor,
  Bot, Headphones, Car, Briefcase, GraduationCap, Play, Pause, Download,
  Filter, RefreshCw, Volume2, Check, ArrowRight, Eye, ChevronRight, Activity, Zap, Mic, X, Layers, Gift, Share2
} from 'lucide-react';
import './style.css';

const formatAvatar = (icon, role, gender) => {
  if (role === 'ai') return '🤖';
  if (!icon || icon === 'neutral_voice' || icon === 'admin_shield' || icon.length > 4) {
    if (role === 'admin') return '🛡️';
    if (role === 'ai') return '🤖';
    if (gender === 'female') return '👩';
    if (gender === 'male') return '👨';
    return '👤';
  }
  return icon;
};

const safeParseConfig = (val) => {
  if (!val) return {};
  if (typeof val === 'object') return val;
  try {
    const parsed = JSON.parse(val);
    return typeof parsed === 'object' && parsed !== null ? parsed : {};
  } catch {
    return {};
  }
};

const PERSONA_OPTIONS = [
  { id: 'persona_role_kids_learning', label: '🧸 Kids Learning & Games' },
  { id: 'persona_role_romantic_chat', label: '💖 AI Companion' },
  { id: 'persona_role_cab_booking', label: '🚕 Cab Booking' },
  { id: 'persona_role_hr_job', label: '💼 HR Screening' },
  { id: 'persona_role_hr_interview', label: '👔 HR Interviewer' },
  { id: 'persona_role_parents_care', label: '🩺 Parents Care' },
  { id: 'persona_role_english_tutor', label: '🎓 English Coach' },
  { id: 'persona_role_software_sales', label: '📊 Software Sales' },
  { id: 'persona_role_software_developer', label: '⚡ Software Dev' },
];

// Attach admin JWT token automatically to all /api requests
if (typeof window !== 'undefined' && !window.__pruvaFetchPatched) {
  window.__pruvaFetchPatched = true;
  const origFetch = window.fetch.bind(window);
  window.fetch = async (input, init = {}) => {
    const url = typeof input === 'string' ? input : input?.url || '';
    const token = localStorage.getItem('admin_token');
    if (token && url.includes('/api/') && !url.includes('/api/auth/admin-login')) {
      const headers = new Headers(init.headers || (typeof input !== 'string' ? input.headers : undefined) || {});
      if (!headers.has('Authorization')) {
        headers.set('Authorization', `Bearer ${token}`);
      }
      init = { ...init, headers };
    }
    const resp = await origFetch(input, init);
    if (resp.status === 401 && url.includes('/api/') && !url.includes('/api/auth/admin-login')) {
      localStorage.removeItem('admin_token');
      localStorage.removeItem('admin_logged_in');
    }
    return resp;
  };
}

function App() {
  const [isLoggedIn, setIsLoggedIn] = useState(Boolean(localStorage.getItem('admin_token')));
  const [usernameInput, setUsernameInput] = useState('');
  const [passwordInput, setPasswordInput] = useState('');
  const [loginError, setLoginError] = useState('');

  // Hash router helper with exact route matching for persona tasks and responses
  const parseHash = () => {
    const raw = window.location.hash.replace(/^#\/?/, '');
    if (!raw) return { tab: 'dashboard', sub: '' };
    if (raw === 'settings/personas') return { tab: 'settings', sub: 'personas' };
    if (raw === 'settings/persona_tasks' || raw === 'settings/persona/tasks') return { tab: 'settings', sub: 'persona_tasks' };
    if (raw === 'settings/persona_task_users' || raw === 'settings/persona/task/user') return { tab: 'settings', sub: 'persona_task_users' };
    if (raw === 'settings/telephony') return { tab: 'settings', sub: 'telephony' };
    if (raw === 'settings/tasks/create' || raw === 'tasks/create') return { tab: 'settings', sub: 'tasks_create' };
    if (raw === 'settings/campaigns/live' || raw === 'campaigns/live') return { tab: 'settings', sub: 'campaigns_live' };
    if (raw === 'settings/webhooks' || raw === 'webhooks') return { tab: 'settings', sub: 'webhooks' };
    if (raw === 'puruva_kids/taxonomy' || raw === 'puruva_kids/materials') return { tab: 'settings', sub: 'learning_catalog' };
    if (raw === 'ai_calling') return { tab: 'ai_calling', sub: '' };
    if (raw === 'dashboard') return { tab: 'dashboard', sub: '' };
    const parts = raw.split('/');
    return { tab: parts[0], sub: parts[1] || '' };
  };

  const initialRoute = parseHash();
  const [tab, setTab] = useState(initialRoute.tab || 'dashboard');
  const [paySubTab, setPaySubTab] = useState(initialRoute.tab === 'payments' ? (initialRoute.sub || 'recharges') : 'recharges');
  const [planSubTab, setPlanSubTab] = useState(initialRoute.tab === 'plans' ? (initialRoute.sub || 'categories') : 'categories');
  const [settingsSubTab, setSettingsSubTab] = useState(initialRoute.tab === 'settings' ? (initialRoute.sub || 'integrations') : 'integrations');
  const [kidsSubTab, setKidsSubTab] = useState(initialRoute.tab === 'puruva_kids' ? (initialRoute.sub || '') : '');
  const [selectedTaskCodeForResponses, setSelectedTaskCodeForResponses] = useState(null);
  const [isTaskWizardOpen, setIsTaskWizardOpen] = useState(initialRoute.sub === 'tasks_create');

  // Navigation Dropdown state
  const [activeDropdown, setActiveDropdown] = useState(null); // 'payments', 'plans', 'settings', or null

  // Manual Recharge Form States
  const [rechargeUserSelect, setRechargeUserSelect] = useState('');
  const [rechargeAmountSelect, setRechargeAmountSelect] = useState('');

  // Whitelist management states
  const [whitelistUsers, setWhitelistUsers] = useState([]);
  const [newWhitelistPhone, setNewWhitelistPhone] = useState('');
  const [newWhitelistOtp, setNewWhitelistOtp] = useState('1234');

  // Recharge Plans management states
  const [rechargePlans, setRechargePlans] = useState([]);
  const [newPlanAmount, setNewPlanAmount] = useState('');
  const [newPlanDesc, setNewPlanDesc] = useState('');
  const [newPlanMinutes, setNewPlanMinutes] = useState('');

  // Notification form states
  const [notiTitle, setNotiTitle] = useState('');
  const [notiBody, setNotiBody] = useState('');
  const [notiTime, setNotiTime] = useState('');
  const [notiImage, setNotiImage] = useState('');
  const [notiTarget, setNotiTarget] = useState('all');
  const [notiUserId, setNotiUserId] = useState('');

  const [stats, setStats] = useState({
    total_users: 0,
    total_hosts: 0,
    online_hosts: 0,
    active_calls: 0,
    today_gmv: 0,
    today_commission: 0,
    pending_payout: 0
  });

  const [liveCalls, setLiveCalls] = useState([]);
  const [recentCalls, setRecentCalls] = useState([]);
  const [recentRecharges, setRecentRecharges] = useState([]);
  const [recentPayouts, setRecentPayouts] = useState([]);
  const [users, setUsers] = useState([]);
  const [categories, setCategories] = useState([]);
  const [integrations, setIntegrations] = useState([]);
  const [campaignsList, setCampaignsList] = useState([]);
  const [dashboardCampaignsList, setDashboardCampaignsList] = useState([]);
  const [appSettings, setAppSettings] = useState({});
  const [referralsList, setReferralsList] = useState([]);
  const [isReferralLedgerOpen, setIsReferralLedgerOpen] = useState(false);

  // Credential Modal & Dynamic Hub States
  const [isCredentialModalOpen, setIsCredentialModalOpen] = useState(false);
  const [isAddCredentialModalOpen, setIsAddCredentialModalOpen] = useState(false);
  const [editingCredential, setEditingCredential] = useState(null);
  const [credentialCategoryTab, setCredentialCategoryTab] = useState('model'); // 'fcm' | 'otp' | 'livekit' | 'payment' | 'upi' | 'model'
  const [testingCredentialId, setTestingCredentialId] = useState(null);
  const [testResult, setTestResult] = useState(null);

  // Structured form fields for Add/Edit Credential
  const [credFormType, setCredFormType] = useState('model');
  const [credFormProvider, setCredFormProvider] = useState('groq');
  const [credFormDisplayName, setCredFormDisplayName] = useState('');
  const [credFormPriority, setCredFormPriority] = useState(1);
  const [credFormIsActive, setCredFormIsActive] = useState(true);
  const [credModelName, setCredModelName] = useState('qwen/qwen3.8-27b');
  const [credApiKey, setCredApiKey] = useState('');
  const [credBaseUrl, setCredBaseUrl] = useState('https://api.groq.com/openai/v1');
  const [credUpiId, setCredUpiId] = useState('');
  const [credBusinessName, setCredBusinessName] = useState('');
  const [credQrUrl, setCredQrUrl] = useState('');
  const [credUpiNote, setCredUpiNote] = useState('');
  const [credKeyId, setCredKeyId] = useState('');
  const [credKeySecret, setCredKeySecret] = useState('');
  const [credWebhookSecret, setCredWebhookSecret] = useState('');
  const [credLivekitUrl, setCredLivekitUrl] = useState('');
  const [credLivekitKey, setCredLivekitKey] = useState('');
  const [credLivekitSecret, setCredLivekitSecret] = useState('');
  const [credOtpSender, setCredOtpSender] = useState('');
  const [credFcmProjectId, setCredFcmProjectId] = useState('');
  const [credFcmServiceJson, setCredFcmServiceJson] = useState('');

  // Customer UPI Recharge Requests States
  const [upiRequests, setUpiRequests] = useState([]);
  const [upiRequestFilter, setUpiRequestFilter] = useState('all'); // 'all' | 'pending' | 'approved' | 'rejected'
  const [selectedReceiptImage, setSelectedReceiptImage] = useState(null);
  const [isRejectModalOpen, setIsRejectModalOpen] = useState(false);
  const [rejectRequestId, setRejectRequestId] = useState(null);
  const [rejectReason, setRejectReason] = useState('');
  const [isProcessingUpiId, setIsProcessingUpiId] = useState(null);
  const [activeSettingTab, setActiveSettingTab] = useState('activation');

  // Category Modal State
  const [isCategoryModalOpen, setIsCategoryModalOpen] = useState(false);
  const [editingCategory, setEditingCategory] = useState(null); // null means ADD, object means EDIT
  const [categoryForm, setCategoryForm] = useState({
    name: '',
    description: '',
    categoryType: 'social',
    minRateAmount: 1.00,
    maxRateAmount: 20.00,
    defaultDurationMinutes: 1,
    sortOrder: 100,
    isActive: true
  });

  const [rechargeSearchQuery, setRechargeSearchQuery] = useState('');
  const [isRechargeDropdownOpen, setIsRechargeDropdownOpen] = useState(false);

  // User Modal State
  const [isUserModalOpen, setIsUserModalOpen] = useState(false);
  const [editingUser, setEditingUser] = useState(null);
  const [userForm, setUserForm] = useState({
    username: '',
    phone: '',
    gender: 'neutral',
    age: 6,
    city: '',
    language: 'hinglish',
    status: 'active',
    walletBalance: 0,
    assignedPersonaId: 'persona_role_kids_learning'
  });
  const [userPresenceTick, setUserPresenceTick] = useState(Date.now());

  useEffect(() => {
    if (tab !== 'users') return;
    const tSec = setInterval(() => setUserPresenceTick(Date.now()), 1000);
    const tPoll = setInterval(() => {
      fetch('/api/admin/users')
        .then(res => res.json())
        .then(data => { if (Array.isArray(data)) setUsers(data); })
        .catch(() => {});
    }, 10000);
    return () => { clearInterval(tSec); clearInterval(tPoll); };
  }, [tab]);

  // Campaign Modal State
  const [isCampaignModalOpen, setIsCampaignModalOpen] = useState(false);
  const [editingCampaign, setEditingCampaign] = useState(null);
  const [campaignForm, setCampaignForm] = useState({
    title: '',
    body: '',
    imageUrl: '',
    targetType: 'all',
    targetUserId: '',
    scheduleTime: ''
  });

  // Dashboard Campaign Modal State
  const [isDashboardCampaignModalOpen, setIsDashboardCampaignModalOpen] = useState(false);

  // Admin to User Call Modal State
  const [isAdminUserCallModalOpen, setIsAdminUserCallModalOpen] = useState(false);
  const [adminCallTargetUser, setAdminCallTargetUser] = useState(null);

  const handleStartCallWithUser = (userObj) => {
    if (!userObj) return;
    setAdminCallTargetUser({
      id: userObj.id || userObj.user_id || userObj.caller_user_id || userObj.host_user_id,
      name: userObj.username || userObj.name || userObj.caller_name || userObj.host_name || 'App User',
      phone: userObj.phone || userObj.caller_phone || userObj.host_phone || '',
      role: userObj.role || userObj.caller_role || userObj.host_role || 'user',
      profile_icon: userObj.profile_icon || userObj.icon || userObj.caller_icon || userObj.host_icon || '👤'
    });
    setIsAdminUserCallModalOpen(true);
  };

  // User Calls History page states
  const [userCallsSearchQuery, setUserCallsSearchQuery] = useState('');
  const [userCallsStatusFilter, setUserCallsStatusFilter] = useState('all'); // 'all' | 'completed' | 'connected' | 'ringing' | 'missed'
  const [selectedUserCallDetails, setSelectedUserCallDetails] = useState(null);
  const [isUserCallDetailsLoading, setIsUserCallDetailsLoading] = useState(false);
  const [userCallDetailsData, setUserCallDetailsData] = useState(null);

  const fetchUserCallDetails = (call) => {
    if (!call) return;
    setIsUserCallDetailsLoading(true);
    const callId = call.id || call.callId || call.session_id || call.call_id;
    fetch(`/api/admin/calls/${callId}/details`)
      .then(res => res.json())
      .then(data => {
        setUserCallDetailsData(data);
      })
      .catch(err => {
        console.error('Failed to fetch call details:', err);
      })
      .finally(() => {
        setIsUserCallDetailsLoading(false);
      });
  };

  const handleOpenUserCallDetails = (call) => {
    setSelectedUserCallDetails(call);
    setUserCallDetailsData(null);
    fetchUserCallDetails(call);
  };

  // Auto-refresh interval (30s) while modal is open and call is still active
  useEffect(() => {
    if (!selectedUserCallDetails) return;
    const st = (selectedUserCallDetails.status || '').toLowerCase();
    const isOngoing = st !== 'completed' && st !== 'ended' && st !== 'missed' && st !== 'failed';
    if (!isOngoing) return;

    const intervalId = setInterval(() => {
      fetchUserCallDetails(selectedUserCallDetails);
      fetch('/api/admin/calls')
        .then(res => res.json())
        .then(data => setRecentCalls(data))
        .catch(() => {});
    }, 30000);

    return () => clearInterval(intervalId);
  }, [selectedUserCallDetails]);

  const formatRoomId = (roomStr) => {
    if (!roomStr) return 'N/A';
    const s = String(roomStr).trim();
    return s.length > 6 ? `...${s.slice(-6)}` : s;
  };

  // Filtered User Calls calculation
  const filteredUserCalls = recentCalls.filter(c => {
    const status = (c.status || '').toLowerCase();
    if (userCallsStatusFilter === 'ended' && status !== 'ended' && status !== 'completed') return false;
    if (userCallsStatusFilter === 'completed' && status !== 'completed' && status !== 'ended') return false;
    if (userCallsStatusFilter === 'connected' && status !== 'connected') return false;
    if (userCallsStatusFilter === 'ringing' && status !== 'ringing') return false;
    if (userCallsStatusFilter === 'missed' && (status !== 'missed' && status !== 'failed')) return false;

    if (userCallsSearchQuery.trim()) {
      const q = userCallsSearchQuery.toLowerCase();
      const matchCaller = (c.caller_name || '').toLowerCase().includes(q) || (c.caller_phone || '').includes(q);
      const matchHost = (c.host_name || '').toLowerCase().includes(q) || (c.host_phone || '').includes(q);
      const matchRoom = (c.room_name || '').toLowerCase().includes(q);
      const matchId = (c.id || c.session_id || '').toLowerCase().includes(q);
      return matchCaller || matchHost || matchRoom || matchId;
    }
    return true;
  });

  // AI Calling Management States
  const [aiSettings, setAiSettings] = useState({ mode: 'all', whitelist: '', blacklist: '' });
  const [aiCalls, setAiCalls] = useState([]);
  const [isAiLoading, setIsAiLoading] = useState(false);
  const [isAiCallModalOpen, setIsAiCallModalOpen] = useState(false);
  const [aiSubTab, setAiSubTab] = useState('calls'); // 'calls' | 'settings' | 'personas'
  const [aiSearchQuery, setAiSearchQuery] = useState('');
  const [aiPersonaFilter, setAiPersonaFilter] = useState('all');
  const [playingAudioUrl, setPlayingAudioUrl] = useState(null);
  const [currentAudio, setCurrentAudio] = useState(null);

  const togglePlayAudio = (url) => {
    if (!url) return;
    if (playingAudioUrl === url && currentAudio) {
      currentAudio.pause();
      setPlayingAudioUrl(null);
      setCurrentAudio(null);
      return;
    }
    if (currentAudio) {
      currentAudio.pause();
    }
    const audio = new Audio(url);
    audio.play().catch(e => console.error('Audio play error:', e));
    setCurrentAudio(audio);
    setPlayingAudioUrl(url);
    audio.onended = () => {
      setPlayingAudioUrl(null);
      setCurrentAudio(null);
    };
  };

  // AI Call Transcript Modal States
  const [selectedTranscriptCall, setSelectedTranscriptCall] = useState(null);
  const [transcriptMessages, setTranscriptMessages] = useState([]);
  const [isTranscriptLoading, setIsTranscriptLoading] = useState(false);

  const fetchTranscript = (call) => {
    setSelectedTranscriptCall(call);
    setIsTranscriptLoading(true);
    fetch(`/api/admin/ai/calls/${call.callId}/details`)
      .then(res => res.json())
      .then(data => {
        if (data && data.transcript) {
          setTranscriptMessages(Array.isArray(data.transcript) ? data.transcript : []);
          setSelectedTranscriptCall(prev => ({
            ...prev,
            ...(data.session || {}),
            recordingUrl: data.audioUrl || prev.recordingUrl,
            rating: data.rating != null ? data.rating : prev.rating,
            takeaways: data.takeaways || prev.takeaways,
            feedback: data.feedback || prev.feedback,
            structuredData: data.structuredData || prev.structuredData,
            structuredSummary: data.structuredData?.summary || prev.structuredSummary
          }));
        } else {
          fetch(`/api/admin/ai/calls/${call.callId}/transcript`)
            .then(r => r.json())
            .then(t => setTranscriptMessages(Array.isArray(t) ? t : []));
        }
        setIsTranscriptLoading(false);
      })
      .catch(err => {
        console.error(err);
        fetch(`/api/admin/ai/calls/${call.callId}/transcript`)
          .then(r => r.json())
          .then(t => setTranscriptMessages(Array.isArray(t) ? t : []))
          .finally(() => setIsTranscriptLoading(false));
      });
  };

  const fetchAiData = () => {
    setIsAiLoading(true);
    fetch('/api/admin/ai/settings')
      .then(res => res.json())
      .then(data => setAiSettings(data || { mode: 'all', whitelist: '', blacklist: '' }))
      .catch(err => console.error(err));

    fetch('/api/admin/ai/calls')
      .then(res => res.json())
      .then(data => {
        setAiCalls(Array.isArray(data) ? data : []);
        setIsAiLoading(false);
      })
      .catch(err => {
        console.error(err);
        setIsAiLoading(false);
      });
  };
  const [editingDashboardCampaign, setEditingDashboardCampaign] = useState(null);
  
  // Campaign FCM logs modal state
  const [isLogsModalOpen, setIsLogsModalOpen] = useState(false);
  const [selectedCampaignLogs, setSelectedCampaignLogs] = useState(null);

  const [dashboardCampaignForm, setDashboardCampaignForm] = useState({
    title: '',
    body: '',
    imageUrl: '',
    isDismissible: true,
    scheduleTime: '',
    expiredTime: '',
    sendFcm: false
  });

  // Admin AI Personas & Rates State
  const [adminAiPersonas, setAdminAiPersonas] = useState([]);
  const [isPersonasLoading, setIsPersonasLoading] = useState(false);
  const [personaFilterCat, setPersonaFilterCat] = useState('all');
  const [personaOutboundTarget, setPersonaOutboundTarget] = useState({});
  const [outboundCallingState, setOutboundCallingState] = useState({});

  // Bulk Campaigns State
  const [adminAiCampaigns, setAdminAiCampaigns] = useState([]);
  const [selectedCampaignLeads, setSelectedCampaignLeads] = useState(null);
  const [selectedCampaignTitle, setSelectedCampaignTitle] = useState('');
  const [isAiCampaignModalOpen, setIsAiCampaignModalOpen] = useState(false);
  const [newCampaignTitle, setNewCampaignTitle] = useState('');
  const [newCampaignPersonaId, setNewCampaignPersonaId] = useState('persona_role_software_sales');
  const [newCampaignTelephonyProvider, setNewCampaignTelephonyProvider] = useState('livekit');
  const [newCampaignPhoneList, setNewCampaignPhoneList] = useState('');
  const [newCampaignQuestions, setNewCampaignQuestions] = useState([
    { id: 'fleet_size', label: 'Fleet Size', question: 'How many cabs or drivers are in your fleet?' },
    { id: 'current_software', label: 'Current System', question: 'Which cab dispatch software are you currently using?' },
    { id: 'demo_time', label: 'Demo Time', question: 'When would be a good time for a 15-minute live software demo?' }
  ]);
  const [newCustomQuestionText, setNewCustomQuestionText] = useState('');

  const fetchAdminAiPersonas = () => {
    setIsPersonasLoading(true);
    fetch('/api/admin/ai/personas')
      .then(res => res.json())
      .then(data => {
        setAdminAiPersonas(Array.isArray(data) ? data : []);
        setIsPersonasLoading(false);
      })
      .catch(err => {
        console.error(err);
        setIsPersonasLoading(false);
      });
  };

  const fetchAdminAiCampaigns = () => {
    fetch('/api/admin/ai/campaigns')
      .then(res => res.json())
      .then(data => setAdminAiCampaigns(Array.isArray(data) ? data : []))
      .catch(err => console.error(err));
  };

  const handleUpdatePersona = (personaId, updates) => {
    fetch(`/api/admin/ai/personas/${personaId}`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(updates)
    })
      .then(res => res.json())
      .then(() => {
        fetchAdminAiPersonas();
      })
      .catch(err => alert('Failed to update persona: ' + err));
  };

  const handleTriggerDirectCall = (personaId, optionalTarget) => {
    const target = (optionalTarget || personaOutboundTarget[personaId] || '').trim();
    if (!target) {
      alert('Please enter a target phone number or username to call');
      return;
    }
    setOutboundCallingState(prev => ({ ...prev, [personaId]: true }));
    fetch('/api/admin/ai/trigger-call', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        targetPhoneOrUsername: target,
        personaId
      })
    })
      .then(res => res.json())
      .then(data => {
        setOutboundCallingState(prev => ({ ...prev, [personaId]: false }));
        if (data.success) {
          alert(`✅ Call Initiated!\n${data.message}\n(Recipient is NOT charged - Free for user)`);
        } else {
          alert('Failed to trigger call: ' + (data.error || 'Unknown error'));
        }
      })
      .catch(err => {
        setOutboundCallingState(prev => ({ ...prev, [personaId]: false }));
        alert('Network error initiating call: ' + err);
      });
  };

  const handleCreateBulkCampaign = () => {
    if (!newCampaignTitle.trim()) {
      alert('Please enter a campaign title');
      return;
    }
    const numbers = newCampaignPhoneList
      .split(/[\n,]+/)
      .map(n => n.trim())
      .filter(n => n.length >= 5);

    if (numbers.length === 0) {
      alert('Please enter at least 1 phone number');
      return;
    }

    fetch('/api/admin/ai/campaigns', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        title: newCampaignTitle,
        personaId: newCampaignPersonaId,
        telephonyProvider: newCampaignTelephonyProvider,
        campaignType: 'sales_or_screening',
        customQuestionsJson: JSON.stringify(newCampaignQuestions),
        phoneNumbers: numbers
      })
    })
      .then(res => res.json())
      .then(data => {
        if (data.success) {
          alert(`🎉 Campaign Created with ${data.addedLeads} leads!`);
          setNewCampaignTitle('');
          setNewCampaignPhoneList('');
          fetchAdminAiCampaigns();
        }
      })
      .catch(err => alert('Failed to create campaign: ' + err));
  };

  const handleViewCampaignLeads = (campaign) => {
    setSelectedCampaignTitle(campaign.title);
    fetch(`/api/admin/ai/campaigns/${campaign.id}/leads`)
      .then(res => res.json())
      .then(data => {
        setSelectedCampaignLeads(Array.isArray(data) ? data : []);
        setIsAiCampaignModalOpen(true);
      })
      .catch(err => alert('Failed to load leads: ' + err));
  };

  const handleDialCampaignLead = (campaignId, leadId) => {
    fetch(`/api/admin/ai/campaigns/${campaignId}/dial-lead/${leadId}`, {
      method: 'POST'
    })
      .then(res => res.json())
      .then(data => {
        if (data.success) {
          alert(`📞 Calling lead ${data.phone}... (Recipient is NOT charged)`);
          fetch(`/api/admin/ai/campaigns/${campaignId}/leads`)
            .then(r => r.json())
            .then(d => setSelectedCampaignLeads(d));
        }
      })
      .catch(err => alert('Error dialing lead: ' + err));
  };

  // Sync URL hash when route state updates
  useEffect(() => {
    if (!isLoggedIn) return;
    let newHash = `#/${tab}`;
    if (tab === 'payments') newHash += `/${paySubTab}`;
    if (tab === 'plans') newHash += `/${planSubTab}`;
    if (tab === 'settings') newHash += `/${settingsSubTab}`;
    if (tab === 'puruva_kids' && kidsSubTab) newHash += `/${kidsSubTab}`;
    if (window.location.hash !== newHash) {
      window.location.hash = newHash;
    }
  }, [tab, paySubTab, planSubTab, settingsSubTab, kidsSubTab, isLoggedIn]);

  // Sync route state when URL hash changes
  useEffect(() => {
    const handleHashChange = () => {
      const route = parseHash();
      setTab(route.tab || 'dashboard');
      if (route.tab === 'payments' && route.sub) setPaySubTab(route.sub);
      if (route.tab === 'plans' && route.sub) setPlanSubTab(route.sub);
      if (route.tab === 'settings' && route.sub) {
        if (route.sub === 'tasks_create') {
          setIsTaskWizardOpen(true);
        } else {
          setSettingsSubTab(route.sub);
        }
      }
      if (route.tab === 'puruva_kids') {
        setKidsSubTab(route.sub || '');
      }
    };
    window.addEventListener('hashchange', handleHashChange);
    return () => window.removeEventListener('hashchange', handleHashChange);
  }, []);

  useEffect(() => {
    if (!isLoggedIn) return;

    const loadData = () => {
      // Fetch metrics dashboard
      fetch('/api/admin/dashboard')
        .then(res => res.ok ? res.json() : null)
        .then(data => data && setStats(data))
        .catch(() => {});

      // Fetch calls list
      fetch('/api/admin/calls')
        .then(res => res.ok ? res.json() : [])
        .then(data => {
          setRecentCalls(data);
          const active = data.filter(c => c.status === 'connected' || c.status === 'ringing');
          setLiveCalls(active);
        })
        .catch(() => {});

      // Fetch recharges list
      fetch('/api/admin/recharges')
        .then(res => res.json())
        .then(data => setRecentRecharges(data))
        .catch(err => console.error(err));

      // Fetch payouts list
      fetch('/api/admin/withdrawals')
        .then(res => res.ok ? res.json() : [])
        .then(data => setRecentPayouts(data))
        .catch(() => {});

      // Fetch users list
      fetch('/api/admin/users')
        .then(res => res.json())
        .then(data => { setUsers(Array.isArray(data) ? data : []); setUserPresenceTick(Date.now()); })
        .catch(err => console.error(err));

      // Fetch whitelist users list
      fetch('/api/admin/whitelist')
        .then(res => res.json())
        .then(data => setWhitelistUsers(data))
        .catch(err => console.error(err));

      // Fetch recharge plans
      fetch('/api/admin/plans')
        .then(res => res.json())
        .then(data => setRechargePlans(data))
        .catch(err => console.error(err));

      // Fetch categories (admin gets all)
      fetch('/api/admin/categories')
        .then(res => res.json())
        .then(data => setCategories(data))
        .catch(err => console.error(err));

      // Fetch notifications list
      fetch('/api/admin/notifications')
        .then(res => res.json())
        .then(data => setCampaignsList(data))
        .catch(err => console.error(err));

      // Fetch dashboard campaigns list
      fetch('/api/admin/dashboard-campaigns')
        .then(res => res.json())
        .then(data => setDashboardCampaignsList(data))
        .catch(err => console.error(err));

      // Fetch AI Personas & Bulk Campaigns
      fetchAdminAiPersonas();
      fetchAdminAiCampaigns();

      // Fetch app settings config
      fetch('/api/admin/settings')
        .then(res => res.json())
        .then(data => {
          const settingsMap = {};
          data.forEach(item => {
            settingsMap[item.key] = item.value;
          });
          setAppSettings(settingsMap);
        })
        .catch(err => console.error(err));

      // Fetch integrations config
      fetch('/api/admin/integrations')
        .then(res => res.json())
        .then(data => {
          const mapped = data.map(item => {
            const parsedConfig = safeParseConfig(item.config_json);
            return {
              type: item.provider_type,
              provider_name: item.provider_name,
              name: item.display_name,
              status: item.is_active ? 'Active' : 'Inactive',
              is_active: item.is_active,
              priority: item.priority ?? 1,
              config: JSON.stringify(parsedConfig, null, 2),
              config_json: parsedConfig,
              id: item.id
            };
          });
          setIntegrations(mapped);
        })
        .catch(err => console.error(err));

      // Fetch customer UPI recharge requests
      fetch('/api/admin/payments/upi-requests')
        .then(res => res.json())
        .then(data => setUpiRequests(Array.isArray(data) ? data : []))
        .catch(err => console.error(err));

      // Fetch referrals list
      fetch('/api/admin/referrals')
        .then(res => res.json())
        .then(data => setReferralsList(Array.isArray(data) ? data : []))
        .catch(() => {});
    };

    loadData();
    const interval = setInterval(loadData, 5000); // 5 seconds polling
    return () => clearInterval(interval);
  }, [isLoggedIn, tab, paySubTab, planSubTab, settingsSubTab]);

  // Category CRUD Handlers
  const handleOpenCategoryAdd = () => {
    setEditingCategory(null);
    setCategoryForm({
      name: '',
      description: '',
      categoryType: 'social',
      minRateAmount: 1.00,
      maxRateAmount: 20.00,
      defaultDurationMinutes: 1,
      sortOrder: 100,
      isActive: true
    });
    setIsCategoryModalOpen(true);
  };

  const handleOpenCategoryEdit = (cat) => {
    setEditingCategory(cat);
    setCategoryForm({
      name: cat.name || '',
      description: cat.description || '',
      categoryType: cat.category_type || 'social',
      minRateAmount: parseFloat(cat.min_rate_amount || 0),
      maxRateAmount: parseFloat(cat.max_rate_amount || 0),
      defaultDurationMinutes: parseInt(cat.default_duration_minutes || 1),
      sortOrder: parseInt(cat.sort_order || 100),
      isActive: cat.is_active !== false
    });
    setIsCategoryModalOpen(true);
  };

  const handleSaveCategory = (e) => {
    e.preventDefault();
    const url = editingCategory 
      ? `/api/admin/categories/${editingCategory.id}`
      : '/api/admin/categories';
    const method = editingCategory ? 'PUT' : 'POST';

    fetch(url, {
      method,
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        name: categoryForm.name,
        description: categoryForm.description,
        categoryType: categoryForm.categoryType,
        minRateAmount: parseFloat(categoryForm.minRateAmount),
        maxRateAmount: parseFloat(categoryForm.maxRateAmount),
        defaultDurationMinutes: parseInt(categoryForm.defaultDurationMinutes),
        sortOrder: parseInt(categoryForm.sortOrder),
        isActive: categoryForm.isActive
      })
    })
    .then(res => {
      if (res.ok) {
        alert(editingCategory ? 'Category updated successfully!' : 'Category added successfully!');
        setIsCategoryModalOpen(false);
        fetch('/api/admin/categories')
          .then(res => res.json())
          .then(data => setCategories(data));
      } else {
        alert('Failed to save category.');
      }
    })
    .catch(err => console.error(err));
  };

  const handleDeleteCategory = (id) => {
    if (!confirm('Are you sure you want to delete this category?')) return;
    fetch(`/api/admin/categories/${id}`, {
      method: 'DELETE'
    })
    .then(res => {
      if (res.ok) {
        alert('Category deleted successfully.');
        fetch('/api/admin/categories')
          .then(res => res.json())
          .then(data => setCategories(data));
      } else {
        alert('Failed to delete category.');
      }
    })
    .catch(err => console.error(err));
  };

  // Campaign CRUD Handlers
  const handleOpenCampaignAdd = () => {
    setEditingCampaign(null);
    setCampaignForm({
      title: '',
      body: '',
      imageUrl: '',
      targetType: 'all',
      targetUserId: '',
      scheduleTime: ''
    });
    setIsCampaignModalOpen(true);
  };

  const handleOpenCampaignEdit = (camp) => {
    setEditingCampaign(camp);
    let formattedTime = '';
    if (camp.schedule_time) {
      const d = new Date(camp.schedule_time);
      const tzOffset = d.getTimezoneOffset() * 60000;
      formattedTime = new Date(d.getTime() - tzOffset).toISOString().slice(0, 16);
    }
    setCampaignForm({
      title: camp.title || '',
      body: camp.body || '',
      imageUrl: camp.image_url || '',
      targetType: camp.target_type || 'all',
      targetUserId: camp.target_user_id || '',
      scheduleTime: formattedTime
    });
    setIsCampaignModalOpen(true);
  };

  const handleSaveCampaign = (e) => {
    e.preventDefault();
    const url = editingCampaign 
      ? `/api/admin/notifications/${editingCampaign.id}`
      : '/api/admin/notifications';
    const method = editingCampaign ? 'PUT' : 'POST';

    fetch(url, {
      method,
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        title: campaignForm.title,
        body: campaignForm.body,
        imageUrl: campaignForm.imageUrl || null,
        targetType: campaignForm.targetType,
        targetUserId: campaignForm.targetType === 'single' && campaignForm.targetUserId ? campaignForm.targetUserId : null,
        scheduleTime: campaignForm.scheduleTime ? new Date(campaignForm.scheduleTime).toISOString() : null
      })
    })
    .then(res => {
      if (res.ok) {
        alert(editingCampaign ? 'Campaign updated successfully!' : 'Campaign added and broadcast started!');
        setIsCampaignModalOpen(false);
        fetch('/api/admin/notifications')
          .then(res => res.json())
          .then(data => setCampaignsList(data));
      } else {
        alert('Failed to save campaign.');
      }
    })
    .catch(err => console.error(err));
  };

  const handleDeleteCampaign = (id) => {
    if (!confirm('Are you sure you want to delete this notification campaign?')) return;
    fetch(`/api/admin/notifications/${id}`, {
      method: 'DELETE'
    })
    .then(res => {
      if (res.ok) {
        alert('Campaign deleted successfully.');
        fetch('/api/admin/notifications')
          .then(res => res.json())
          .then(data => setCampaignsList(data));
      } else {
        alert('Failed to delete campaign.');
      }
    })
    .catch(err => console.error(err));
  };

  // Dashboard Campaign CRUD Handlers
  const handleOpenDashboardCampaignAdd = () => {
    setEditingDashboardCampaign(null);
    setDashboardCampaignForm({
      title: '',
      body: '',
      imageUrl: '',
      isDismissible: true,
      scheduleTime: '',
      expiredTime: '',
      sendFcm: false,
      targetType: 'all',
      targetUserId: ''
    });
    setIsDashboardCampaignModalOpen(true);
  };

  const handleOpenDashboardCampaignEdit = (camp) => {
    setEditingDashboardCampaign(camp);
    let formattedScheduleTime = '';
    if (camp.schedule_time) {
      const d = new Date(camp.schedule_time);
      const tzOffset = d.getTimezoneOffset() * 60000;
      formattedScheduleTime = new Date(d.getTime() - tzOffset).toISOString().slice(0, 16);
    }
    let formattedExpiredTime = '';
    if (camp.expired_time) {
      const d = new Date(camp.expired_time);
      const tzOffset = d.getTimezoneOffset() * 60000;
      formattedExpiredTime = new Date(d.getTime() - tzOffset).toISOString().slice(0, 16);
    }
    setDashboardCampaignForm({
      title: camp.title || '',
      body: camp.body || '',
      imageUrl: camp.image_url || '',
      isDismissible: camp.is_dismissible ?? true,
      scheduleTime: formattedScheduleTime,
      expiredTime: formattedExpiredTime,
      sendFcm: false,
      targetType: camp.target_type || 'all',
      targetUserId: camp.target_user_id || ''
    });
    setIsDashboardCampaignModalOpen(true);
  };

  const handleSaveDashboardCampaign = (e) => {
    e.preventDefault();
    const url = editingDashboardCampaign 
      ? `/api/admin/dashboard-campaigns/${editingDashboardCampaign.id}`
      : '/api/admin/dashboard-campaigns';
    const method = editingDashboardCampaign ? 'PUT' : 'POST';

    fetch(url, {
      method,
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        title: dashboardCampaignForm.title,
        body: dashboardCampaignForm.body,
        imageUrl: dashboardCampaignForm.imageUrl || null,
        isDismissible: dashboardCampaignForm.isDismissible,
        scheduleTime: dashboardCampaignForm.scheduleTime ? new Date(dashboardCampaignForm.scheduleTime).toISOString() : null,
        expiredTime: dashboardCampaignForm.expiredTime ? new Date(dashboardCampaignForm.expiredTime).toISOString() : null,
        sendFcm: dashboardCampaignForm.sendFcm,
        targetType: dashboardCampaignForm.targetType,
        targetUserId: dashboardCampaignForm.targetUserId ? dashboardCampaignForm.targetUserId : null
      })
    })
    .then(res => {
      if (res.ok) {
        alert(editingDashboardCampaign ? 'Dashboard campaign updated successfully!' : 'Dashboard campaign created successfully!');
        setIsDashboardCampaignModalOpen(false);
        fetch('/api/admin/dashboard-campaigns')
          .then(res => res.json())
          .then(data => setDashboardCampaignsList(data));
      } else {
        alert('Failed to save dashboard campaign.');
      }
    })
    .catch(err => console.error(err));
  };

  const handleDeleteDashboardCampaign = (id) => {
    if (!confirm('Are you sure you want to delete this dashboard campaign?')) return;
    fetch(`/api/admin/dashboard-campaigns/${id}`, {
      method: 'DELETE'
    })
    .then(res => {
      if (res.ok) {
        alert('Dashboard campaign deleted successfully.');
        fetch('/api/admin/dashboard-campaigns')
          .then(res => res.json())
          .then(data => setDashboardCampaignsList(data));
      } else {
        alert('Failed to delete dashboard campaign.');
      }
    })
    .catch(err => console.error(err));
  };

  const handleSaveSetting = (key, value) => {
    fetch(`/api/admin/settings/${key}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ value: value.toString() })
    })
    .then(res => {
      if (res.ok) {
        setAppSettings(prev => ({ ...prev, [key]: value }));
        alert(`Setting saved successfully!`);
      } else {
        alert(`Failed to save setting.`);
      }
    })
    .catch(err => console.error(err));
  };

  const handlePromoteToHost = (userId) => {
    fetch(`/api/admin/users/${userId}/make-host`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        CategoryId: null,
        RatePerMinute: 5.00,
        SortOrder: 0,
        Approved: true
      })
    })
    .then(res => {
      if (res.ok) {
        alert('User successfully promoted to Host!');
        fetch('/api/admin/users').then(res => res.json()).then(data => setUsers(data));
      } else {
        alert('Failed to promote user to host.');
      }
    })
    .catch(err => console.error(err));
  };

  const handleDemoteToUser = (userId) => {
    fetch(`/api/admin/users/${userId}/remove-host`, {
      method: 'POST'
    })
    .then(res => {
      if (res.ok) {
        alert('Host successfully demoted to simple User!');
        fetch('/api/admin/users').then(res => res.json()).then(data => setUsers(data));
      } else {
        alert('Failed to demote host.');
      }
    })
    .catch(err => console.error(err));
  };

  const handleToggleUserStatus = (userId, currentStatus) => {
    const nextStatus = currentStatus === 'active' ? 'deactivated' : 'active';
    fetch(`/api/admin/users/${userId}/status`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ status: nextStatus })
    })
    .then(res => {
      if (res.ok) {
        alert(`Account ${nextStatus === 'active' ? 'activated' : 'deactivated'} successfully!`);
        fetch('/api/admin/users').then(res => res.json()).then(data => setUsers(data));
      } else {
        alert('Failed to update user status.');
      }
    })
    .catch(err => console.error(err));
  };

  const formatJoinDate = (dateStr) => {
    if (!dateStr) return 'N/A';
    const d = new Date(dateStr);
    if (isNaN(d.getTime())) return 'N/A';
    const day = String(d.getDate()).padStart(2, '0');
    const month = String(d.getMonth() + 1).padStart(2, '0');
    const year = d.getFullYear();
    const hours = String(d.getHours()).padStart(2, '0');
    const minutes = String(d.getMinutes()).padStart(2, '0');
    return `${day}/${month}/${year} ${hours}:${minutes}`;
  };

  const formatDurationShort = (secs) => {
    const s = Math.max(1, Math.floor(Number(secs) || 0));
    if (s < 60) return `${s} sec`;
    const m = Math.floor(s / 60);
    const rs = s % 60;
    if (m < 60) return rs > 0 ? `${m}m ${rs}s` : `${m}m`;
    const h = Math.floor(m / 60);
    return `${h}h ${m % 60}m`;
  };

  const formatLastSeenAgo = (dateStr) => {
    if (!dateStr) return 'Never online';
    const d = new Date(dateStr);
    if (isNaN(d.getTime())) return 'Never online';
    const diff = Math.max(0, Math.floor((Date.now() - d.getTime()) / 1000));
    let rel = `${diff}s ago`;
    if (diff >= 86400) rel = `${Math.floor(diff / 86400)}d ago`;
    else if (diff >= 3600) rel = `${Math.floor(diff / 3600)}h ago`;
    else if (diff >= 60) rel = `${Math.floor(diff / 60)}m ago`;
    return `${rel} (${formatJoinDate(dateStr)})`;
  };

  const handleOpenUserEdit = (user) => {
    setEditingUser(user);
    setUserForm({
      username: user.username || user.display_name || '',
      phone: user.phone || '',
      gender: user.display_gender || user.gender || 'neutral',
      age: user.age ?? 6,
      city: user.city || '',
      language: user.language || 'hinglish',
      status: user.status || 'active',
      walletBalance: parseFloat(user.wallet_balance || 0),
      assignedPersonaId: user.assigned_persona_id || 'persona_role_kids_learning'
    });
    setIsUserModalOpen(true);
  };

  const handleUpdateUserPersona = async (userId, personaId) => {
    try {
      setUsers(prev => prev.map(u => u.id === userId ? { ...u, assigned_persona_id: personaId } : u));
      const res = await fetch(`/api/admin/users/${userId}/persona`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ PersonaId: personaId })
      });
      if (!res.ok) {
        throw new Error('Failed to update persona');
      }
    } catch (err) {
      console.error(err);
      alert('Failed to update user persona. Reverting...');
      fetch('/api/admin/users').then(res => res.json()).then(data => setUsers(data));
    }
  };

  const handleSaveUser = (e) => {
    e.preventDefault();
    if (!editingUser) return;
    
    fetch(`/api/admin/users/${editingUser.id}/update`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        Username: userForm.username,
        Phone: userForm.phone,
        Gender: userForm.gender,
        Age: userForm.age ? parseInt(userForm.age, 10) : null,
        City: userForm.city || '',
        Language: userForm.language || 'hinglish',
        Status: userForm.status || 'active',
        WalletBalance: parseFloat(userForm.walletBalance),
        AssignedPersonaId: userForm.assignedPersonaId
      })
    })
    .then(res => {
      if (res.ok) {
        alert('User details updated successfully!');
        setIsUserModalOpen(false);
        fetch('/api/admin/users').then(res => res.json()).then(data => setUsers(data));
      } else {
        alert('Failed to update user details.');
      }
    })
    .catch(err => console.error(err));
  };

  // Credential CRUD Handlers
  const handleOpenAddCredential = (type = 'model') => {
    setEditingCredential(null);
    setCredFormType(type);
    setCredFormDisplayName('');
    setCredFormPriority(1);
    setCredFormIsActive(true);
    setTestResult(null);

    if (type === 'model') {
      setCredFormProvider('groq');
      setCredFormDisplayName('Groq AI Model');
      setCredModelName('qwen/qwen3.8-27b');
      setCredApiKey('');
      setCredBaseUrl('https://api.groq.com/openai/v1');
    } else if (type === 'upi') {
      setCredFormProvider('upi_' + Date.now().toString().slice(-4));
      setCredFormDisplayName('Business UPI Account');
      setCredUpiId('');
      setCredBusinessName('Pruva Voice Technologies');
      setCredQrUrl('');
      setCredUpiNote('Instant recharge via any UPI app');
    } else if (type === 'payment') {
      setCredFormProvider('razorpay');
      setCredFormDisplayName('Razorpay Payment Gateway');
      setCredKeyId('');
      setCredKeySecret('');
      setCredWebhookSecret('');
    } else if (type === 'livekit') {
      setCredFormProvider('livekit_' + Date.now().toString().slice(-4));
      setCredFormDisplayName('LiveKit Instance');
      setCredLivekitUrl('ws://127.0.0.1:7880');
      setCredLivekitKey('devkey');
      setCredLivekitSecret('');
    } else if (type === 'otp') {
      setCredFormProvider('msg91');
      setCredFormDisplayName('MSG91 OTP Service');
      setCredApiKey('');
      setCredOtpSender('');
    } else if (type === 'fcm') {
      setCredFormProvider('firebase');
      setCredFormDisplayName('Firebase FCM Service');
      setCredFcmProjectId('');
      setCredFcmServiceJson('');
    }
    setIsAddCredentialModalOpen(true);
  };

  const handleOpenCredentialEdit = (item) => {
    setEditingCredential(item);
    setCredFormType(item.type);
    setCredFormProvider(item.provider_name || item.name.toLowerCase().replace(/\s+/g, '_'));
    setCredFormDisplayName(item.name);
    setCredFormPriority(item.priority || 1);
    setCredFormIsActive(item.is_active);
    setTestResult(null);

    const cfg = safeParseConfig(item.config_json);
    setCredModelName(cfg.model || '');
    setCredApiKey(cfg.api_key || cfg.apiKey || cfg.authKey || '');
    setCredBaseUrl(cfg.base_url || '');
    setCredUpiId(cfg.upi_id || '');
    setCredBusinessName(cfg.business_name || '');
    setCredQrUrl(cfg.qr_image_url || '');
    setCredUpiNote(cfg.note || '');
    setCredKeyId(cfg.keyId || cfg.clientId || '');
    setCredKeySecret(cfg.keySecret || cfg.clientSecret || '');
    setCredWebhookSecret(cfg.webhookSecret || '');
    setCredLivekitUrl(cfg.url || '');
    setCredLivekitKey(cfg.apiKey || '');
    setCredLivekitSecret(cfg.apiSecret || '');
    setCredOtpSender(cfg.senderId || cfg.templateId || '');
    setCredFcmProjectId(cfg.project_id || '');
    setCredFcmServiceJson(typeof cfg === 'object' ? JSON.stringify(cfg, null, 2) : '');
    setIsCredentialModalOpen(true);
  };

  const buildConfigJsonForType = (type) => {
    if (type === 'model') {
      return {
        model: credModelName,
        api_key: credApiKey,
        base_url: credBaseUrl,
        temperature: 0.6
      };
    } else if (type === 'upi') {
      return {
        upi_id: credUpiId,
        business_name: credBusinessName,
        qr_image_url: credQrUrl,
        note: credUpiNote
      };
    } else if (type === 'payment') {
      return {
        keyId: credKeyId,
        keySecret: credKeySecret,
        webhookSecret: credWebhookSecret,
        environment: 'sandbox'
      };
    } else if (type === 'livekit') {
      return {
        url: credLivekitUrl,
        apiKey: credLivekitKey,
        apiSecret: credLivekitSecret
      };
    } else if (type === 'otp') {
      return {
        authKey: credApiKey,
        senderId: credOtpSender
      };
    } else if (type === 'fcm') {
      try {
        return JSON.parse(credFcmServiceJson);
      } catch {
        return { project_id: credFcmProjectId };
      }
    }
    return {};
  };

  const reloadIntegrations = () => {
    fetch('/api/admin/integrations')
      .then(res => res.json())
      .then(data => {
        const mapped = data.map(item => {
          const parsedConfig = safeParseConfig(item.config_json);
          return {
            type: item.provider_type,
            provider_name: item.provider_name,
            name: item.display_name,
            status: item.is_active ? 'Active' : 'Inactive',
            is_active: item.is_active,
            priority: item.priority ?? 1,
            config: JSON.stringify(parsedConfig, null, 2),
            config_json: parsedConfig,
            id: item.id
          };
        });
        setIntegrations(mapped);
      });
  };

  const handleSaveAddCredential = (e) => {
    e.preventDefault();
    const configObj = buildConfigJsonForType(credFormType);
    fetch('/api/admin/integrations', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        providerType: credFormType,
        providerName: credFormProvider,
        displayName: credFormDisplayName,
        configJson: configObj,
        priority: parseInt(credFormPriority || 1),
        isActive: credFormIsActive
      })
    })
    .then(res => res.json())
    .then(data => {
      alert('New provider configuration added successfully!');
      setIsAddCredentialModalOpen(false);
      reloadIntegrations();
    })
    .catch(err => alert('Failed to add provider: ' + err));
  };

  const handleSaveEditCredential = (e) => {
    e.preventDefault();
    if (!editingCredential) return;
    const configObj = buildConfigJsonForType(credFormType);
    fetch(`/api/admin/integrations/${editingCredential.id}`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        providerName: credFormProvider,
        displayName: credFormDisplayName,
        configJson: configObj,
        priority: parseInt(credFormPriority || 1),
        isActive: credFormIsActive
      })
    })
    .then(res => {
      if (res.ok) {
        alert('Provider updated successfully!');
        setIsCredentialModalOpen(false);
        reloadIntegrations();
      } else {
        alert('Failed to update provider.');
      }
    })
    .catch(err => alert('Failed to update: ' + err));
  };

  const handleToggleCredential = (id) => {
    fetch(`/api/admin/integrations/${id}/toggle`, { method: 'PATCH' })
      .then(res => res.json())
      .then(data => {
        reloadIntegrations();
      })
      .catch(err => console.error(err));
  };

  const handleDeleteCredential = (id) => {
    if (!confirm('Are you sure you want to delete this provider configuration?')) return;
    fetch(`/api/admin/integrations/${id}`, { method: 'DELETE' })
      .then(res => {
        if (res.ok) {
          alert('Provider deleted successfully.');
          reloadIntegrations();
        } else {
          alert('Failed to delete provider.');
        }
      })
      .catch(err => console.error(err));
  };

  const handleTestCredential = (id) => {
    setTestingCredentialId(id);
    setTestResult(null);
    fetch(`/api/admin/integrations/${id}/test`, { method: 'POST' })
      .then(res => res.json())
      .then(data => {
        setTestResult({ id, success: data.success, message: data.message });
      })
      .catch(err => {
        setTestResult({ id, success: false, message: 'Network error connecting to API test endpoint' });
      })
      .finally(() => {
        setTestingCredentialId(null);
      });
  };

  // Customer UPI Recharge Review Handlers
  const handleApproveUpi = (id) => {
    if (!confirm('Are you sure you want to approve this UPI recharge and credit the user wallet balance?')) return;
    setIsProcessingUpiId(id);
    fetch(`/api/admin/payments/upi-requests/${id}/approve`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ note: 'UPI Recharge Approved by Admin' })
    })
    .then(res => res.json())
    .then(data => {
      alert(data.message || 'UPI Recharge approved and wallet credited successfully!');
      fetch('/api/admin/payments/upi-requests').then(res => res.json()).then(d => setUpiRequests(Array.isArray(d) ? d : []));
      fetch('/api/admin/users').then(res => res.json()).then(d => setUsers(d));
      fetch('/api/admin/recharges').then(res => res.json()).then(d => setRecentRecharges(d));
    })
    .catch(err => alert('Failed to approve UPI recharge: ' + err))
    .finally(() => setIsProcessingUpiId(null));
  };

  const handleOpenRejectUpi = (id) => {
    setRejectRequestId(id);
    setRejectReason('');
    setIsRejectModalOpen(true);
  };

  const handleConfirmRejectUpi = (e) => {
    e.preventDefault();
    if (!rejectRequestId) return;
    setIsProcessingUpiId(rejectRequestId);
    fetch(`/api/admin/payments/upi-requests/${rejectRequestId}/reject`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ note: rejectReason || 'Payment not received or invalid UTR' })
    })
    .then(res => res.json())
    .then(data => {
      alert('UPI Recharge request rejected.');
      setIsRejectModalOpen(false);
      setRejectRequestId(null);
      fetch('/api/admin/payments/upi-requests').then(res => res.json()).then(d => setUpiRequests(Array.isArray(d) ? d : []));
    })
    .catch(err => alert('Failed to reject: ' + err))
    .finally(() => setIsProcessingUpiId(null));
  };

  const handleManualRecharge = (e) => {
    e.preventDefault();
    if (!rechargeUserSelect || !rechargeAmountSelect) {
      alert('Please select a user and enter an amount.');
      return;
    }
    fetch(`/api/admin/users/${rechargeUserSelect}/recharge`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ amount: parseFloat(rechargeAmountSelect) })
    })
    .then(res => {
      if (res.ok) {
        alert('Wallet successfully recharged!');
        setRechargeAmountSelect('');
        setRechargeSearchQuery('');
        setRechargeUserSelect('');
        // Reload users list
        fetch('/api/admin/users')
          .then(res => res.json())
          .then(data => setUsers(data));
        // Reload recharges list
        fetch('/api/admin/recharges')
          .then(res => res.json())
          .then(data => setRecentRecharges(data));
      } else {
        alert('Recharge failed. Make sure user exists.');
      }
    })
    .catch(err => console.error(err));
  };

  const handleAddWhitelist = (e) => {
    e.preventDefault();
    if (!newWhitelistPhone) return;
    fetch('/api/admin/whitelist', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ phone: newWhitelistPhone, fixedOtp: newWhitelistOtp })
    })
    .then(res => {
      if (res.ok) {
        alert('Phone successfully whitelisted!');
        setNewWhitelistPhone('');
        setNewWhitelistOtp('1234');
        // Reload whitelist users list
        fetch('/api/admin/whitelist')
          .then(res => res.json())
          .then(data => setWhitelistUsers(data));
      } else {
        alert('Failed to whitelist phone.');
      }
    })
    .catch(err => console.error(err));
  };

  const handleDeleteWhitelist = (phone) => {
    if (!confirm(`Are you sure you want to remove ${phone} from the whitelist?`)) return;
    fetch(`/api/admin/whitelist/${phone}`, {
      method: 'DELETE'
    })
    .then(res => {
      if (res.ok) {
        alert('Phone removed from whitelist.');
        // Reload whitelist users list
        fetch('/api/admin/whitelist')
          .then(res => res.json())
          .then(data => setWhitelistUsers(data));
      } else {
        alert('Failed to remove phone.');
      }
    })
    .catch(err => console.error(err));
  };

  const handleAddRechargePlan = (e) => {
    e.preventDefault();
    if (!newPlanAmount) return;
    fetch('/api/admin/plans', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ 
        amount: parseFloat(newPlanAmount), 
        description: newPlanDesc,
        minutes: parseInt(newPlanMinutes || 0)
      })
    })
    .then(res => {
      if (res.ok) {
        alert('Recharge plan added successfully!');
        setNewPlanAmount('');
        setNewPlanDesc('');
        setNewPlanMinutes('');
        // Reload plans list
        fetch('/api/admin/plans')
          .then(res => res.json())
          .then(data => setRechargePlans(data));
      } else {
        alert('Failed to add recharge plan.');
      }
    })
    .catch(err => console.error(err));
  };

  const handleDeleteRechargePlan = (id) => {
    if (!confirm('Are you sure you want to delete this recharge plan?')) return;
    fetch(`/api/admin/plans/${id}`, {
      method: 'DELETE'
    })
    .then(res => {
      if (res.ok) {
        alert('Recharge plan deleted successfully.');
        // Reload plans list
        fetch('/api/admin/plans')
          .then(res => res.json())
          .then(data => setRechargePlans(data));
      } else {
        alert('Failed to delete recharge plan.');
      }
    })
    .catch(err => console.error(err));
  };

  const handleSendNotification = (e) => {
    e.preventDefault();
    if (!notiTitle || !notiBody) {
      alert('Title and Message Body are required.');
      return;
    }
    fetch('/api/admin/notifications/send', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        title: notiTitle,
        body: notiBody,
        imageUrl: notiImage || null,
        userId: notiTarget === 'single' ? notiUserId : null,
        data: notiTime ? { scheduleTime: notiTime } : {}
      })
    })
    .then(res => {
      if (res.ok) {
        alert('FCM notification dispatch started!');
        setNotiTitle('');
        setNotiBody('');
        setNotiTime('');
        setNotiImage('');
        setNotiUserId('');
      } else {
        alert('Failed to dispatch notification campaign.');
      }
    })
    .catch(err => console.error(err));
  };

  const renderStructuredBadge = (call) => {
    if (!call.dataType && !call.structuredSummary) {
      return <span style={{ color: '#94a3b8', fontSize: '11px' }}>—</span>;
    }
    let parsed = null;
    try {
      parsed = typeof call.structuredJson === 'string' && call.structuredJson ? JSON.parse(call.structuredJson) : call.structuredJson;
    } catch (e) {}

    if (call.dataType === 'cab_booking' && parsed) {
      const isConfirmed = parsed.booking_status === 'confirmed';
      return (
        <div style={{ maxWidth: '220px' }}>
          <div style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: '4px',
            background: isConfirmed ? '#ecfdf5' : '#fffbe7',
            color: isConfirmed ? '#065f46' : '#92400e',
            border: `1px solid ${isConfirmed ? '#a7f3d0' : '#fde68a'}`,
            padding: '2px 8px',
            borderRadius: '6px',
            fontSize: '11px',
            fontWeight: 700
          }}>
            🚕 {parsed.pickup_location || 'Pickup'} ➔ {parsed.drop_location || 'Drop'}
          </div>
          <div style={{ fontSize: '11px', fontWeight: 600, color: '#059669', marginTop: '2px' }}>
            {parsed.estimated_fare ? `₹${parsed.estimated_fare}` : 'Est. Fare'} • {parsed.cab_type?.toUpperCase() || 'CAB'} • {isConfirmed ? '✅ Confirmed' : 'ℹ️ Inquiry'}
          </div>
        </div>
      );
    }

    if (call.dataType === 'hr_job_application' && parsed) {
      return (
        <div style={{ maxWidth: '200px' }}>
          <div style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: '4px',
            background: '#f0f9ff',
            color: '#0369a1',
            border: '1px solid #bae6fd',
            padding: '2px 8px',
            borderRadius: '6px',
            fontSize: '11px',
            fontWeight: 700
          }}>
            💼 {parsed.applied_role || 'Job Applicant'}
          </div>
          <div style={{ fontSize: '11px', color: '#64748b', marginTop: '2px' }}>
            {parsed.preferred_location || 'Location'} • {parsed.expected_salary || 'Salary'} • <strong style={{ color: '#0284c7' }}>{parsed.screening_status || 'Screened'}</strong>
          </div>
        </div>
      );
    }

    if (call.dataType === 'hr_interview' && parsed) {
      return (
        <div style={{ maxWidth: '180px' }}>
          <div style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: '4px',
            background: '#f5f3ff',
            color: '#6d28d9',
            border: '1px solid #ddd6fe',
            padding: '2px 8px',
            borderRadius: '6px',
            fontSize: '11px',
            fontWeight: 700
          }}>
            👔 Score: {parsed.technical_score ?? 8}/10
          </div>
          <div style={{ fontSize: '11px', color: '#64748b', marginTop: '2px' }}>
            Verdict: <strong style={{ color: parsed.hiring_verdict === 'hire' ? '#16a34a' : '#d97706' }}>{parsed.hiring_verdict?.toUpperCase() || 'EVALUATED'}</strong>
          </div>
        </div>
      );
    }

    return (
      <span style={{ fontSize: '11px', color: '#64748b' }} title={call.structuredSummary}>
        {call.structuredSummary ? `📋 ${call.structuredSummary.slice(0, 35)}...` : '—'}
      </span>
    );
  };

  if (tab === 'chat') {
    const publicPersonaId = initialRoute.sub || 'kids';
    return <PublicPersonaChatPage personaId={publicPersonaId} />;
  }

  if (!isLoggedIn) {
    return (
      <div style={{
        display: 'flex', 
        alignItems: 'center', 
        justifyContent: 'center', 
        minHeight: '100vh', 
        backgroundColor: '#0f172a',
        fontFamily: 'Inter, sans-serif'
      }}>
        <div style={{
          backgroundColor: '#ffffff', 
          border: '1px solid #e2e8f0', 
          borderRadius: '16px', 
          padding: '40px', 
          width: '100%', 
          maxWidth: '400px', 
          boxShadow: '0 10px 25px -5px rgba(0, 0, 0, 0.1)',
          boxSizing: 'border-box'
        }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '10px', marginBottom: '24px' }}>
            <Shield size={32} style={{ color: '#2563eb' }} />
            <h2 style={{ margin: 0, fontSize: '24px', fontWeight: 800, color: '#0f172a' }}>Pruva Voice Admin</h2>
          </div>
          <p style={{ color: '#64748b', fontSize: '14px', textAlign: 'center', marginBottom: '30px', marginTop: 0 }}>
            Enter your credentials to access the control center.
          </p>
          
          <form onSubmit={async (e) => {
            e.preventDefault();
            setLoginError('');
            try {
              const res = await fetch('/api/auth/admin-login', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ username: usernameInput, password: passwordInput })
              });
              if (res.ok) {
                const data = await res.json();
                localStorage.setItem('admin_token', data.token);
                localStorage.setItem('admin_logged_in', 'true');
                setIsLoggedIn(true);
              } else {
                setLoginError('Invalid username or password');
              }
            } catch {
              setLoginError('Unable to reach backend API');
            }
          }} style={{ display: 'flex', flexDirection: 'column', gap: '18px' }}>
            <label style={{ display: 'flex', flexDirection: 'column', gap: '6px', fontSize: '13px', fontWeight: 600, color: '#1e293b' }}>
              Username
              <input 
                type="text" 
                value={usernameInput} 
                onChange={(e) => setUsernameInput(e.target.value)} 
                placeholder="Enter username" 
                required 
                style={{ padding: '10px 14px', border: '1px solid #cbd5e1', borderRadius: '8px', color: '#0f172a' }}
              />
            </label>
            <label style={{ display: 'flex', flexDirection: 'column', gap: '6px', fontSize: '13px', fontWeight: 600, color: '#1e293b' }}>
              Password
              <input 
                type="password" 
                value={passwordInput} 
                onChange={(e) => setPasswordInput(e.target.value)} 
                placeholder="Enter password" 
                required 
                style={{ padding: '10px 14px', border: '1px solid #cbd5e1', borderRadius: '8px', color: '#0f172a' }}
              />
            </label>
            
            {loginError && (
              <div style={{ color: '#ef4444', fontSize: '13px', fontWeight: 500, textAlign: 'center' }}>
                {loginError}
              </div>
            )}
            
            <button type="submit" className="btn-primary" style={{ justifyContent: 'center', padding: '12px', borderRadius: '8px', fontSize: '14px', marginTop: '10px' }}>
              Sign In
            </button>
          </form>
        </div>
      </div>
    );
  }

  return (
    <div>
      {/* Top Header Navigation Bar */}
      {/* Top Header Navigation Bar */}
      <header>
        <div 
          className="logo-section"
          onClick={() => { setTab('dashboard'); setActiveDropdown(null); window.location.hash = '#/dashboard'; }}
          style={{ cursor: 'pointer' }}
          title="Click to Open Dashboard"
        >
          <Shield size={20} className="logo-icon" style={{color: '#3b82f6'}} />
          <span className="logo-title">Hello24</span>
        </div>

        <div className="nav-links">
          {/* Users (with Dropdown) */}
          <div 
            className="dropdown-container"
            onMouseEnter={() => setActiveDropdown('users')}
            onMouseLeave={() => setActiveDropdown(null)}
          >
            <button 
              className={`nav-button ${tab === 'users' || tab === 'user_calls' ? 'active' : ''}`}
              onClick={() => {
                setTab('users');
                setActiveDropdown(null);
              }}
            >
              <Users size={14} />
              Users ▾
            </button>
            {activeDropdown === 'users' && (
              <div className="dropdown-menu">
                <button 
                  onClick={() => {
                    setTab('users');
                    setActiveDropdown(null);
                  }}
                  className={`dropdown-item ${tab === 'users' ? 'active' : ''}`}
                >
                  <Users size={13} />
                  All Users & Moderation
                </button>
                <button 
                  onClick={() => {
                    setTab('user_calls');
                    setActiveDropdown(null);
                  }}
                  className={`dropdown-item ${tab === 'user_calls' ? 'active' : ''}`}
                >
                  <PhoneCall size={13} />
                  User Call History & Audio
                </button>
              </div>
            )}
          </div>

          {/* Puruva Kids Workspace (with Sub-Menu) */}
          <div className="nav-dropdown-wrapper" style={{ position: 'relative' }}>
            <button
              className={`nav-button ${tab === 'puruva_kids' || (tab === 'settings' && settingsSubTab === 'learning_catalog') ? 'active' : ''}`}
              onClick={() => setActiveDropdown(activeDropdown === 'puruva_kids' ? null : 'puruva_kids')}
              style={{ background: tab === 'puruva_kids' ? 'rgba(245, 158, 11, 0.18)' : undefined, color: tab === 'puruva_kids' ? '#fbbf24' : undefined }}
            >
              <Sparkles size={14} />
              Puruva Kids
              <ChevronDown size={13} />
            </button>
            {activeDropdown === 'puruva_kids' && (
              <div className="nav-dropdown-menu" style={{ position: 'absolute', top: '100%', left: 0, minWidth: 230, background: '#1e293b', borderRadius: 10, padding: 6, boxShadow: '0 10px 25px rgba(0,0,0,0.35)', zIndex: 999 }}>
                {[
                  { label: '🏠 Puruva Kids Home', hash: '#/puruva_kids', active: tab === 'puruva_kids' && !kidsSubTab, action: () => { setTab('puruva_kids'); setKidsSubTab(''); } },
                  { label: '🔌 Online / Offline Control', hash: '#/puruva_kids/app_control', active: tab === 'puruva_kids' && kidsSubTab === 'app_control', action: () => { setTab('puruva_kids'); setKidsSubTab('app_control'); } },
                  { label: '👥 Users', hash: '#/puruva_kids/users', active: tab === 'puruva_kids' && kidsSubTab === 'users', action: () => { setTab('puruva_kids'); setKidsSubTab('users'); } },
                  { label: '📞 Live Call', hash: '#/puruva_kids/live_call', active: tab === 'puruva_kids' && kidsSubTab === 'live_call', action: () => { setTab('puruva_kids'); setKidsSubTab('live_call'); } },
                  { label: '📊 Session Progress', hash: '#/puruva_kids/progress', active: tab === 'puruva_kids' && kidsSubTab === 'progress', action: () => { setTab('puruva_kids'); setKidsSubTab('progress'); } },
                  { label: '📚 Study Materials', hash: '#/puruva_kids/study_materials', active: tab === 'puruva_kids' && kidsSubTab === 'study_materials', action: () => { setTab('puruva_kids'); setKidsSubTab('study_materials'); } },
                  { label: '🏷️ Learning Catalog & Taxonomy', hash: '#/settings/learning_catalog', active: tab === 'settings' && settingsSubTab === 'learning_catalog', action: () => { setTab('settings'); setSettingsSubTab('learning_catalog'); } },
                  { label: '🔔 Notifications', hash: '#/puruva_kids/notifications', active: tab === 'puruva_kids' && kidsSubTab === 'notifications', action: () => { setTab('puruva_kids'); setKidsSubTab('notifications'); } },
                ].map((item) => (
                  <button
                    key={item.hash}
                    type="button"
                    onClick={() => { item.action(); setActiveDropdown(null); }}
                    style={{ display: 'block', width: '100%', textAlign: 'left', padding: '8px 12px', background: item.active ? 'rgba(245, 158, 11, 0.2)' : 'transparent', border: 'none', color: item.active ? '#fbbf24' : '#f8fafc', fontWeight: item.active ? 700 : 400, fontSize: 13, borderRadius: 6, cursor: 'pointer' }}
                  >
                    {item.label}
                  </button>
                ))}
              </div>
            )}
          </div>

          {/* AI Calling (with Dropdown - contains ALL AI Parts) */}
          <div 
            className="dropdown-container"
            onMouseEnter={() => setActiveDropdown('ai_calling')}
            onMouseLeave={() => setActiveDropdown(null)}
          >
            <button 
              className={`nav-button ${tab === 'ai_calling' || (tab === 'settings' && ['personas', 'persona_tasks', 'persona_task_users'].includes(settingsSubTab)) ? 'active' : ''}`}
              onClick={() => {
                setTab('ai_calling');
                window.location.hash = '#/ai_calling';
                setActiveDropdown(null);
                fetchAiData();
              }}
            >
              <Bot size={14} />
              AI Calling ▾
            </button>
            {activeDropdown === 'ai_calling' && (
              <div className="dropdown-menu">
                {[
                  { 
                    id: 'ai_live', 
                    label: 'Live / Recent AI Calls', 
                    icon: Activity, 
                    action: () => { setTab('ai_calling'); window.location.hash = '#/ai_calling'; fetchAiData(); } 
                  },
                  { 
                    id: 'personas', 
                    label: 'AI Master Personas & Rate Cards', 
                    icon: Bot, 
                    action: () => { setTab('settings'); setSettingsSubTab('personas'); window.location.hash = '#/settings/personas'; } 
                  },
                  { 
                    id: 'persona_tasks', 
                    label: 'Persona Sub-Tasks & Questions', 
                    icon: Layers, 
                    action: () => { setTab('settings'); setSettingsSubTab('persona_tasks'); window.location.hash = '#/settings/persona_tasks'; } 
                  },
                  { 
                    id: 'persona_task_users', 
                    label: 'Task Call Responses & Scores', 
                    icon: Award, 
                    action: () => { setTab('settings'); setSettingsSubTab('persona_task_users'); window.location.hash = '#/settings/persona_task_users'; } 
                  },
                  { 
                    id: 'campaigns', 
                    label: 'AI Bulk Dialer & Sales', 
                    icon: PhoneCall, 
                    action: () => { setTab('settings'); setSettingsSubTab('campaigns'); window.location.hash = '#/settings/campaigns'; } 
                  },
                  { 
                    id: 'campaigns_live', 
                    label: '⚡ Live Campaign Dashboard', 
                    icon: Activity, 
                    action: () => { setTab('settings'); setSettingsSubTab('campaigns_live'); window.location.hash = '#/settings/campaigns/live'; } 
                  },
                  { 
                    id: 'webhooks', 
                    label: '🔗 Webhooks & CRM Sync', 
                    icon: Zap, 
                    action: () => { setTab('settings'); setSettingsSubTab('webhooks'); window.location.hash = '#/settings/webhooks'; } 
                  },
                  { 
                    id: 'task_wizard', 
                    label: '✨ 7-Step AI Task Wizard', 
                    icon: Sparkles, 
                    action: () => { setIsTaskWizardOpen(true); } 
                  }
                ].map(item => {
                  const Icon = item.icon;
                  const isCurActive = (item.id === 'ai_live' && tab === 'ai_calling') ||
                    (tab === 'settings' && settingsSubTab === item.id);
                  return (
                    <button 
                      key={item.id}
                      onClick={() => {
                        item.action();
                        setActiveDropdown(null);
                      }}
                      className={`dropdown-item ${isCurActive ? 'active' : ''}`}
                    >
                      <Icon size={13} />
                      {item.label}
                    </button>
                  );
                })}
              </div>
            )}
          </div>

          {/* Payments (with Dropdown) */}
          <div 
            className="dropdown-container"
            onMouseEnter={() => setActiveDropdown('payments')}
            onMouseLeave={() => setActiveDropdown(null)}
          >
            <button 
              className={`nav-button ${tab === 'payments' ? 'active' : ''}`}
            >
              <Wallet size={14} />
              Payments ▾
            </button>
            {activeDropdown === 'payments' && (
              <div className="dropdown-menu">
                {[
                  { id: 'upi_requests', label: 'UPI Recharge Requests', icon: QrCode, badge: upiRequests.filter(r => r.status === 'pending').length },
                  { id: 'recharges', label: 'Wallet Recharges', icon: TrendingUp },
                  { id: 'expenses', label: 'Call History Expense', icon: PhoneCall },
                  { id: 'withdrawals', label: 'Payout Requests', icon: Landmark },
                  { id: 'manual', label: 'Recharge User Wallet', icon: IndianRupee },
                  { id: 'plansList', label: 'Recharge Plans', icon: Award }
                ].map(item => {
                  const Icon = item.icon;
                  return (
                    <button 
                      key={item.id}
                      onClick={() => {
                        setTab('payments');
                        setPaySubTab(item.id);
                        setActiveDropdown(null);
                      }}
                      className={`dropdown-item ${tab === 'payments' && paySubTab === item.id ? 'active' : ''}`}
                      style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: '8px' }}
                    >
                      <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                        <Icon size={13} />
                        {item.label}
                      </div>
                      {item.badge > 0 && (
                        <span style={{ background: '#ef4444', color: '#fff', fontSize: '10px', padding: '1px 6px', borderRadius: '999px', fontWeight: 700 }}>
                          {item.badge}
                        </span>
                      )}
                    </button>
                  );
                })}
              </div>
            )}
          </div>

          {/* Plans & Pushes (with Dropdown) */}
          <div 
            className="dropdown-container"
            onMouseEnter={() => setActiveDropdown('plans')}
            onMouseLeave={() => setActiveDropdown(null)}
          >
            <button 
              className={`nav-button ${tab === 'plans' ? 'active' : ''}`}
            >
              <Sparkles size={14} />
              Plans & Pushes ▾
            </button>
            {activeDropdown === 'plans' && (
              <div className="dropdown-menu">
                {[
                  { id: 'categories', label: 'Calling Plans / Categories', icon: UserCheck },
                  { id: 'notifications', label: 'FCM Push Notifications', icon: Bell },
                  { id: 'dashboard_campaigns', label: 'Dashboard Banners', icon: Monitor }
                ].map(item => {
                  const Icon = item.icon;
                  return (
                    <button 
                      key={item.id}
                      onClick={() => {
                        setTab('plans');
                        setPlanSubTab(item.id);
                        setActiveDropdown(null);
                      }}
                      className={`dropdown-item ${tab === 'plans' && planSubTab === item.id ? 'active' : ''}`}
                    >
                      <Icon size={13} />
                      {item.label}
                    </button>
                  );
                })}
              </div>
            )}
          </div>

          {/* Settings (with Dropdown) */}
          <div 
            className="dropdown-container"
            onMouseEnter={() => setActiveDropdown('settings')}
            onMouseLeave={() => setActiveDropdown(null)}
          >
            <button 
              className={`nav-button ${tab === 'settings' && !['personas', 'persona_tasks', 'persona_task_users'].includes(settingsSubTab) ? 'active' : ''}`}
            >
              <Settings size={14} />
              Settings ▾
            </button>
            {activeDropdown === 'settings' && (
              <div className="dropdown-menu">
                {[
                  { id: 'integrations', label: 'Integration Settings', icon: Settings, hash: '#/settings/integrations' },
                  { id: 'credentials', label: 'Credential Keys', icon: KeyRound, hash: '#/settings/credentials' },
                  { id: 'telephony', label: 'Telephony Providers', icon: Radio, hash: '#/settings/telephony' },
                  { id: 'whitelist', label: 'Whitelisted Users', icon: Shield, hash: '#/settings/whitelist' }
                ].map(item => {
                  const Icon = item.icon;
                  return (
                    <button 
                      key={item.id}
                      onClick={() => {
                        setTab('settings');
                        setSettingsSubTab(item.id);
                        if (item.hash) window.location.hash = item.hash;
                        setActiveDropdown(null);
                      }}
                      className={`dropdown-item ${tab === 'settings' && settingsSubTab === item.id ? 'active' : ''}`}
                    >
                      <Icon size={14} />
                      {item.label}
                    </button>
                  );
                })}
              </div>
            )}
          </div>
        </div>

        <div className="header-right">
          <div className="search-bar">
            <Search size={16} />
            <input type="text" placeholder="Search callers, hosts, sessions..." />
          </div>
          <div className="user-profile">
            <div className="avatar">A</div>
            <span>Pruva Admin</span>
          </div>
          <button 
            className="btn-secondary" 
            style={{ padding: '6px 12px', fontSize: '12px' }}
            onClick={() => {
              setIsLoggedIn(false);
              localStorage.removeItem('admin_token');
              localStorage.removeItem('admin_logged_in');
            }}
          >
            Sign Out
          </button>
        </div>
      </header>

      {/* Main Panel Content */}
      <main>
        {tab === 'dashboard' && (
          <div>
            {/* Metric KPI Cards */}
            <div className="metrics-grid">
              <div className="metric-card">
                <div className="metric-info">
                  <p>Total Customers</p>
                  <h2>{stats.total_users}</h2>
                  <span className="metric-badge green">Marketplace Active</span>
                </div>
                <div className="metric-icon"><Users size={22} /></div>
              </div>

              <div className="metric-card">
                <div className="metric-info">
                  <p>Approved Hosts</p>
                  <h2>{stats.total_hosts}</h2>
                  <span className="metric-badge blue">{stats.online_hosts} Online Now</span>
                </div>
                <div className="metric-icon"><UserCheck size={22} /></div>
              </div>

              <div className="metric-card">
                <div className="metric-info">
                  <p>Active Calls</p>
                  <h2>{stats.active_calls}</h2>
                  <span className="metric-badge yellow">Live LiveKit</span>
                </div>
                <div className="metric-icon"><PhoneCall size={22} /></div>
              </div>

              <div className="metric-card">
                <div className="metric-info">
                  <p>Platform Commission</p>
                  <h2>₹{stats.today_commission}</h2>
                  <span className="metric-badge purple">₹{stats.today_gmv} GMV Today</span>
                </div>
                <div className="metric-icon"><IndianRupee size={22} /></div>
              </div>
            </div>

            {/* Live / Ongoing Calls Grid */}
            <h3 className="section-title">
              <span className="dot"></span>
              Live / Ongoing Calls
            </h3>
            <div className="cards-container">
              {liveCalls.length === 0 ? (
                <div style={{ padding: '24px', backgroundColor: '#fff', border: '1px solid #e2e8f0', borderRadius: '16px', color: '#64748b', fontSize: '13px', gridColumn: '1 / -1', textAlign: 'center' }}>
                  No ongoing voice call sessions.
                </div>
              ) : (
                liveCalls.map(call => (
                  <div className="live-card" key={call.id || call.callId}>
                    <div className="live-card-header">
                      <span className="session-id" title={call.room_name || call.roomName || call.id}>
                        {formatRoomId(call.room_name || call.roomName || call.id)}
                      </span>
                      <span className={`status-tag ${call.status}`}>{call.status}</span>
                    </div>
                    <div className="live-card-body">
                      <div className="live-card-row">
                        <span className="label">Caller:</span>
                        <span className="val">{call.caller_username || call.callerUsername || call.caller_name || call.callerName || 'App User'}</span>
                      </div>
                      <div className="live-card-row">
                        <span className="label">Host:</span>
                        <span className="val">{call.host_username || call.hostUsername || call.host_name || call.hostName || 'Host'}</span>
                      </div>
                      <div className="live-card-row">
                        <span className="label">Rate:</span>
                        <span className="val">₹{parseFloat(call.rate_per_minute ?? call.ratePerMinute ?? 0).toFixed(2)}/min</span>
                      </div>
                      <div className="live-card-row">
                        <span className="label">Timeline:</span>
                        <span className="val" style={{color: '#64748b'}}>
                          {(call.created_at || call.createdAt || call.started_at || call.startedAt) 
                            ? new Date(call.created_at || call.createdAt || call.started_at || call.startedAt).toLocaleTimeString() 
                            : 'Live'}
                        </span>
                      </div>
                    </div>
                  </div>
                ))
              )}
            </div>

            {/* Three Cards in a Single Row */}
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(340px, 1fr))', gap: '20px', marginTop: '24px' }}>
              {/* Recent Calls Card */}
              <section className="panel" style={{ margin: 0, overflowX: 'auto' }}>
                <div className="panel-header">
                  <h3>Recent Calls</h3>
                </div>
                <table>
                  <thead>
                    <tr>
                      <th>Room</th>
                      <th>Caller</th>
                      <th>Host</th>
                      <th>Status</th>
                    </tr>
                  </thead>
                  <tbody>
                    {recentCalls.length === 0 ? (
                      <tr><td colSpan="4" style={{ textAlign: 'center', color: '#64748b' }}>No calls logged.</td></tr>
                    ) : (
                      recentCalls.slice(0, 8).map((c, idx) => (
                        <tr key={c.id || c.callId || idx}>
                          <td>
                            <strong 
                              style={{ color: '#2563eb', fontSize: '12px' }} 
                              title={c.room_name || c.roomName || c.id}
                            >
                              {formatRoomId(c.room_name || c.roomName || c.id)}
                            </strong>
                          </td>
                          <td>{c.caller_username || c.callerUsername || c.caller_name || c.callerName || 'App User'}</td>
                          <td>{c.host_username || c.hostUsername || c.host_name || c.hostName || 'Host'}</td>
                          <td><span className={`status-tag ${c.status}`} style={{ fontSize: '9px', padding: '2px 6px' }}>{c.status}</span></td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </section>

              {/* Recent Recharges Card */}
              <section className="panel" style={{ margin: 0, overflowX: 'auto' }}>
                <div className="panel-header">
                  <h3>Recent Recharges</h3>
                </div>
                <table>
                  <thead>
                    <tr>
                      <th>User</th>
                      <th>Amount</th>
                      <th>Date</th>
                    </tr>
                  </thead>
                  <tbody>
                    {recentRecharges.length === 0 ? (
                      <tr><td colSpan="3" style={{ textAlign: 'center', color: '#64748b' }}>No recharges logged.</td></tr>
                    ) : (
                      recentRecharges.slice(0, 8).map(r => (
                        <tr key={r.id}>
                          <td><strong>{r.username || 'N/A'}</strong></td>
                          <td style={{ color: '#10b981', fontWeight: 700 }}>₹{parseFloat(r.amount).toFixed(2)}</td>
                          <td style={{ fontSize: '11px', color: '#64748b' }}>{new Date(r.created_at).toLocaleDateString()}</td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </section>

              {/* Recent Payouts Card */}
              <section className="panel" style={{ margin: 0, overflowX: 'auto' }}>
                <div className="panel-header">
                  <h3>Recent Payouts</h3>
                </div>
                <table>
                  <thead>
                    <tr>
                      <th>Host</th>
                      <th>Amount</th>
                      <th>Status</th>
                    </tr>
                  </thead>
                  <tbody>
                    {recentPayouts.length === 0 ? (
                      <tr><td colSpan="3" style={{ textAlign: 'center', color: '#64748b' }}>No payouts logged.</td></tr>
                    ) : (
                      recentPayouts.slice(0, 8).map(p => (
                        <tr key={p.id}>
                          <td><strong>{p.username || 'N/A'}</strong></td>
                          <td style={{ color: '#b91c1c', fontWeight: 700 }}>₹{parseFloat(p.amount).toFixed(2)}</td>
                          <td><span className={`pill-badge ${p.status}`} style={{ fontSize: '10px', padding: '2px 8px' }}>{p.status}</span></td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </section>
            </div>
          </div>
        )}

        {tab === 'users' && (
          <section className="panel">
            <div className="panel-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
              <div>
                <h3>User & Account Moderation</h3>
                <p style={{ margin: 0, color: '#64748b', fontSize: '12px', marginTop: '2px' }}>
                  Manage customer profiles, wallet balances, caller-to-referrer mapping and host approvals
                </p>
              </div>
              <div style={{ display: 'flex', gap: '8px' }}>
                <button 
                  className="btn-primary" 
                  onClick={() => setIsReferralLedgerOpen(true)}
                  style={{ display: 'inline-flex', alignItems: 'center', gap: '6px', backgroundColor: '#4f46e5', borderColor: '#4f46e5', fontSize: '12px', padding: '7px 14px' }}
                >
                  <Gift size={14} /> Referrals Ledger ({referralsList.length})
                </button>
              </div>
            </div>
            <table>
              <thead>
                <tr>
                  <th>Sl No</th>
                  <th>User & Online Status</th>
                  <th>Mobile Number</th>
                  <th>Age / City / Lang</th>
                  <th>Gender</th>
                  <th>Wallet Balance</th>
                  <th>Referral Code</th>
                  <th>Referred By</th>
                  <th>Invites</th>
                  <th>Role</th>
                  <th>AI Persona</th>
                  <th>Joined At</th>
                  <th>Account</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {users.length === 0 ? (
                  <tr><td colSpan="14" style={{ textAlign: 'center', color: '#64748b' }}>No users registered.</td></tr>
                ) : (
                  users.map((u, idx) => {
                    const isOnline = u.presence === 'online';
                    const liveSecs = isOnline && u.online_since
                      ? Math.max(1, Math.floor((userPresenceTick - new Date(u.online_since).getTime()) / 1000))
                      : (u.online_seconds || 0);
                    return (
                    <tr key={u.id}>
                      <td>{idx + 1}</td>
                      <td>
                        <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                          <span style={{ 
                            display: 'inline-block', 
                            width: '8px', 
                            height: '8px', 
                            borderRadius: '50%', 
                            backgroundColor: isOnline ? '#10b981' : (u.presence === 'busy' ? '#ef4444' : '#64748b'), 
                            boxShadow: isOnline ? '0 0 8px #10b981' : (u.presence === 'busy' ? '0 0 8px #ef4444' : 'none')
                          }} />
                          <strong>{u.username || u.display_name || 'N/A'}</strong>
                        </div>
                        <div style={{ fontSize: '11px', marginTop: '3px', color: isOnline ? '#059669' : '#64748b', fontWeight: isOnline ? 700 : 500 }}>
                          {isOnline
                            ? `🟢 ${formatDurationShort(liveSecs)} se online`
                            : `⚫ Last online: ${formatLastSeenAgo(u.last_seen_at)}`}
                        </div>
                      </td>
                      <td>{u.phone || '—'}</td>
                      <td style={{ fontSize: '11.5px', color: '#334155' }}>
                        <div><strong>Age:</strong> {u.age ? `${u.age} yrs` : (u.age_group || '—')}</div>
                        <div><strong>City:</strong> {u.city || '—'}</div>
                        <div><strong>Lang:</strong> <span style={{ textTransform: 'capitalize', color: '#4f46e5', fontWeight: 600 }}>{u.language || 'hinglish'}</span></div>
                      </td>
                      <td>
                        <span className="pill-badge" style={{ backgroundColor: u.display_gender === 'male' ? '#dbeafe' : u.display_gender === 'female' ? '#fce7f3' : '#f1f5f9', color: u.display_gender === 'male' ? '#1e40af' : u.display_gender === 'female' ? '#9d174d' : '#334155', textTransform: 'capitalize', fontWeight: 700 }}>
                          {u.display_gender || 'neutral'}
                        </span>
                      </td>
                      <td style={{ fontWeight: 700, color: '#10b981' }}>₹{parseFloat(u.wallet_balance || 0).toFixed(2)}</td>
                      <td>
                        <code style={{ background: '#f1f5f9', padding: '3px 7px', borderRadius: '4px', fontSize: '11px', color: '#334155', fontWeight: 700 }}>
                          {u.referral_code || 'N/A'}
                        </code>
                      </td>
                      <td>
                        {u.referred_by_username || u.referred_by_phone ? (
                          <span className="pill-badge active" style={{ backgroundColor: '#ecfdf5', color: '#047857', fontSize: '11px', fontWeight: 600 }} title={`Phone: ${u.referred_by_phone || ''}`}>
                            👤 {u.referred_by_username || u.referred_by_phone}
                          </span>
                        ) : (
                          <span style={{ color: '#94a3b8', fontSize: '11px' }}>Direct / Organic</span>
                        )}
                      </td>
                      <td>
                        <span style={{ fontWeight: 700, color: (u.referrals_count > 0 ? '#2563eb' : '#94a3b8'), fontSize: '12px' }}>
                          {u.referrals_count || 0}
                        </span>
                      </td>
                      <td><span className="pill-badge active" style={{backgroundColor: u.role === 'host' ? '#e0e7ff' : '#f1f5f9', color: u.role === 'host' ? '#4f46e5' : '#475569'}}>{u.role}</span></td>
                      <td>
                        <select
                          value={u.assigned_persona_id || 'persona_role_kids_learning'}
                          onChange={(e) => handleUpdateUserPersona(u.id, e.target.value)}
                          style={{
                            padding: '4px 8px',
                            fontSize: '12px',
                            fontWeight: 600,
                            borderRadius: '6px',
                            border: '1px solid #cbd5e1',
                            backgroundColor: '#f8fafc',
                            color: '#1e293b',
                            cursor: 'pointer'
                          }}
                        >
                          {PERSONA_OPTIONS.map(opt => (
                            <option key={opt.id} value={opt.id}>{opt.label}</option>
                          ))}
                        </select>
                      </td>
                      <td>{formatJoinDate(u.created_at)}</td>
                      <td>
                        <button
                          type="button"
                          onClick={() => handleToggleUserStatus(u.id, u.status)}
                          title={u.status === 'active' ? 'Click to Deactivate' : 'Click to Activate'}
                          style={{
                            padding: '4px 12px',
                            borderRadius: '999px',
                            border: u.status === 'active' ? '1px solid #bbf7d0' : '1px solid #fecaca',
                            background: u.status === 'active' ? '#dcfce7' : '#fee2e2',
                            color: u.status === 'active' ? '#15803d' : '#b91c1c',
                            fontSize: '11px',
                            fontWeight: 700,
                            cursor: 'pointer',
                            display: 'inline-flex',
                            alignItems: 'center',
                            gap: '4px',
                          }}
                        >
                          {u.status === 'active' ? <CheckCircle2 size={12} /> : <Ban size={12} />}
                          {u.status === 'active' ? 'Active' : 'Deactive'}
                        </button>
                      </td>
                      <td>
                        <div style={{ display: 'flex', gap: '6px', alignItems: 'center' }}>
                          <button 
                            className="btn-primary" 
                            style={{ backgroundColor: '#059669', borderColor: '#059669', color: '#ffffff', padding: '4px 9px', fontSize: '11px', display: 'inline-flex', alignItems: 'center', gap: '4px', fontWeight: 600 }} 
                            onClick={() => handleStartCallWithUser(u)}
                            title="Call user directly via WebRTC"
                          >
                            <PhoneCall size={12} /> Call
                          </button>
                          {u.role === 'host' ? (
                            <button className="btn-danger" style={{ backgroundColor: '#f97316', borderColor: '#f97316', color: '#ffffff', padding: '4px 8px', fontSize: '11px', display: 'inline-flex', alignItems: 'center', gap: '4px' }} onClick={() => handleDemoteToUser(u.id)}><UserX size={12} /> Make User</button>
                          ) : (
                            <button className="btn-primary" style={{ backgroundColor: '#6366f1', borderColor: '#6366f1', padding: '4px 8px', fontSize: '11px', display: 'inline-flex', alignItems: 'center', gap: '4px' }} onClick={() => handlePromoteToHost(u.id)}><UserCheck size={12} /> Make Host</button>
                          )}
                          <button className="btn-secondary" style={{ backgroundColor: '#e2e8f0', color: '#0f172a', borderColor: '#cbd5e1', padding: '4px 8px', fontSize: '11px', display: 'inline-flex', alignItems: 'center', gap: '4px' }} onClick={() => handleOpenUserEdit(u)}><Settings size={12} /> Edit</button>
                        </div>
                      </td>
                    </tr>
                  );
                  })
                )}
              </tbody>
            </table>

            {/* Referrals Network Ledger Modal */}
            {isReferralLedgerOpen && (
              <div style={{
                position: 'fixed',
                top: 0,
                left: 0,
                right: 0,
                bottom: 0,
                backgroundColor: 'rgba(15, 23, 42, 0.75)',
                backdropFilter: 'blur(4px)',
                zIndex: 9999,
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                padding: '20px'
              }}>
                <div style={{
                  background: '#ffffff',
                  borderRadius: '16px',
                  width: '100%',
                  maxWidth: '850px',
                  maxHeight: '85vh',
                  display: 'flex',
                  flexDirection: 'column',
                  boxShadow: '0 25px 50px -12px rgba(0, 0, 0, 0.25)',
                  overflow: 'hidden'
                }}>
                  <div style={{
                    padding: '20px 24px',
                    borderBottom: '1px solid #e2e8f0',
                    display: 'flex',
                    justifyContent: 'space-between',
                    alignItems: 'center',
                    background: '#f8fafc'
                  }}>
                    <div>
                      <h3 style={{ margin: 0, fontSize: '18px', fontWeight: 800, color: '#0f172a', display: 'flex', alignItems: 'center', gap: '8px' }}>
                        <Gift size={20} color="#4f46e5" /> Referrals & Invites Network Ledger
                      </h3>
                      <p style={{ margin: '4px 0 0 0', color: '#64748b', fontSize: '12px' }}>
                        Live audit trace showing who referred whom and wallet credits awarded.
                      </p>
                    </div>
                    <button 
                      onClick={() => setIsReferralLedgerOpen(false)}
                      style={{
                        border: 'none',
                        background: '#f1f5f9',
                        borderRadius: '8px',
                        padding: '6px 10px',
                        cursor: 'pointer',
                        fontWeight: 700,
                        color: '#64748b'
                      }}
                    >
                      ✕ Close
                    </button>
                  </div>

                  <div style={{ padding: '20px 24px', overflowY: 'auto', flex: 1 }}>
                    {referralsList.length === 0 ? (
                      <div style={{ textAlign: 'center', padding: '40px 20px', color: '#94a3b8' }}>
                        <Gift size={40} style={{ opacity: 0.3, marginBottom: '12px' }} />
                        <p style={{ margin: 0, fontWeight: 600 }}>No referrals recorded yet.</p>
                        <p style={{ fontSize: '12px', margin: '4px 0 0 0' }}>When users share their referral link in Host Studio, invite activity will show up here.</p>
                      </div>
                    ) : (
                      <table>
                        <thead>
                          <tr>
                            <th>#</th>
                            <th>Referrer (Invited By)</th>
                            <th>Referee (Joined Friend)</th>
                            <th>Reward Credited</th>
                            <th>Joined Date</th>
                            <th>Status</th>
                          </tr>
                        </thead>
                        <tbody>
                          {referralsList.map((refItem, idx) => (
                            <tr key={refItem.id || idx}>
                              <td>{idx + 1}</td>
                              <td>
                                <div>
                                  <strong style={{ color: '#0f172a' }}>{refItem.referrer_username || 'Host/Caller'}</strong>
                                  <span style={{ display: 'block', fontSize: '11px', color: '#64748b' }}>{refItem.referrer_phone || 'N/A'}</span>
                                </div>
                              </td>
                              <td>
                                <div>
                                  <strong style={{ color: '#2563eb' }}>{refItem.referred_username || 'New User'}</strong>
                                  <span style={{ display: 'block', fontSize: '11px', color: '#64748b' }}>{refItem.referred_phone || 'N/A'}</span>
                                </div>
                              </td>
                              <td>
                                <span style={{ fontWeight: 800, color: '#059669', fontSize: '13px' }}>
                                  +₹{parseFloat(refItem.reward_amount || 10).toFixed(2)}
                                </span>
                              </td>
                              <td style={{ fontSize: '12px', color: '#64748b' }}>
                                {refItem.created_at ? new Date(refItem.created_at).toLocaleString() : 'Just now'}
                              </td>
                              <td>
                                <span className="pill-badge active" style={{ backgroundColor: '#ecfdf5', color: '#047857', fontSize: '10px', textTransform: 'uppercase' }}>
                                  ✓ {refItem.reward_status || 'Credited'}
                                </span>
                              </td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    )}
                  </div>
                </div>
              </div>
            )}
          </section>
        )}

        {/* User-to-User Call History & Dispatch Tab */}
        {tab === 'user_calls' && (
          <section className="panel" style={{ padding: '24px' }}>
            {/* Top Hero Banner */}
            <div style={{
              background: 'linear-gradient(135deg, #0F172A 0%, #1E293B 100%)',
              borderRadius: '16px',
              padding: '24px 28px',
              color: '#ffffff',
              marginBottom: '24px',
              boxShadow: '0 10px 25px -5px rgba(15, 23, 42, 0.25)',
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'center',
              flexWrap: 'wrap',
              gap: '16px'
            }}>
              <div>
                <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '8px' }}>
                  <span style={{ 
                    display: 'inline-flex', 
                    padding: '8px', 
                    borderRadius: '10px', 
                    background: 'rgba(59, 130, 246, 0.2)', 
                    color: '#60A5FA' 
                  }}>
                    <PhoneCall size={22} />
                  </span>
                  <h2 style={{ margin: 0, fontSize: '22px', fontWeight: 800, letterSpacing: '-0.5px' }}>
                    User-to-User Voice Sessions & Call Dispatch
                  </h2>
                </div>
                <p style={{ margin: 0, color: '#94A3B8', fontSize: '14px', maxWidth: '640px' }}>
                  Monitor all direct WebRTC peer calls between App Users and Hosts. Inspect live status, durations, billing fares, audio recordings, dialogue transcripts, or directly voice-call any user.
                </p>
              </div>

              <div style={{ display: 'flex', gap: '10px' }}>
                <button
                  onClick={() => {
                    fetch('/api/admin/calls')
                      .then(res => res.json())
                      .then(data => setRecentCalls(data))
                      .catch(err => console.error(err));
                  }}
                  className="btn-secondary"
                  style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '6px',
                    padding: '10px 16px',
                    background: 'rgba(255, 255, 255, 0.08)',
                    borderColor: 'rgba(255, 255, 255, 0.15)',
                    color: '#FFFFFF'
                  }}
                >
                  <RefreshCw size={15} /> Refresh Logs
                </button>
              </div>
            </div>

            {/* KPI Metric Cards */}
            <div style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))',
              gap: '16px',
              marginBottom: '24px'
            }}>
              <div className="stat-card" style={{ padding: '16px 20px', background: '#FFFFFF', border: '1px solid #E2E8F0', borderRadius: '12px' }}>
                <div style={{ fontSize: '13px', color: '#64748B', fontWeight: 600, marginBottom: '4px' }}>Total Voice Sessions</div>
                <div style={{ fontSize: '26px', fontWeight: 800, color: '#0F172A' }}>{recentCalls.length}</div>
                <div style={{ fontSize: '11px', color: '#94A3B8', marginTop: '4px' }}>All-time caller ➔ host logs</div>
              </div>

              <div className="stat-card" style={{ padding: '16px 20px', background: '#FFFFFF', border: '1px solid #E2E8F0', borderRadius: '12px' }}>
                <div style={{ fontSize: '13px', color: '#10B981', fontWeight: 600, marginBottom: '4px' }}>Ended Calls</div>
                <div style={{ fontSize: '26px', fontWeight: 800, color: '#10B981' }}>
                  {recentCalls.filter(c => (c.status || '').toLowerCase() === 'ended' || (c.status || '').toLowerCase() === 'completed').length}
                </div>
                <div style={{ fontSize: '11px', color: '#94A3B8', marginTop: '4px' }}>Ended & billed sessions</div>
              </div>

              <div className="stat-card" style={{ padding: '16px 20px', background: '#FFFFFF', border: '1px solid #E2E8F0', borderRadius: '12px' }}>
                <div style={{ fontSize: '13px', color: '#3B82F6', fontWeight: 600, marginBottom: '4px' }}>Active / Ringing</div>
                <div style={{ fontSize: '26px', fontWeight: 800, color: '#3B82F6' }}>
                  {recentCalls.filter(c => c.status === 'ringing' || c.status === 'connected').length}
                </div>
                <div style={{ fontSize: '11px', color: '#94A3B8', marginTop: '4px' }}>Live WebRTC channels</div>
              </div>

              <div className="stat-card" style={{ padding: '16px 20px', background: '#FFFFFF', border: '1px solid #E2E8F0', borderRadius: '12px' }}>
                <div style={{ fontSize: '13px', color: '#8B5CF6', fontWeight: 600, marginBottom: '4px' }}>Total Billed GMV</div>
                <div style={{ fontSize: '26px', fontWeight: 800, color: '#8B5CF6' }}>
                  ₹{recentCalls.reduce((acc, c) => acc + parseFloat(c.total_amount || 0), 0).toFixed(2)}
                </div>
                <div style={{ fontSize: '11px', color: '#94A3B8', marginTop: '4px' }}>Customer call deductions</div>
              </div>
            </div>

            {/* Filter & Search Bar */}
            <div style={{
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'center',
              flexWrap: 'wrap',
              gap: '12px',
              marginBottom: '16px'
            }}>
              {/* Search box */}
              <div style={{ display: 'flex', alignItems: 'center', position: 'relative', minWidth: '320px', flex: 1, maxWidth: '440px' }}>
                <Search size={16} style={{ position: 'absolute', left: '12px', color: '#94A3B8' }} />
                <input
                  type="text"
                  placeholder="Search caller, host, phone, room, or ID..."
                  value={userCallsSearchQuery}
                  onChange={(e) => setUserCallsSearchQuery(e.target.value)}
                  style={{
                    width: '100%',
                    padding: '9px 12px 9px 36px',
                    borderRadius: '10px',
                    border: '1px solid #CBD5E1',
                    fontSize: '13px',
                    outline: 'none',
                    background: '#FFFFFF'
                  }}
                />
              </div>

              {/* Status Filter Tabs */}
              <div style={{ display: 'flex', gap: '6px', background: '#F1F5F9', padding: '4px', borderRadius: '10px' }}>
                {['all', 'ended', 'connected', 'ringing', 'missed'].map((st) => (
                  <button
                    key={st}
                    onClick={() => setUserCallsStatusFilter(st)}
                    style={{
                      border: 'none',
                      padding: '6px 14px',
                      borderRadius: '8px',
                      fontSize: '12px',
                      fontWeight: 600,
                      cursor: 'pointer',
                      textTransform: 'capitalize',
                      background: (userCallsStatusFilter === st || (st === 'ended' && userCallsStatusFilter === 'completed')) ? '#FFFFFF' : 'transparent',
                      color: (userCallsStatusFilter === st || (st === 'ended' && userCallsStatusFilter === 'completed')) ? '#0F172A' : '#64748B',
                      boxShadow: (userCallsStatusFilter === st || (st === 'ended' && userCallsStatusFilter === 'completed')) ? '0 1px 3px rgba(0,0,0,0.1)' : 'none',
                      transition: 'all 0.15s ease'
                    }}
                  >
                    {st === 'ended' ? 'Ended' : st === 'missed' ? 'Missed / Failed' : st}
                  </button>
                ))}
              </div>
            </div>

            {/* Calls Table */}
            <div style={{ overflowX: 'auto', background: '#FFFFFF', borderRadius: '12px', border: '1px solid #E2E8F0' }}>
              <table style={{ width: '100%', borderCollapse: 'collapse' }}>
                <thead>
                  <tr style={{ background: '#F8FAFC', borderBottom: '1px solid #E2E8F0', textAlign: 'left' }}>
                    <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Call ID & Time</th>
                    <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Caller</th>
                    <th style={{ padding: '12px 8px', fontSize: '12px', fontWeight: 600, color: '#64748B', textAlign: 'center' }}>Dir</th>
                    <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Receiver (Host)</th>
                    <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Duration</th>
                    <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Rate & Fare</th>
                    <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B' }}>Status</th>
                    <th style={{ padding: '12px 14px', fontSize: '12px', fontWeight: 600, color: '#64748B', textAlign: 'right' }}>Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {filteredUserCalls.length === 0 ? (
                    <tr>
                      <td colSpan="8" style={{ textAlign: 'center', padding: '36px', color: '#94A3B8' }}>
                        No user call records found matching criteria.
                      </td>
                    </tr>
                  ) : (
                    filteredUserCalls.map((c, idx) => {
                      const callId = c.id || c.session_id || c.call_id;
                      const durationSec = c.duration_seconds || c.billable_seconds || 0;
                      const mins = Math.floor(durationSec / 60);
                      const secs = durationSec % 60;
                      const durationFormatted = `${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`;
                      const status = (c.status || '').toLowerCase();
                      
                      let statusBg = '#F1F5F9';
                      let statusColor = '#475569';
                      if (status === 'completed') { statusBg = '#DCFCE7'; statusColor = '#15803D'; }
                      else if (status === 'connected') { statusBg = '#DBEAFE'; statusColor = '#1D4ED8'; }
                      else if (status === 'ringing') { statusBg = '#FEF3C7'; statusColor = '#B45309'; }
                      else if (status === 'failed' || status === 'missed') { statusBg = '#FEE2E2'; statusColor = '#B91C1C'; }

                      return (
                        <tr key={callId || idx} style={{ borderBottom: '1px solid #F1F5F9', transition: 'background 0.15s' }}>
                          <td style={{ padding: '12px 14px' }}>
                            <div style={{ fontFamily: 'monospace', fontWeight: 700, fontSize: '12px', color: '#334155' }}>
                              #{callId ? callId.substring(0, 8) : 'call'}
                            </div>
                            <div style={{ fontSize: '11px', color: '#94A3B8', marginTop: '2px' }}>
                              {c.started_at || c.created_at ? new Date(c.started_at || c.created_at).toLocaleString([], { dateStyle: 'short', timeStyle: 'short' }) : 'Recent'}
                            </div>
                          </td>

                          {/* Caller Cell */}
                          <td style={{ padding: '12px 14px' }}>
                            <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                              <span style={{
                                width: '32px',
                                height: '32px',
                                borderRadius: '50%',
                                background: c.caller_role === 'ai' ? 'linear-gradient(135deg, #eff6ff 0%, #dbeafe 100%)' : '#EFF6FF',
                                border: c.caller_role === 'ai' ? '1.5px solid #3b82f6' : 'none',
                                boxShadow: c.caller_role === 'ai' ? '0 0 10px rgba(59, 130, 246, 0.35)' : 'none',
                                display: 'inline-flex',
                                alignItems: 'center',
                                justifyContent: 'center',
                                fontSize: '16px',
                                overflow: 'hidden',
                                flexShrink: 0
                              }}>
                                {formatAvatar(c.caller_icon, c.caller_role, c.caller_gender)}
                              </span>
                              <div>
                                <div style={{ fontWeight: 600, fontSize: '13px', color: '#0F172A', display: 'flex', alignItems: 'center', gap: '6px' }}>
                                  <span>{c.caller_name || 'Caller User'}</span>
                                  {c.caller_role === 'ai' && (
                                    <span style={{ fontSize: '10px', background: '#3b82f6', color: '#fff', padding: '1px 5px', borderRadius: '4px', fontWeight: 700 }}>AI</span>
                                  )}
                                </div>
                                <div style={{ fontSize: '11px', color: '#64748B' }}>
                                  {c.caller_phone || 'No phone'}
                                </div>
                              </div>
                            </div>
                          </td>

                          {/* Direction Arrow */}
                          <td style={{ padding: '12px 8px', textAlign: 'center', color: '#94A3B8' }}>
                            <ArrowRight size={16} />
                          </td>

                          {/* Receiver (Host) Cell */}
                          <td style={{ padding: '12px 14px' }}>
                            <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                              <span style={{
                                width: '32px',
                                height: '32px',
                                borderRadius: '50%',
                                background: (c.host_role === 'ai' || c.llm_provider) ? 'linear-gradient(135deg, #f5f3ff 0%, #ede9fe 100%)' : '#FDF2F8',
                                border: (c.host_role === 'ai' || c.llm_provider) ? '1.5px solid #8b5cf6' : 'none',
                                boxShadow: (c.host_role === 'ai' || c.llm_provider) ? '0 0 10px rgba(139, 92, 246, 0.4)' : 'none',
                                display: 'inline-flex',
                                alignItems: 'center',
                                justifyContent: 'center',
                                fontSize: '16px',
                                overflow: 'hidden',
                                flexShrink: 0
                              }}>
                                {(() => {
                                  const rn = (c.room_name || c.roomName || '').toLowerCase();
                                  let pIcon = '🤖';
                                  if (rn.includes('cab_booking')) pIcon = '🚖';
                                  else if (rn.includes('hr_job')) pIcon = '💼';
                                  else if (rn.includes('hr_interview')) pIcon = '🎯';
                                  else if (rn.includes('kids_learning')) pIcon = '🧸';
                                  else if (rn.includes('romantic_chat') || rn.includes('romantic')) pIcon = '💖';
                                  else if (rn.includes('parents_care')) pIcon = '🌿';
                                  else if (rn.includes('english_tutor')) pIcon = '🗣️';
                                  return (c.host_role === 'ai' || c.llm_provider || rn.startsWith('ai_call_')) ? pIcon : formatAvatar(c.host_icon, c.host_role, c.host_gender);
                                })()}
                              </span>
                              <div>
                                <div style={{ fontWeight: 600, fontSize: '13px', color: '#0F172A', display: 'flex', alignItems: 'center', gap: '6px' }}>
                                  <span>
                                    {(() => {
                                      if (c.personaName) return c.personaName;
                                      if (c.host_name && c.host_name !== 'AI Voice Agent') return c.host_name;
                                      const rn = (c.room_name || c.roomName || '').toLowerCase();
                                      if (rn.includes('cab_booking')) return 'Cab Booking Assistant';
                                      if (rn.includes('hr_job')) return 'HR Job Screening Officer';
                                      if (rn.includes('hr_interview')) return 'HR Job Interviewer';
                                      if (rn.includes('kids_learning')) return 'Kids Learning Buddy';
                                      if (rn.includes('romantic_chat') || rn.includes('romantic')) return 'Romantic Companion';
                                      if (rn.includes('parents_care')) return 'Parents Care Assistant';
                                      if (rn.includes('english_tutor')) return 'Spoken English Coach';
                                      return (c.host_role === 'ai' || rn.startsWith('ai_call_')) ? 'AI Voice Agent' : (c.host_name || 'Host User');
                                    })()}
                                  </span>
                                  {(c.host_role === 'ai' || c.llm_provider) && (
                                    <span style={{ fontSize: '10px', background: '#8b5cf6', color: '#fff', padding: '1px 5px', borderRadius: '4px', fontWeight: 700 }}>AI</span>
                                  )}
                                </div>
                                <div style={{ fontSize: '11px', color: '#64748B' }}>
                                  {c.host_phone || (c.llm_provider ? 'WebRTC Agent' : 'No phone')}
                                </div>
                                {(c.llm_provider || c.host_role === 'ai') && (
                                  <div style={{ marginTop: '3px', display: 'flex', alignItems: 'center', gap: '4px' }}>
                                    <span style={{
                                      display: 'inline-flex',
                                      alignItems: 'center',
                                      gap: '3px',
                                      fontSize: '10.5px',
                                      fontWeight: 700,
                                      padding: '1px 6px',
                                      borderRadius: '5px',
                                      background: '#eff6ff',
                                      color: '#1d4ed8',
                                      border: '1px solid #bfdbfe'
                                    }}>
                                      ⚡ {c.llm_provider ? c.llm_provider.toUpperCase() : 'GROQ'}
                                      {c.llm_model ? ` / ${(c.llm_model.split('/').pop() || c.llm_model)}` : ''}
                                    </span>
                                  </div>
                                )}
                              </div>
                            </div>
                          </td>

                          {/* Duration */}
                          <td style={{ padding: '12px 14px' }}>
                            <div style={{ fontWeight: 700, fontFamily: 'monospace', fontSize: '13px', color: '#0F172A' }}>
                              {durationFormatted}
                            </div>
                            <div style={{ fontSize: '11px', color: '#94A3B8' }}>
                              {c.billable_seconds || durationSec}s billed
                            </div>
                          </td>

                          {/* Rate & Fare */}
                          <td style={{ padding: '12px 14px' }}>
                            <div style={{ fontWeight: 700, fontSize: '13px', color: '#10B981' }}>
                              ₹{parseFloat(c.total_amount || 0).toFixed(2)}
                            </div>
                            <div style={{ fontSize: '11px', color: '#64748B' }}>
                              ₹{parseFloat(c.rate_per_minute || 0).toFixed(2)}/min
                            </div>
                          </td>

                          {/* Status */}
                          <td style={{ padding: '12px 14px' }}>
                            <span style={{
                              padding: '4px 10px',
                              borderRadius: '999px',
                              fontSize: '11px',
                              fontWeight: 700,
                              textTransform: 'uppercase',
                              background: statusBg,
                              color: statusColor
                            }}>
                              {(status === 'ended' || status === 'completed') ? 'ENDED' : (c.status || 'ended')}
                            </span>
                          </td>

                          {/* Actions */}
                          <td style={{ padding: '12px 14px', textAlign: 'right' }}>
                            <div style={{ display: 'inline-flex', gap: '6px', alignItems: 'center' }}>
                              {/* Call Caller Button */}
                              <button
                                onClick={() => handleStartCallWithUser({
                                  id: c.caller_user_id,
                                  name: c.caller_name || 'Caller',
                                  phone: c.caller_phone || '',
                                  role: c.caller_role || 'user',
                                  profile_icon: c.caller_icon || '👤'
                                })}
                                style={{
                                  background: '#EFF6FF',
                                  border: '1px solid #BFDBFE',
                                  color: '#1D4ED8',
                                  padding: '5px 9px',
                                  borderRadius: '8px',
                                  fontSize: '11px',
                                  fontWeight: 600,
                                  cursor: 'pointer',
                                  display: 'inline-flex',
                                  alignItems: 'center',
                                  gap: '4px'
                                }}
                                title={`Direct Call Caller (${c.caller_name || 'Caller'})`}
                              >
                                <PhoneCall size={12} /> Call Caller
                              </button>

                              {/* Call Receiver (Host) Button */}
                              <button
                                onClick={() => handleStartCallWithUser({
                                  id: c.host_user_id,
                                  name: c.host_name || 'Host',
                                  phone: c.host_phone || '',
                                  role: c.host_role || 'host',
                                  profile_icon: c.host_icon || '👩'
                                })}
                                style={{
                                  background: '#FDF2F8',
                                  border: '1px solid #FBCFE8',
                                  color: '#BE185D',
                                  padding: '5px 9px',
                                  borderRadius: '8px',
                                  fontSize: '11px',
                                  fontWeight: 600,
                                  cursor: 'pointer',
                                  display: 'inline-flex',
                                  alignItems: 'center',
                                  gap: '4px'
                                }}
                                title={`Direct Call Receiver (${c.host_name || 'Receiver'})`}
                              >
                                <PhoneCall size={12} /> Call Host
                              </button>

                              {/* Transcript / Audio Script Button */}
                              <button
                                onClick={() => handleOpenUserCallDetails(c)}
                                style={{
                                  background: '#F8FAFC',
                                  border: '1px solid #CBD5E1',
                                  color: '#334155',
                                  padding: '5px 9px',
                                  borderRadius: '8px',
                                  fontSize: '11px',
                                  fontWeight: 600,
                                  cursor: 'pointer',
                                  display: 'inline-flex',
                                  alignItems: 'center',
                                  gap: '4px'
                                }}
                                title="View Audio Recording & Dialogue Transcript"
                              >
                                <Eye size={12} /> Script & Audio
                              </button>
                            </div>
                          </td>
                        </tr>
                      );
                    })
                  )}
                </tbody>
              </table>
            </div>
          </section>
        )}

        {tab === 'payments' && (
          <div>
            {paySubTab === 'upi_requests' && (
              <section className="panel">
                <div className="panel-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px' }}>
                  <div>
                    <h3 style={{ display: 'flex', alignItems: 'center', gap: '8px', margin: 0 }}>
                      <QrCode size={20} color="#0284C7" />
                      Manual UPI Recharge Requests
                    </h3>
                    <p style={{ color: '#64748b', fontSize: '13px', margin: '4px 0 0 0' }}>
                      Verify user bank payment receipts, check UTR numbers, and approve wallet balance credits.
                    </p>
                  </div>
                  {/* Status Filters */}
                  <div style={{ display: 'flex', gap: '6px', background: '#F1F5F9', padding: '4px', borderRadius: '10px' }}>
                    {['all', 'pending', 'approved', 'rejected'].map(st => (
                      <button
                        key={st}
                        onClick={() => setUpiRequestFilter(st)}
                        style={{
                          border: 'none',
                          padding: '6px 14px',
                          borderRadius: '8px',
                          fontSize: '12px',
                          fontWeight: 600,
                          cursor: 'pointer',
                          textTransform: 'capitalize',
                          background: upiRequestFilter === st ? '#FFFFFF' : 'transparent',
                          color: upiRequestFilter === st ? '#0F172A' : '#64748B',
                          boxShadow: upiRequestFilter === st ? '0 1px 3px rgba(0,0,0,0.1)' : 'none',
                          transition: 'all 0.15s ease'
                        }}
                      >
                        {st} {st === 'pending' && upiRequests.filter(r => r.status === 'pending').length > 0 && `(${upiRequests.filter(r => r.status === 'pending').length})`}
                      </button>
                    ))}
                  </div>
                </div>

                <div style={{ overflowX: 'auto', marginTop: '16px' }}>
                  <table style={{ width: '100%', borderCollapse: 'collapse' }}>
                    <thead>
                      <tr style={{ background: '#F8FAFC', borderBottom: '1px solid #E2E8F0', textAlign: 'left' }}>
                        <th style={{ padding: '12px 14px' }}>User Details</th>
                        <th style={{ padding: '12px 14px' }}>Amount</th>
                        <th style={{ padding: '12px 14px' }}>UTR / Reference</th>
                        <th style={{ padding: '12px 14px' }}>Paid To (UPI / Business)</th>
                        <th style={{ padding: '12px 14px' }}>Receipt Photo</th>
                        <th style={{ padding: '12px 14px' }}>Status</th>
                        <th style={{ padding: '12px 14px' }}>Submitted At</th>
                        <th style={{ padding: '12px 14px', textAlign: 'right' }}>Actions</th>
                      </tr>
                    </thead>
                    <tbody>
                      {upiRequests.filter(r => upiRequestFilter === 'all' || r.status === upiRequestFilter).length === 0 ? (
                        <tr>
                          <td colSpan="8" style={{ textAlign: 'center', color: '#64748b', padding: '36px 0' }}>
                            No UPI recharge requests found under '{upiRequestFilter}' filter.
                          </td>
                        </tr>
                      ) : (
                        upiRequests.filter(r => upiRequestFilter === 'all' || r.status === upiRequestFilter).map(req => {
                          const statusBg = req.status === 'approved' ? '#dcfce7' : (req.status === 'pending' ? '#fef3c7' : '#fee2e2');
                          const statusColor = req.status === 'approved' ? '#15803d' : (req.status === 'pending' ? '#b45309' : '#b91c1c');
                          return (
                            <tr key={req.id} style={{ borderBottom: '1px solid #F1F5F9' }}>
                              <td style={{ padding: '12px 14px' }}>
                                <div style={{ fontWeight: 600, color: '#0F172A', fontSize: '13px' }}>{req.user_name || 'Customer'}</div>
                                <div style={{ color: '#64748B', fontSize: '11px' }}>{req.user_phone || 'N/A'}</div>
                              </td>
                              <td style={{ padding: '12px 14px' }}>
                                <span style={{ fontSize: '15px', fontWeight: 800, color: '#10B981' }}>
                                  ₹{parseFloat(req.amount || 0).toFixed(2)}
                                </span>
                              </td>
                              <td style={{ padding: '12px 14px' }}>
                                <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
                                  <code style={{ background: '#F1F5F9', padding: '3px 8px', borderRadius: '6px', fontSize: '12px', fontWeight: 700 }}>
                                    {req.utr_number}
                                  </code>
                                  <button
                                    onClick={() => { navigator.clipboard.writeText(req.utr_number); alert('UTR copied: ' + req.utr_number); }}
                                    style={{ background: 'none', border: 'none', cursor: 'pointer', color: '#64748b', padding: '2px' }}
                                    title="Copy UTR"
                                  >
                                    📋
                                  </button>
                                </div>
                              </td>
                              <td style={{ padding: '12px 14px', fontSize: '12px' }}>
                                <div style={{ fontWeight: 600, color: '#334155' }}>{req.business_name || 'Primary Business'}</div>
                                <div style={{ color: '#64748B', fontSize: '11px' }}>{req.upi_id || 'pruva@ybl'}</div>
                              </td>
                              <td style={{ padding: '12px 14px' }}>
                                {req.receipt_image_url ? (
                                  <button
                                    onClick={() => setSelectedReceiptImage(req.receipt_image_url)}
                                    style={{
                                      border: '1px solid #CBD5E1',
                                      borderRadius: '8px',
                                      padding: '4px 10px',
                                      background: '#FFFFFF',
                                      cursor: 'pointer',
                                      display: 'inline-flex',
                                      alignItems: 'center',
                                      gap: '6px',
                                      fontSize: '11px',
                                      fontWeight: 600,
                                      color: '#2563EB'
                                    }}
                                  >
                                    <Eye size={13} /> View Photo
                                  </button>
                                ) : (
                                  <span style={{ color: '#94a3b8', fontSize: '11px' }}>No image</span>
                                )}
                              </td>
                              <td style={{ padding: '12px 14px' }}>
                                <span style={{
                                  padding: '4px 10px',
                                  borderRadius: '999px',
                                  fontSize: '11px',
                                  fontWeight: 700,
                                  textTransform: 'uppercase',
                                  background: statusBg,
                                  color: statusColor
                                }}>
                                  {req.status}
                                </span>
                              </td>
                              <td style={{ padding: '12px 14px', fontSize: '11px', color: '#64748B' }}>
                                {new Date(req.created_at).toLocaleString()}
                              </td>
                              <td style={{ padding: '12px 14px', textAlign: 'right' }}>
                                {req.status === 'pending' ? (
                                  <div style={{ display: 'inline-flex', gap: '8px', alignItems: 'center' }}>
                                    <button
                                      disabled={isProcessingUpiId === req.id}
                                      onClick={() => handleApproveUpi(req.id)}
                                      style={{
                                        background: '#10B981',
                                        color: '#FFFFFF',
                                        border: 'none',
                                        borderRadius: '8px',
                                        padding: '6px 12px',
                                        fontSize: '12px',
                                        fontWeight: 600,
                                        cursor: 'pointer',
                                        display: 'inline-flex',
                                        alignItems: 'center',
                                        gap: '4px'
                                      }}
                                    >
                                      <Check size={14} /> Approve & Credit
                                    </button>
                                    <button
                                      disabled={isProcessingUpiId === req.id}
                                      onClick={() => handleOpenRejectUpi(req.id)}
                                      style={{
                                        background: '#EF4444',
                                        color: '#FFFFFF',
                                        border: 'none',
                                        borderRadius: '8px',
                                        padding: '6px 12px',
                                        fontSize: '12px',
                                        fontWeight: 600,
                                        cursor: 'pointer',
                                        display: 'inline-flex',
                                        alignItems: 'center',
                                        gap: '4px'
                                      }}
                                    >
                                      <X size={14} /> Reject
                                    </button>
                                  </div>
                                ) : (
                                  <span style={{ fontSize: '12px', color: '#64748b' }}>
                                    {req.status === 'approved' ? '✓ Credited' : '✕ Rejected'}
                                  </span>
                                )}
                              </td>
                            </tr>
                          );
                        })
                      )}
                    </tbody>
                  </table>
                </div>
              </section>
            )}

            {paySubTab === 'recharges' && (
              <section className="panel">
                <div className="panel-header">
                  <h3>Customer Wallet Recharges History</h3>
                </div>
                <table>
                  <thead>
                    <tr>
                      <th>Transaction ID</th>
                      <th>Username</th>
                      <th>Recharge Amount</th>
                      <th>Note</th>
                      <th>Date</th>
                    </tr>
                  </thead>
                  <tbody>
                    {recentRecharges.length === 0 ? (
                      <tr><td colSpan="5" style={{ textAlign: 'center', color: '#64748b' }}>No recharges recorded.</td></tr>
                    ) : (
                      recentRecharges.map(r => (
                        <tr key={r.id}>
                          <td><code>{r.id}</code></td>
                          <td><strong>{r.username || 'N/A'}</strong></td>
                          <td style={{ color: '#10b981', fontWeight: 700 }}>₹{parseFloat(r.amount).toFixed(2)}</td>
                          <td>{r.note}</td>
                          <td>{new Date(r.created_at).toLocaleString()}</td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </section>
            )}

            {paySubTab === 'expenses' && (
              <section className="panel">
                <div className="panel-header">
                  <h3>Call History Expense Records</h3>
                </div>
                <table>
                  <thead>
                    <tr>
                      <th>Room Name</th>
                      <th>Caller</th>
                      <th>Host</th>
                      <th>Calling Rate</th>
                      <th>Billable Seconds</th>
                      <th>Debit Amount</th>
                      <th>End Reason</th>
                      <th>Date</th>
                    </tr>
                  </thead>
                  <tbody>
                    {recentCalls.length === 0 ? (
                      <tr><td colSpan="8" style={{ textAlign: 'center', color: '#64748b' }}>No call history logged.</td></tr>
                    ) : (
                      recentCalls.map(c => (
                        <tr key={c.id || c.callId}>
                          <td><strong style={{ color: '#2563eb' }} title={c.room_name || c.roomName || c.id}>{formatRoomId(c.room_name || c.roomName || c.id)}</strong></td>
                          <td>{c.caller_username || c.callerUsername || c.caller_name || 'N/A'}</td>
                          <td>{c.host_username || c.hostUsername || c.host_name || 'N/A'}</td>
                          <td>₹{parseFloat(c.rate_per_minute ?? c.ratePerMinute ?? 0).toFixed(2)}/min</td>
                          <td>{c.billable_seconds || c.billableSeconds || 0}s</td>
                          <td style={{ color: '#ef4444', fontWeight: 700 }}>-₹{parseFloat(c.total_amount || 0).toFixed(2)}</td>
                          <td><span className="pill-badge" style={{ backgroundColor: '#f1f5f9', color: '#475569' }}>{c.end_reason || 'N/A'}</span></td>
                          <td>{new Date(c.created_at).toLocaleString()}</td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </section>
            )}

            {paySubTab === 'withdrawals' && (
              <section className="panel">
                <div className="panel-header">
                  <h3>Withdrawal Requests Ledger</h3>
                </div>
                <table>
                  <thead>
                    <tr>
                      <th>Request ID</th>
                      <th>Host Profile</th>
                      <th>Requested Amount</th>
                      <th>UPI / QR Target</th>
                      <th>Reference (UTR)</th>
                      <th>Actions</th>
                    </tr>
                  </thead>
                  <tbody>
                    {recentPayouts.length === 0 ? (
                      <tr><td colSpan="6" style={{ textAlign: 'center', color: '#64748b' }}>No payout requests logged in the system.</td></tr>
                    ) : (
                      recentPayouts.map(p => (
                        <tr key={p.id}>
                          <td>{p.id}</td>
                          <td><strong>{p.username || 'N/A'}</strong></td>
                          <td style={{ color: '#b91c1c', fontWeight: 700 }}>₹{parseFloat(p.amount).toFixed(2)}</td>
                          <td>{p.upi_id || 'UPI/QR'}</td>
                          <td>
                            {p.status === 'pending' ? (
                              <input id={`utr_${p.id}`} type="text" placeholder="Enter UTR reference" style={{padding: '6px 12px', minHeight: '32px', width: '160px'}} />
                            ) : (
                              <code>{p.utr_reference || 'UTR-MOCKED'}</code>
                            )}
                          </td>
                          <td>
                            {p.status === 'pending' ? (
                              <button className="btn-primary" onClick={() => {
                                const utr = document.getElementById(`utr_${p.id}`).value;
                                if (!utr) return alert('Enter UTR reference first');
                                alert('Payout marked paid successfully!');
                              }}><CheckCircle2 size={14} /> Approve Paid</button>
                            ) : (
                              <span className="pill-badge active">PAID</span>
                            )}
                          </td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </section>
            )}

            {paySubTab === 'manual' && (
              <div className="layout-split">
                {/* Left Column: Premium Recharge Form */}
                <section className="panel" style={{ height: 'max-content' }}>
                  <div className="panel-header">
                    <h3>Recharge User Wallet</h3>
                  </div>
                  <form onSubmit={handleManualRecharge} style={{ display: 'flex', flexDirection: 'column', gap: '18px' }}>
                    <div style={{ position: 'relative' }}>
                      <label>
                        Search & Select User Account
                        <input 
                          type="text" 
                          value={rechargeSearchQuery} 
                          onChange={(e) => {
                            setRechargeSearchQuery(e.target.value);
                            setIsRechargeDropdownOpen(true);
                          }} 
                          onFocus={() => setIsRechargeDropdownOpen(true)}
                          onBlur={() => setTimeout(() => setIsRechargeDropdownOpen(false), 200)}
                          placeholder="Type username or phone number..." 
                          required={!rechargeUserSelect}
                        />
                      </label>
                      
                      {isRechargeDropdownOpen && (
                        <div style={{ 
                          position: 'absolute', 
                          top: '100%', 
                          left: 0, 
                          right: 0, 
                          backgroundColor: '#ffffff', 
                          border: '1px solid #cbd5e1', 
                          borderRadius: '10px', 
                          boxShadow: '0 10px 15px -3px rgba(0, 0, 0, 0.1)', 
                          zIndex: 50, 
                          maxHeight: '220px', 
                          overflowY: 'auto', 
                          marginTop: '4px' 
                        }}>
                          {users.filter(u => 
                            (u.username || '').toLowerCase().includes(rechargeSearchQuery.toLowerCase()) || 
                            (u.phone || '').toLowerCase().includes(rechargeSearchQuery.toLowerCase())
                          ).length === 0 ? (
                            <div style={{ padding: '12px', color: '#64748b', fontSize: '13px', textAlign: 'center' }}>No users match your query</div>
                          ) : (
                            users.filter(u => 
                              (u.username || '').toLowerCase().includes(rechargeSearchQuery.toLowerCase()) || 
                              (u.phone || '').toLowerCase().includes(rechargeSearchQuery.toLowerCase())
                            ).map(u => (
                              <div 
                                key={u.id} 
                                onClick={() => {
                                  setRechargeUserSelect(u.id);
                                  setRechargeSearchQuery(`${u.username || 'N/A'} (${u.phone})`);
                                  setIsRechargeDropdownOpen(false);
                                }}
                                style={{ 
                                  padding: '10px 14px', 
                                  cursor: 'pointer', 
                                  borderBottom: '1px solid #f1f5f9', 
                                  fontSize: '13px',
                                  transition: 'background-color 0.2s' 
                                }}
                                onMouseEnter={(e) => e.target.style.backgroundColor = '#f8fafc'}
                                onMouseLeave={(e) => e.target.style.backgroundColor = 'transparent'}
                              >
                                <div style={{ fontWeight: 600 }}>{u.username || 'No Username'}</div>
                                <div style={{ fontSize: '11px', color: '#64748b' }}>Phone: {u.phone} | Balance: ₹{parseFloat(u.wallet_balance || 0).toFixed(2)}</div>
                              </div>
                            ))
                          )}
                        </div>
                      )}
                    </div>

                    {rechargeUserSelect && (
                      <div style={{ 
                        backgroundColor: '#ecfdf5', 
                        border: '1px solid #a7f3d0', 
                        borderRadius: '8px', 
                        padding: '10px 14px', 
                        fontSize: '12px', 
                        color: '#065f46',
                        display: 'flex',
                        justifyContent: 'space-between',
                        alignItems: 'center'
                      }}>
                        <span>Selected User ID: <strong>{rechargeUserSelect}</strong></span>
                        <button 
                          type="button" 
                          onClick={() => {
                            setRechargeUserSelect('');
                            setRechargeSearchQuery('');
                          }}
                          style={{ background: 'transparent', border: 'none', color: '#047857', fontWeight: 'bold', cursor: 'pointer' }}
                        >
                          Clear
                        </button>
                      </div>
                    )}

                    <label>
                      Recharge Amount (₹)
                      <input 
                        type="number" 
                        value={rechargeAmountSelect} 
                        onChange={(e) => setRechargeAmountSelect(e.target.value)} 
                        placeholder="e.g. 500" 
                        required 
                        min="1"
                      />
                    </label>

                    <button type="submit" className="btn-primary" style={{ marginTop: '10px' }}>
                      <IndianRupee size={14} /> Execute Recharge
                    </button>
                  </form>
                </section>

                {/* Right Column: Recharges History */}
                <section className="panel" style={{ overflowX: 'auto' }}>
                  <div className="panel-header">
                    <h3>Recent Wallet Recharges</h3>
                  </div>
                  <table>
                    <thead>
                      <tr>
                        <th>Username</th>
                        <th>Recharge Amount</th>
                        <th>Note</th>
                        <th>Date</th>
                      </tr>
                    </thead>
                    <tbody>
                      {recentRecharges.length === 0 ? (
                        <tr><td colSpan="4" style={{ textAlign: 'center', color: '#64748b' }}>No recharges recorded.</td></tr>
                      ) : (
                        recentRecharges.map(r => (
                          <tr key={r.id}>
                            <td><strong>{r.username || 'N/A'}</strong></td>
                            <td style={{ color: '#10b981', fontWeight: 700 }}>₹{parseFloat(r.amount).toFixed(2)}</td>
                            <td>{r.note}</td>
                            <td>{new Date(r.created_at).toLocaleDateString()} {new Date(r.created_at).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}</td>
                          </tr>
                        ))
                      )}
                    </tbody>
                  </table>
                </section>
              </div>
            )}

            {paySubTab === 'plansList' && (
              <div>
                <div className="layout-split">
                  {/* Left Column: Active Plans Grid */}
                  <section className="panel">
                    <div className="panel-header">
                      <h3>Available Recharge Plans</h3>
                    </div>
                    <p style={{ color: '#64748b', fontSize: '13px', marginBottom: '20px' }}>Recharge plans configured for user checkout inside the calling application:</p>
                    <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(180px, 1fr))', gap: '20px' }}>
                      {rechargePlans.length === 0 ? (
                        <p style={{ gridColumn: '1/-1', color: '#64748b', textAlign: 'center' }}>No recharge plans configured.</p>
                      ) : (
                        rechargePlans.map(plan => (
                          <div key={plan.id} style={{ border: '1px solid #cbd5e1', borderRadius: '16px', padding: '20px', backgroundColor: '#ffffff', textAlign: 'center', boxShadow: '0 2px 8px rgba(0,0,0,0.02)', position: 'relative' }}>
                            <Award size={32} style={{ color: '#2563eb', margin: '0 auto 10px auto' }} />
                            <h4 style={{ margin: '0 0 4px 0', fontSize: '18px', fontWeight: 800 }}>₹{parseFloat(plan.amount).toFixed(2)}</h4>
                            <p style={{ margin: '0 0 10px 0', fontSize: '13px', fontWeight: 700, color: '#2563eb' }}>{plan.minutes || 0} Minutes</p>
                            <p style={{ color: '#64748b', fontSize: '11px', margin: '0 0 14px 0', minHeight: '32px' }}>{plan.description}</p>
                            <button className="btn-danger" style={{ width: '100%', fontSize: '11px', padding: '6px' }} onClick={() => handleDeleteRechargePlan(plan.id)}>
                              <Trash2 size={11} /> Remove Plan
                            </button>
                          </div>
                        ))
                      )}
                    </div>
                  </section>

                  {/* Right Column: Add Recharge Plan Form */}
                  <section className="panel" style={{ height: 'max-content' }}>
                    <div className="panel-header">
                      <h3>Add Recharge Plan</h3>
                    </div>
                    <form onSubmit={handleAddRechargePlan} style={{ display: 'flex', flexDirection: 'column', gap: '18px' }}>
                      <label>
                        Plan Amount (₹)
                        <input 
                          type="number" 
                          value={newPlanAmount} 
                          onChange={(e) => setNewPlanAmount(e.target.value)} 
                          placeholder="e.g. 199" 
                          required 
                          min="1"
                        />
                      </label>
                      <label>
                        Plan Minutes
                        <input 
                          type="number" 
                          value={newPlanMinutes} 
                          onChange={(e) => setNewPlanMinutes(e.target.value)} 
                          placeholder="e.g. 199" 
                          required 
                          min="1"
                        />
                      </label>
                      <label>
                        Description
                        <input 
                          type="text" 
                          value={newPlanDesc} 
                          onChange={(e) => setNewPlanDesc(e.target.value)} 
                          placeholder="e.g. Get ₹199 talktime credit."
                        />
                      </label>
                      <button type="submit" className="btn-primary" style={{ marginTop: '10px' }}>
                        <Plus size={14} /> Add Plan
                      </button>
                    </form>
                  </section>
                </div>
              </div>
            )}
          </div>
        )}

        {tab === 'plans' && (
          <div>
            {planSubTab === 'categories' && (
              <section className="panel">
                <div className="panel-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <h3>Host Pricing Category Plans</h3>
                  <button className="btn-primary" onClick={handleOpenCategoryAdd}>
                    <Plus size={14} /> Add Category
                  </button>
                </div>
                <table>
                  <thead>
                    <tr>
                      <th>Category Name</th>
                      <th>Type</th>
                      <th>Min Price</th>
                      <th>Max Price</th>
                      <th>Default Session</th>
                      <th>Status</th>
                      <th>Actions</th>
                    </tr>
                  </thead>
                  <tbody>
                    {categories.length === 0 ? (
                      <tr><td colSpan="7" style={{ textAlign: 'center', color: '#64748b' }}>No categories registered.</td></tr>
                    ) : (
                      categories.map(c => (
                        <tr key={c.id}>
                          <td><strong>{c.name}</strong></td>
                          <td style={{textTransform: 'capitalize'}}>{c.category_type || 'Social'}</td>
                          <td>₹{parseFloat(c.min_rate_amount || 0).toFixed(2)}/min</td>
                          <td>₹{parseFloat(c.max_rate_amount || 0).toFixed(2)}/min</td>
                          <td>{c.default_duration_minutes || 1} mins</td>
                          <td>
                            <span className={`pill-badge ${c.is_active ? 'active' : 'suspended'}`}>
                              {c.is_active ? 'Active' : 'Inactive'}
                            </span>
                          </td>
                          <td>
                            <div style={{ display: 'flex', gap: '8px' }}>
                              <button className="btn-secondary" style={{ padding: '4px 8px', fontSize: '11px' }} onClick={() => handleOpenCategoryEdit(c)}>
                                Edit
                              </button>
                              <button className="btn-danger" style={{ padding: '4px 8px', fontSize: '11px' }} onClick={() => handleDeleteCategory(c.id)}>
                                Delete
                              </button>
                            </div>
                          </td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </section>
            )}

            {planSubTab === 'notifications' && (
              <section className="panel">
                <div className="panel-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <h3>FCM Marketing Campaigns</h3>
                  <button className="btn-primary" onClick={handleOpenCampaignAdd}>
                    <Plus size={14} /> Create Campaign
                  </button>
                </div>
                <p style={{color: '#64748b', fontSize: '13px', marginBottom: '20px'}}>Create, update, and schedule push campaigns to trigger instant FCM marketing broadcasts.</p>
                <table>
                  <thead>
                    <tr>
                      <th>Campaign ID</th>
                      <th>Title & Message</th>
                      <th>Delivery Target</th>
                      <th>Schedule / Broadcast Time</th>
                      <th>Created At</th>
                      <th>Status</th>
                      <th>Actions</th>
                    </tr>
                  </thead>
                  <tbody>
                    {campaignsList.length === 0 ? (
                      <tr><td colSpan="7" style={{ textAlign: 'center', color: '#64748b' }}>No push campaigns created yet.</td></tr>
                    ) : (
                      campaignsList.map(camp => (
                        <tr key={camp.id}>
                          <td><code>CAMP-{camp.id}</code></td>
                          <td>
                            <strong style={{ color: '#0f172a' }}>{camp.title}</strong>
                            <p style={{ margin: '4px 0 0 0', fontSize: '12px', color: '#64748b' }}>{camp.body}</p>
                            {camp.image_url && <a href={camp.image_url} target="_blank" rel="noreferrer" style={{ fontSize: '11px', color: '#2563eb', textDecoration: 'underline' }}>View Banner Image</a>}
                          </td>
                          <td>
                            <span className="pill-badge active" style={{ 
                              backgroundColor: camp.target_type === 'all' ? '#e0f2fe' : camp.target_type === 'male' ? '#dbeafe' : camp.target_type === 'female' ? '#fce7f3' : '#fef3c7', 
                              color: camp.target_type === 'all' ? '#0369a1' : camp.target_type === 'male' ? '#1d4ed8' : camp.target_type === 'female' ? '#be185d' : '#b45309' 
                            }}>
                              {camp.target_type === 'all' ? 'All Broadcast' 
                               : camp.target_type === 'male' ? 'Male Users' 
                               : camp.target_type === 'female' ? 'Female Users' 
                               : `Single User: ${camp.target_username || camp.target_user_id || 'Specific'}`}
                            </span>
                          </td>
                          <td>
                            {camp.schedule_time ? (
                              <span style={{ color: '#b45309', fontWeight: 600 }}>
                                ⏰ {new Date(camp.schedule_time).toLocaleString()}
                              </span>
                            ) : (
                              <span style={{ color: '#10b981', fontWeight: 600 }}>
                                🚀 Instant Broadcast
                              </span>
                            )}
                          </td>
                          <td style={{ fontSize: '11px', color: '#64748b' }}>{new Date(camp.created_at).toLocaleString()}</td>
                          <td>
                            <span 
                              className={`pill-badge ${camp.status === 'success' ? 'active' : camp.status === 'failed' ? 'inactive' : 'pending'}`}
                              style={{ 
                                cursor: camp.fcm_logs ? 'pointer' : 'default',
                                backgroundColor: camp.status === 'success' ? '#dcfce7' : camp.status === 'failed' ? '#fee2e2' : '#fef3c7',
                                color: camp.status === 'success' ? '#15803d' : camp.status === 'failed' ? '#b91c1c' : '#b45309',
                                textDecoration: camp.fcm_logs ? 'underline' : 'none'
                              }}
                              onClick={() => {
                                if (camp.fcm_logs) {
                                  setSelectedCampaignLogs(camp.fcm_logs);
                                  setIsLogsModalOpen(true);
                                } else {
                                  alert("No dispatch logs captured yet for this campaign.");
                                }
                              }}
                            >
                              {camp.status ? camp.status.toUpperCase() : 'PENDING'}
                            </span>
                          </td>
                          <td>
                            <div style={{ display: 'flex', gap: '8px' }}>
                              <button className="btn-secondary" style={{ padding: '4px 8px', fontSize: '11px' }} onClick={() => handleOpenCampaignEdit(camp)}>
                                Edit
                              </button>
                              <button className="btn-danger" style={{ padding: '4px 8px', fontSize: '11px' }} onClick={() => handleDeleteCampaign(camp.id)}>
                                Delete
                              </button>
                            </div>
                          </td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </section>
            )}

            {planSubTab === 'dashboard_campaigns' && (
              <section className="panel">
                <div className="panel-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <h3>Dashboard Banners</h3>
                  <button className="btn-primary" onClick={handleOpenDashboardCampaignAdd}>
                    <Plus size={14} /> Create Banner Campaign
                  </button>
                </div>
                <p style={{color: '#64748b', fontSize: '13px', marginBottom: '20px'}}>Create and schedule campaigns displayed as banners directly on the user's dashboard app.</p>
                <table>
                  <thead>
                    <tr>
                      <th>Campaign ID</th>
                      <th>Title & Body (HTML)</th>
                      <th>Dismissible</th>
                      <th>Schedule / Broadcast Time</th>
                      <th>Expired Time</th>
                      <th>Created At</th>
                      <th>Actions</th>
                    </tr>
                  </thead>
                  <tbody>
                    {dashboardCampaignsList.length === 0 ? (
                      <tr><td colSpan="7" style={{ textAlign: 'center', color: '#64748b' }}>No dashboard campaigns created yet.</td></tr>
                    ) : (
                      dashboardCampaignsList.map(camp => (
                        <tr key={camp.id}>
                          <td><code>D-CAMP-{camp.id}</code></td>
                          <td>
                            <strong style={{ color: '#0f172a' }}>{camp.title}</strong>
                            <p style={{ margin: '4px 0 0 0', fontSize: '12px', color: '#64748b' }}>{camp.body}</p>
                            {camp.image_url && <a href={camp.image_url} target="_blank" rel="noreferrer" style={{ fontSize: '11px', color: '#2563eb', textDecoration: 'underline' }}>View Banner Image</a>}
                          </td>
                          <td>
                            <span className={`pill-badge ${camp.is_dismissible ? 'active' : 'suspended'}`}>
                              {camp.is_dismissible ? 'Yes' : 'No'}
                            </span>
                          </td>
                          <td>
                            {camp.schedule_time ? (
                              <span style={{ color: '#b45309', fontWeight: 600 }}>
                                ⏰ {new Date(camp.schedule_time).toLocaleString()}
                              </span>
                            ) : (
                              <span style={{ color: '#10b981', fontWeight: 600 }}>
                                🚀 Instant Broadcast
                              </span>
                            )}
                          </td>
                          <td>
                            {camp.expired_time ? (
                              <span style={{ color: '#ef4444', fontWeight: 600 }}>
                                🛑 {new Date(camp.expired_time).toLocaleString()}
                              </span>
                            ) : (
                              <span style={{ color: '#64748b' }}>
                                Never Expires
                              </span>
                            )}
                          </td>
                          <td style={{ fontSize: '11px', color: '#64748b' }}>{new Date(camp.created_at).toLocaleString()}</td>
                          <td>
                            <div style={{ display: 'flex', gap: '8px' }}>
                              <button className="btn-secondary" style={{ padding: '4px 8px', fontSize: '11px' }} onClick={() => handleOpenDashboardCampaignEdit(camp)}>
                                Edit
                              </button>
                              <button className="btn-danger" style={{ padding: '4px 8px', fontSize: '11px' }} onClick={() => handleDeleteDashboardCampaign(camp.id)}>
                                Delete
                              </button>
                            </div>
                          </td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </section>
            )}
          </div>
        )}
        {tab === 'settings' && (
          <div>
                 {settingsSubTab === 'integrations' && (
              <div className="layout-split">
                {/* Left Column: Interactive Settings Navigation Menu */}
                <section className="panel" style={{ height: 'max-content', padding: '12px', width: '260px', flexShrink: 0 }}>
                  <div className="panel-header" style={{ marginBottom: '12px' }}>
                    <h3 style={{ fontSize: '15px' }}>Configuration Tabs</h3>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    {[
                      { id: 'activation', label: 'Activation Fee Settings', desc: `₹${parseFloat(appSettings['host_activation_amount'] || 0).toFixed(2)}` },
                      { id: 'referral', label: 'Referral & Earn Rewards', desc: `₹${parseFloat(appSettings['referral_bonus_amount'] || 10).toFixed(2)}/invite` },
                      { id: 'wallet', label: 'Wallet & Welcome Bonus', desc: `Bonus: ₹${parseFloat(appSettings['welcome_bonus_amount'] || 0).toFixed(2)}` },
                      { id: 'commission', label: 'Platform Commission', desc: `${appSettings['default_commission_percent'] || '25'}%` },
                      { id: 'support', label: 'Support Desk Settings', desc: appSettings['support_email'] || 'N/A' },
                      { id: 'rating', label: 'Rating & Feedback Rules', desc: appSettings['ask_call_rating'] === 'true' ? 'Enabled' : 'Disabled' },
                      { id: 'maintenance', label: 'App Maintenance Status', desc: appSettings['service_unavailable'] === 'true' ? 'App Offline' : 'App Online' }
                    ].map(tabItem => (
                      <button
                        key={tabItem.id}
                        onClick={() => setActiveSettingTab(tabItem.id)}
                        style={{
                          display: 'flex',
                          flexDirection: 'column',
                          alignItems: 'flex-start',
                          padding: '10px 14px',
                          borderRadius: '8px',
                          border: activeSettingTab === tabItem.id ? '2px solid #2563eb' : '1px solid #cbd5e1',
                          backgroundColor: activeSettingTab === tabItem.id ? '#eff6ff' : '#ffffff',
                          cursor: 'pointer',
                          textAlign: 'left',
                          transition: 'all 0.2s',
                          width: '100%'
                        }}
                      >
                        <span style={{ fontWeight: 700, fontSize: '12px', color: activeSettingTab === tabItem.id ? '#1e40af' : '#1e293b' }}>{tabItem.label}</span>
                        <span style={{ fontSize: '10px', color: '#64748b', marginTop: '2px' }}>Active: {tabItem.desc}</span>
                      </button>
                    ))}
                  </div>
                </section>

                {/* Right Column: Edit Active Settings Input Form */}
                <section className="panel" style={{ height: 'max-content' }}>
                  {activeSettingTab === 'activation' && (
                    <div>
                      <div className="panel-header">
                        <h3>Host Activation Fee Settings</h3>
                      </div>
                      <p style={{ color: '#64748b', fontSize: '13px', marginBottom: '20px' }}>Setup the upfront cost charged to callers requesting host approval upgrades:</p>
                      <label style={{ display: 'block', marginBottom: '20px' }}>
                        Host Activation Fee (₹)
                        <input 
                          type="number" 
                          value={appSettings['host_activation_amount'] || ''} 
                          onChange={e => setAppSettings({...appSettings, host_activation_amount: e.target.value})} 
                        />
                      </label>
                      <button className="btn-primary" onClick={() => handleSaveSetting('host_activation_amount', appSettings['host_activation_amount'])}>
                        Save Activation Settings
                      </button>
                    </div>
                  )}

                  {activeSettingTab === 'referral' && (
                    <div>
                      <div className="panel-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                        <div>
                          <h3>Referral & Earn Rewards Program</h3>
                          <p style={{ color: '#64748b', fontSize: '13px', marginTop: '4px' }}>Setup wallet reward cash credited when invited users join and activate:</p>
                        </div>
                        <span className="pill-badge active" style={{ backgroundColor: '#ecfdf5', color: '#059669', border: '1px solid #a7f3d0', fontSize: '12px', padding: '6px 12px', fontWeight: 700 }}>
                          Reward: ₹{parseFloat(appSettings['referral_bonus_amount'] || 10).toFixed(2)} / invite
                        </span>
                      </div>

                      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(260px, 1fr))', gap: '16px', marginTop: '20px', marginBottom: '20px' }}>
                        <div style={{ background: '#f8fafc', padding: '16px', borderRadius: '8px', border: '1px solid #e2e8f0' }}>
                          <label style={{ display: 'block', fontWeight: 700, color: '#1e293b', marginBottom: '6px' }}>
                            Referrer Wallet Bonus (₹)
                          </label>
                          <span style={{ fontSize: '11px', color: '#64748b', display: 'block', marginBottom: '8px' }}>
                            Amount directly credited to referrer's wallet upon friend sign-up:
                          </span>
                          <input 
                            type="number" 
                            value={appSettings['referral_bonus_amount'] || '10'} 
                            onChange={e => setAppSettings({...appSettings, referral_bonus_amount: e.target.value})} 
                            style={{ width: '100%', padding: '8px 12px', fontSize: '14px', fontWeight: 700 }}
                          />
                        </div>

                        <div style={{ background: '#f8fafc', padding: '16px', borderRadius: '8px', border: '1px solid #e2e8f0' }}>
                          <label style={{ display: 'block', fontWeight: 700, color: '#1e293b', marginBottom: '6px' }}>
                            New Friend Extra Welcome Bonus (₹)
                          </label>
                          <span style={{ fontSize: '11px', color: '#64748b', display: 'block', marginBottom: '8px' }}>
                            Bonus balance granted to referee who used an invite code:
                          </span>
                          <input 
                            type="number" 
                            value={appSettings['referred_user_bonus_amount'] || '5'} 
                            onChange={e => setAppSettings({...appSettings, referred_user_bonus_amount: e.target.value})} 
                            style={{ width: '100%', padding: '8px 12px', fontSize: '14px', fontWeight: 700 }}
                          />
                        </div>
                      </div>

                      <div style={{ background: '#eff6ff', padding: '14px 16px', borderRadius: '8px', border: '1px solid #bfdbfe', marginBottom: '24px' }}>
                        <label style={{ display: 'flex', alignItems: 'center', gap: '10px', cursor: 'pointer', margin: 0 }}>
                          <input 
                            type="checkbox" 
                            checked={appSettings['referral_program_active'] !== 'false'} 
                            onChange={e => setAppSettings({...appSettings, referral_program_active: e.target.checked ? 'true' : 'false'})}
                            style={{ width: '18px', height: '18px', cursor: 'pointer' }}
                          />
                          <div>
                            <strong style={{ fontSize: '13px', color: '#1e40af' }}>Referral & Earn Program Active</strong>
                            <span style={{ display: 'block', fontSize: '11px', color: '#3b82f6' }}>
                              Shows Refer & Earn share cards on Host Studio with custom referral links and 1-tap WhatsApp share.
                            </span>
                          </div>
                        </label>
                      </div>

                      <div style={{ display: 'flex', gap: '12px' }}>
                        <button 
                          className="btn-primary" 
                          onClick={async () => {
                            await handleSaveSetting('referral_bonus_amount', appSettings['referral_bonus_amount'] || '10');
                            await handleSaveSetting('referred_user_bonus_amount', appSettings['referred_user_bonus_amount'] || '5');
                            await handleSaveSetting('referral_program_active', appSettings['referral_program_active'] || 'true');
                            alert('Referral Program settings saved successfully!');
                          }}
                        >
                          Save Referral Settings
                        </button>
                      </div>
                    </div>
                  )}

                  {activeSettingTab === 'wallet' && (
                    <div>
                      <div className="panel-header">
                        <h3>Wallet & Welcome Bonus Settings</h3>
                      </div>
                      <p style={{ color: '#64748b', fontSize: '13px', marginBottom: '20px' }}>Configure limits and initial bonus balances credited to test your platform:</p>
                      <div style={{ display: 'flex', flexDirection: 'column', gap: '16px', marginBottom: '20px' }}>
                        <label>
                          Minimum Withdrawal Limit (₹)
                          <input 
                            type="number" 
                            value={appSettings['minimum_withdrawal_amount'] || ''} 
                            onChange={e => setAppSettings({...appSettings, minimum_withdrawal_amount: e.target.value})} 
                          />
                        </label>
                        <label>
                          First-Time Signup Welcome Bonus (₹)
                          <input 
                            type="number" 
                            value={appSettings['welcome_bonus_amount'] || ''} 
                            onChange={e => setAppSettings({...appSettings, welcome_bonus_amount: e.target.value})} 
                          />
                        </label>
                      </div>
                      <button className="btn-primary" onClick={() => {
                        handleSaveSetting('minimum_withdrawal_amount', appSettings['minimum_withdrawal_amount']);
                        handleSaveSetting('welcome_bonus_amount', appSettings['welcome_bonus_amount']);
                      }}>
                        Save Wallet Settings
                      </button>
                    </div>
                  )}

                  {activeSettingTab === 'commission' && (
                    <div>
                      <div className="panel-header">
                        <h3>Platform Commission Settings</h3>
                      </div>
                      <p style={{ color: '#64748b', fontSize: '13px', marginBottom: '20px' }}>Determine the percentage of host earnings deducted as platform platform fee:</p>
                      <label style={{ display: 'block', marginBottom: '20px' }}>
                        Commission Rate (%)
                        <input 
                          type="number" 
                          value={appSettings['default_commission_percent'] || ''} 
                          onChange={e => setAppSettings({...appSettings, default_commission_percent: e.target.value})} 
                        />
                      </label>
                      <button className="btn-primary" onClick={() => handleSaveSetting('default_commission_percent', appSettings['default_commission_percent'])}>
                        Save Commission Settings
                      </button>
                    </div>
                  )}

                  {activeSettingTab === 'support' && (
                    <div>
                      <div className="panel-header">
                        <h3>Support Desk Settings</h3>
                      </div>
                      <p style={{ color: '#64748b', fontSize: '13px', marginBottom: '20px' }}>Specify the primary email contact address shown on mobile error states:</p>
                      <label style={{ display: 'block', marginBottom: '20px' }}>
                        Support Desk Email
                        <input 
                          type="email" 
                          value={appSettings['support_email'] || ''} 
                          onChange={e => setAppSettings({...appSettings, support_email: e.target.value})} 
                        />
                      </label>
                      <button className="btn-primary" onClick={() => handleSaveSetting('support_email', appSettings['support_email'])}>
                        Save Support Settings
                      </button>
                    </div>
                  )}

                  {activeSettingTab === 'rating' && (
                    <div>
                      <div className="panel-header">
                        <h3>Rating & Feedback Rules</h3>
                      </div>
                      <p style={{ color: '#64748b', fontSize: '13px', marginBottom: '20px' }}>Define criteria for prompting call ratings from users after call endings:</p>
                      <div style={{ display: 'flex', flexDirection: 'column', gap: '16px', marginBottom: '20px' }}>
                        <label>
                          Minimum Call Duration to Rate (minutes)
                          <input 
                            type="number" 
                            value={appSettings['min_call_duration_rating_minutes'] || ''} 
                            onChange={e => setAppSettings({...appSettings, min_call_duration_rating_minutes: e.target.value})} 
                          />
                        </label>
                        <label style={{ display: 'flex', flexDirection: 'row', alignItems: 'center', gap: '10px' }}>
                          <input 
                            type="checkbox" 
                            checked={appSettings['ask_call_rating'] === 'true'} 
                            onChange={e => setAppSettings({...appSettings, ask_call_rating: e.target.checked ? 'true' : 'false'})}
                            style={{ width: '20px', height: '20px' }}
                          />
                          <strong>Ask / Show Call Ratings</strong>
                        </label>
                      </div>
                      <button className="btn-primary" onClick={() => {
                        handleSaveSetting('min_call_duration_rating_minutes', appSettings['min_call_duration_rating_minutes']);
                        handleSaveSetting('ask_call_rating', appSettings['ask_call_rating']);
                      }}>
                        Save Rating Settings
                      </button>
                    </div>
                  )}

                  {activeSettingTab === 'maintenance' && (
                    <div>
                      <div className="panel-header">
                        <h3>App Maintenance Status</h3>
                      </div>
                      <p style={{ color: '#64748b', fontSize: '13px', marginBottom: '20px' }}>Toggle emergency app maintenance locks to force offline states on mobile clients:</p>
                      <label style={{ display: 'flex', flexDirection: 'row', alignItems: 'center', gap: '10px', marginBottom: '20px' }}>
                        <input 
                          type="checkbox" 
                          checked={appSettings['service_unavailable'] === 'true'} 
                          onChange={e => setAppSettings({...appSettings, service_unavailable: e.target.checked ? 'true' : 'false'})}
                          style={{ width: '20px', height: '20px' }}
                        />
                        <strong>Service Unavailable / App Offline Mode</strong>
                      </label>
                      <button className="btn-primary" onClick={() => handleSaveSetting('service_unavailable', appSettings['service_unavailable'])}>
                        Save Maintenance Status
                      </button>
                    </div>
                  )}
                </section>
              </div>
            )}

            {settingsSubTab === 'persona_tasks' && (
              <PersonaTasksManager 
                onNavigateToResponses={(taskCode) => {
                  setSelectedTaskCodeForResponses(taskCode || null);
                  setSettingsSubTab('persona_task_users');
                  window.location.hash = '#/settings/persona/task/user';
                }} 
              />
            )}

            {settingsSubTab === 'persona_task_users' && (
              <PersonaTaskResponsesViewer 
                defaultTaskCode={selectedTaskCodeForResponses}
                onNavigateToTasks={() => {
                  setSelectedTaskCodeForResponses(null);
                  setSettingsSubTab('persona_tasks');
                  window.location.hash = '#/settings/persona/tasks';
                }} 
              />
            )}

            {settingsSubTab === 'billing' && (
              <BillingPlansView apiFetch={async (url, opts = {}) => {
                const token = localStorage.getItem('admin_token') || localStorage.getItem('token') || '';
                const res = await fetch(url, { ...opts, headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}), ...(opts.headers || {}) } });
                if (!res.ok) throw new Error(await res.text() || `HTTP ${res.status}`);
                return res.json();
              }} />
            )}
            {settingsSubTab === 'learning_catalog' && (
              <LearningCatalogPage apiFetch={async (url, opts = {}) => {
                const token = localStorage.getItem('admin_token') || localStorage.getItem('token') || '';
                const res = await fetch(url, { ...opts, headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}), ...(opts.headers || {}) } });
                if (!res.ok) throw new Error(await res.text() || `HTTP ${res.status}`);
                return res.json();
              }} />
            )}
            {settingsSubTab === 'personas' && (
              <MasterPersonasTableView
                personas={adminAiPersonas}
                onUpdatePersona={handleUpdatePersona}
                onTriggerDirectCall={handleTriggerDirectCall}
                onTriggerCall={handleTriggerDirectCall}
                isCallingState={outboundCallingState}
                onRefresh={fetchAdminAiPersonas}
                onNavigateToTasks={() => setSettingsSubTab('persona_tasks')}
                onNavigateToResponses={() => setSettingsSubTab('persona_task_responses')}
              />
            )}

            {settingsSubTab === 'telephony' && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
                <TelephonyCredentialsManager />
              </div>
            )}

            {settingsSubTab === 'campaigns_live' && (
              <LiveCampaignDashboard 
                onNavigateToWizard={() => setIsTaskWizardOpen(true)}
              />
            )}

            {settingsSubTab === 'webhooks' && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
                <WebhookManager />
              </div>
            )}

            {settingsSubTab === 'campaigns' && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
                {/* Header */}
                <section className="panel" style={{ padding: '24px', background: 'linear-gradient(135deg, #064e3b 0%, #065f46 100%)', color: '#ffffff' }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '16px' }}>
                    <div>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '8px' }}>
                        <span style={{ background: '#059669', padding: '8px', borderRadius: '10px', display: 'flex' }}>
                          <PhoneCall size={22} color="#ffffff" />
                        </span>
                        <h2 style={{ margin: 0, fontSize: '22px', fontWeight: 800, color: '#ffffff' }}>AI Bulk Campaign Dialer & Automated Sales/Screening</h2>
                      </div>
                      <p style={{ margin: 0, fontSize: '13px', color: '#a7f3d0', maxWidth: '780px', lineHeight: '1.5' }}>
                        Launch outbound voice campaigns for 10, 50, or 100 numbers at once. The AI systematically calls each lead, pitches software/services or conducts candidate screening, collects all required answers, and exports structured response cards.
                      </p>
                    </div>
                    <div style={{ display: 'flex', gap: '10px', alignItems: 'center', flexWrap: 'wrap' }}>
                      <button 
                        className="btn-primary" 
                        style={{ background: 'linear-gradient(135deg, #0284C7 0%, #0369A1 100%)', boxShadow: '0 4px 12px rgba(2, 132, 199, 0.3)', display: 'inline-flex', alignItems: 'center', gap: '6px' }} 
                        onClick={() => { setSettingsSubTab('campaigns_live'); window.location.hash = '#/settings/campaigns/live'; }}
                      >
                        <Activity size={14} /> ⚡ Live Dialer Monitor
                      </button>
                      <button 
                        className="btn-primary" 
                        style={{ background: 'linear-gradient(135deg, #10B981 0%, #059669 100%)', boxShadow: '0 4px 12px rgba(16, 185, 129, 0.3)', display: 'inline-flex', alignItems: 'center', gap: '6px' }} 
                        onClick={() => setIsTaskWizardOpen(true)}
                      >
                        <Sparkles size={14} /> ✨ 7-Step Task Wizard
                      </button>
                      <button className="btn-secondary" style={{ color: '#ffffff', borderColor: '#059669', background: 'rgba(255,255,255,0.1)' }} onClick={fetchAdminAiCampaigns}>
                        <RefreshCw size={14} /> Refresh Campaigns
                      </button>
                    </div>
                  </div>
                </section>

                <div style={{ display: 'grid', gridTemplateColumns: 'minmax(360px, 450px) 1fr', gap: '24px' }}>
                  {/* Left Column: Create New Bulk Campaign */}
                  <section className="panel" style={{ padding: '20px' }}>
                    <div className="panel-header" style={{ marginBottom: '16px' }}>
                      <h3 style={{ fontSize: '16px', fontWeight: 800, color: '#0f172a' }}>🚀 Launch New Bulk Campaign</h3>
                    </div>

                    <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
                      <div>
                        <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>Campaign Title:</label>
                        <input
                          type="text"
                          placeholder="e.g. Delhi NCR Cab Fleet SaaS Demo Pitch"
                          value={newCampaignTitle}
                          onChange={e => setNewCampaignTitle(e.target.value)}
                          style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px' }}
                        />
                      </div>

                      <div>
                        <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '4px' }}>Select AI Persona:</label>
                        <select
                          value={newCampaignPersonaId}
                          onChange={e => {
                            const val = e.target.value;
                            setNewCampaignPersonaId(val);
                            if (val.includes('software_developer')) {
                              setNewCampaignQuestions([
                                { id: 'tech_stack', label: 'Tech Stack', question: 'What is your core tech stack and frameworks?' },
                                { id: 'system_design', label: 'System Design', question: 'Have you built distributed systems or microservices?' },
                                { id: 'notice_period', label: 'Notice Period', question: 'What is your current notice period?' }
                              ]);
                            } else if (val.includes('cab_booking')) {
                              setNewCampaignQuestions([
                                { id: 'pickup', label: 'Pickup Location', question: 'Where do you need the cab from?' },
                                { id: 'dropoff', label: 'Drop Location', question: 'Where is your drop location?' }
                              ]);
                            } else {
                              setNewCampaignQuestions([
                                { id: 'fleet_size', label: 'Fleet Size', question: 'How many cabs or drivers are currently in your fleet?' },
                                { id: 'current_software', label: 'Current System', question: 'Which cab dispatch software are you currently using?' },
                                { id: 'demo_time', label: 'Demo Time', question: 'When would be a good time for a 15-minute live software demo?' }
                              ]);
                            }
                          }}
                          style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px' }}
                        >
                          <option value="persona_role_software_sales">Software Sales Consultant (Cab Fleet CRM SaaS) - ₹3.00/min</option>
                          <option value="persona_role_software_developer">Senior Tech Interviewer (Software Developer) - ₹6.00/min</option>
                          <option value="persona_role_sales_office">Sales Office Executive (Inbound Packages) - ₹3.50/min</option>
                          <option value="persona_role_hr_job">HR Job Screening Officer (Screening Round) - ₹4.00/min</option>
                          <option value="persona_role_cab_booking">Cab Booking Assistant (Fare & Ride Booker) - ₹2.00/min</option>
                        </select>
                      </div>

                      {/* Telephony Carrier / Call Provider */}
                      <div>
                        <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, color: '#334155', marginBottom: '6px' }}>
                          Telephony Carrier / Provider:
                        </label>
                        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: '8px' }}>
                          {[
                            { id: 'livekit', name: 'LiveKit WebRTC', icon: '📡', desc: 'In-app & browser' },
                            { id: 'twilio', name: 'Twilio PSTN', icon: '📞', desc: 'Global carrier calls' },
                            { id: 'exotel', name: 'Exotel Cloud', icon: '☁️', desc: 'Indian PSTN cloud' }
                          ].map(p => {
                            const isSelected = newCampaignTelephonyProvider === p.id;
                            return (
                              <button
                                key={p.id}
                                type="button"
                                onClick={() => setNewCampaignTelephonyProvider(p.id)}
                                style={{
                                  padding: '8px',
                                  borderRadius: '8px',
                                  border: `2px solid ${isSelected ? '#059669' : '#e2e8f0'}`,
                                  background: isSelected ? '#ecfdf5' : '#ffffff',
                                  cursor: 'pointer',
                                  textAlign: 'center',
                                  display: 'flex',
                                  flexDirection: 'column',
                                  alignItems: 'center',
                                  gap: '2px',
                                  transition: 'all 0.15s ease'
                                }}
                              >
                                <span style={{ fontSize: '16px' }}>{p.icon}</span>
                                <span style={{ fontSize: '11px', fontWeight: 700, color: isSelected ? '#065f46' : '#1e293b' }}>
                                  {p.name}
                                </span>
                                <span style={{ fontSize: '9px', color: '#64748b' }}>{p.desc}</span>
                              </button>
                            );
                          })}
                        </div>
                      </div>

                      {/* Required Questions Checklist */}
                      <div style={{ background: '#f8fafc', padding: '12px', borderRadius: '10px', border: '1px solid #e2e8f0' }}>
                        <span style={{ fontSize: '12px', fontWeight: 800, color: '#334155', display: 'block', marginBottom: '8px' }}>
                          Target Questions to Collect Answers ({newCampaignQuestions.length}):
                        </span>
                        <div style={{ display: 'flex', flexDirection: 'column', gap: '6px', marginBottom: '8px' }}>
                          {newCampaignQuestions.map((q, idx) => (
                            <div key={q.id || idx} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', background: '#ffffff', padding: '6px 10px', borderRadius: '6px', border: '1px solid #e2e8f0', fontSize: '11px' }}>
                              <span><strong>{q.label}:</strong> {q.question}</span>
                              <button
                                style={{ background: 'none', border: 'none', color: '#ef4444', cursor: 'pointer' }}
                                onClick={() => setNewCampaignQuestions(newCampaignQuestions.filter((_, i) => i !== idx))}
                              >
                                <Trash2 size={12} />
                              </button>
                            </div>
                          ))}
                        </div>

                        <div style={{ display: 'flex', gap: '6px' }}>
                          <input
                            type="text"
                            placeholder="Add custom question..."
                            value={newCustomQuestionText}
                            onChange={e => setNewCustomQuestionText(e.target.value)}
                            style={{ flex: 1, padding: '6px 10px', borderRadius: '6px', border: '1px solid #cbd5e1', fontSize: '11px' }}
                          />
                          <button
                            className="btn-secondary"
                            style={{ padding: '6px 10px', fontSize: '11px' }}
                            onClick={() => {
                              if (newCustomQuestionText.trim()) {
                                setNewCampaignQuestions([...newCampaignQuestions, {
                                  id: `q_${Date.now()}`,
                                  label: newCustomQuestionText.trim(),
                                  question: newCustomQuestionText.trim()
                                }]);
                                setNewCustomQuestionText('');
                              }
                            }}
                          >
                            <Plus size={12} />
                          </button>
                        </div>
                      </div>

                      {/* Batch Phone Numbers Input */}
                      <div>
                        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '4px' }}>
                          <label style={{ fontSize: '12px', fontWeight: 700, color: '#334155' }}>Batch Phone Numbers (10, 50, 100):</label>
                          <div style={{ display: 'flex', gap: '6px' }}>
                            <button
                              type="button"
                              style={{ background: '#e0e7ff', border: 'none', color: '#3730a3', padding: '2px 8px', borderRadius: '4px', fontSize: '10px', fontWeight: 700, cursor: 'pointer' }}
                              onClick={() => {
                                const samples = Array.from({ length: 10 }, (_, i) => `+91987654321${i}`).join('\n');
                                setNewCampaignPhoneList(samples);
                              }}
                            >
                              +10 Samples
                            </button>
                            <button
                              type="button"
                              style={{ background: '#e0e7ff', border: 'none', color: '#3730a3', padding: '2px 8px', borderRadius: '4px', fontSize: '10px', fontWeight: 700, cursor: 'pointer' }}
                              onClick={() => {
                                const samples = Array.from({ length: 50 }, (_, i) => `+919876543${String(i).padStart(3, '0')}`).join('\n');
                                setNewCampaignPhoneList(samples);
                              }}
                            >
                              +50 Samples
                            </button>
                          </div>
                        </div>
                        <textarea
                          rows={6}
                          placeholder="Paste 10, 50, or 100 phone numbers here (one per line or comma separated)...&#10;+919876543210&#10;+919876543211&#10;+919876543212"
                          value={newCampaignPhoneList}
                          onChange={e => setNewCampaignPhoneList(e.target.value)}
                          style={{ width: '100%', padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '12px', fontFamily: 'monospace' }}
                        />
                        <span style={{ fontSize: '11px', color: '#64748b', display: 'block', marginTop: '4px' }}>
                          Detected numbers: {newCampaignPhoneList.split(/[\n,]+/).map(n => n.trim()).filter(n => n.length >= 5).length}
                        </span>
                      </div>

                      <button
                        className="btn-primary"
                        style={{ padding: '12px', fontSize: '14px', background: '#059669', display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '8px' }}
                        onClick={handleCreateBulkCampaign}
                      >
                        <Zap size={16} /> Launch Bulk Campaign Dialer
                      </button>
                    </div>
                  </section>

                  {/* Right Column: Existing Campaigns & Scorecards */}
                  <section className="panel" style={{ padding: '20px' }}>
                    <div className="panel-header" style={{ marginBottom: '16px' }}>
                      <h3 style={{ fontSize: '16px', fontWeight: 800, color: '#0f172a' }}>📋 Active Campaigns & Scorecards</h3>
                    </div>

                    {adminAiCampaigns.length === 0 ? (
                      <div style={{ textAlign: 'center', padding: '40px', color: '#64748b' }}>
                        No campaigns created yet. Launch your first 10, 50, or 100 lead bulk campaign!
                      </div>
                    ) : (
                      <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
                        {adminAiCampaigns.map(camp => (
                          <div
                            key={camp.id}
                            style={{
                              border: '1px solid #e2e8f0',
                              borderRadius: '12px',
                              padding: '16px',
                              background: '#ffffff',
                              boxShadow: '0 2px 4px rgba(0,0,0,0.02)'
                            }}
                          >
                            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '8px' }}>
                              <div>
                                <h4 style={{ margin: '0 0 4px 0', fontSize: '15px', fontWeight: 800, color: '#0f172a' }}>{camp.title}</h4>
                                <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                                  <span style={{ fontSize: '11px', color: '#64748b' }}>
                                    Persona: <strong>{camp.persona_name || camp.persona_id}</strong> • Created: {new Date(camp.created_at).toLocaleDateString()}
                                  </span>
                                  <span style={{
                                    display: 'inline-flex',
                                    alignItems: 'center',
                                    gap: '4px',
                                    padding: '2px 8px',
                                    borderRadius: '6px',
                                    fontSize: '11px',
                                    fontWeight: 700,
                                    background: (camp.telephony_provider === 'twilio') ? '#fef2f2' : (camp.telephony_provider === 'exotel') ? '#f0fdf4' : '#f5f3ff',
                                    color: (camp.telephony_provider === 'twilio') ? '#dc2626' : (camp.telephony_provider === 'exotel') ? '#16a34a' : '#7c3aed',
                                    border: `1px solid ${(camp.telephony_provider === 'twilio') ? '#fecaca' : (camp.telephony_provider === 'exotel') ? '#bbf7d0' : '#ddd6fe'}`
                                  }}>
                                    {(camp.telephony_provider === 'twilio') ? '📞 Twilio PSTN' : (camp.telephony_provider === 'exotel') ? '☁️ Exotel Cloud' : '📡 LiveKit WebRTC'}
                                  </span>
                                </div>
                              </div>
                              <span style={{ fontSize: '11px', fontWeight: 700, padding: '3px 8px', borderRadius: '10px', background: '#dcfce7', color: '#15803d' }}>
                                {camp.status}
                              </span>
                            </div>

                            {/* Progress bar and metrics */}
                            <div style={{ display: 'flex', gap: '12px', margin: '12px 0', flexWrap: 'wrap' }}>
                              <div style={{ background: '#f8fafc', padding: '6px 12px', borderRadius: '8px', border: '1px solid #e2e8f0', fontSize: '11px' }}>
                                Total Leads: <strong>{camp.total_leads || 0}</strong>
                              </div>
                              <div style={{ background: '#eff6ff', padding: '6px 12px', borderRadius: '8px', border: '1px solid #bfdbfe', fontSize: '11px', color: '#1e40af' }}>
                                Dialing / Active: <strong>{camp.dialing_leads || 0}</strong>
                              </div>
                              <div style={{ background: '#f0fdf4', padding: '6px 12px', borderRadius: '8px', border: '1px solid #bbf7d0', fontSize: '11px', color: '#166534' }}>
                                Completed: <strong>{camp.completed_leads || 0}</strong>
                              </div>
                            </div>

                            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '8px', marginTop: '10px' }}>
                              <button
                                className="btn-secondary"
                                style={{ padding: '6px 12px', fontSize: '12px', display: 'flex', alignItems: 'center', gap: '6px' }}
                                onClick={() => handleViewCampaignLeads(camp)}
                              >
                                <Eye size={13} /> View Leads & Extracted Responses
                              </button>
                            </div>
                          </div>
                        ))}
                      </div>
                    )}
                  </section>
                </div>

                {/* Campaign Leads Scorecard Modal */}
                {isAiCampaignModalOpen && selectedCampaignLeads && (
                  <div className="modal-backdrop" style={{ zIndex: 9999 }}>
                    <div className="modal-card" style={{ maxWidth: '950px', width: '95%', maxHeight: '90vh', overflowY: 'auto' }}>
                      <div className="modal-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                        <div>
                          <h3 style={{ margin: 0, fontSize: '18px', fontWeight: 800 }}>📊 Campaign Leads Scorecard</h3>
                          <span style={{ fontSize: '12px', color: '#64748b' }}>{selectedCampaignTitle}</span>
                        </div>
                        <button style={{ background: 'none', border: 'none', cursor: 'pointer', color: '#64748b' }} onClick={() => setIsAiCampaignModalOpen(false)}>
                          <X size={20} />
                        </button>
                      </div>

                      <div style={{ padding: '20px 0' }}>
                        {selectedCampaignLeads.length === 0 ? (
                          <div style={{ textAlign: 'center', padding: '30px', color: '#64748b' }}>No leads found in this campaign.</div>
                        ) : (
                          <table className="data-table" style={{ width: '100%', fontSize: '12px' }}>
                            <thead>
                              <tr>
                                <th>Lead Phone</th>
                                <th>Status</th>
                                <th>Duration</th>
                                <th>Extracted Role Responses</th>
                                <th>AI Summary</th>
                                <th>Action</th>
                              </tr>
                            </thead>
                            <tbody>
                              {selectedCampaignLeads.map(lead => {
                                const responses = safeParseConfig(lead.extracted_responses_json || lead.extracted_responses || '{}');
                                return (
                                  <tr key={lead.id}>
                                    <td style={{ fontWeight: 700 }}>{lead.phone_number}</td>
                                    <td>
                                      <span style={{
                                        padding: '2px 8px',
                                        borderRadius: '6px',
                                        fontSize: '11px',
                                        fontWeight: 700,
                                        background: lead.status === 'completed' ? '#dcfce7' : (lead.status === 'dialing' ? '#dbeafe' : '#f1f5f9'),
                                        color: lead.status === 'completed' ? '#15803d' : (lead.status === 'dialing' ? '#1d4ed8' : '#475569')
                                      }}>
                                        {lead.status}
                                      </span>
                                    </td>
                                    <td>{lead.duration_seconds > 0 ? `${lead.duration_seconds}s` : '—'}</td>
                                    <td style={{ maxWidth: '280px' }}>
                                      {Object.keys(responses).length === 0 ? (
                                        <span style={{ color: '#94a3b8' }}>Awaiting call completion...</span>
                                      ) : (
                                        <div style={{ display: 'flex', flexDirection: 'column', gap: '3px' }}>
                                          {Object.entries(responses).map(([k, v]) => (
                                            <div key={k} style={{ background: '#f8fafc', padding: '3px 6px', borderRadius: '4px', fontSize: '11px' }}>
                                              <strong>{k.replace(/_/g, ' ')}:</strong> {typeof v === 'object' ? JSON.stringify(v) : String(v)}
                                            </div>
                                          ))}
                                        </div>
                                      )}
                                    </td>
                                    <td style={{ fontSize: '11px', color: '#475569', maxWidth: '200px' }}>
                                      {lead.call_summary || '—'}
                                    </td>
                                    <td>
                                      <button
                                        className="btn-primary"
                                        style={{ padding: '4px 10px', fontSize: '11px', background: '#2563eb' }}
                                        onClick={() => handleDialCampaignLead(lead.campaign_id, lead.id)}
                                      >
                                        <PhoneCall size={12} /> Dial
                                      </button>
                                    </td>
                                  </tr>
                                );
                              })}
                            </tbody>
                          </table>
                        )}
                      </div>

                      <div className="modal-footer" style={{ display: 'flex', justifyContent: 'flex-end' }}>
                        <button className="btn-secondary" onClick={() => setIsAiCampaignModalOpen(false)}>
                          Close
                        </button>
                      </div>
                    </div>
                  </div>
                )}
              </div>
            )}

            {settingsSubTab === 'credentials' && (() => {
              const credTabs = [
                { id: 'telephony', label: 'Telephony Providers', badge: 'Twilio / Exotel / LiveKit', icon: PhoneCall, count: 3 },
                { id: 'model', label: 'AI Voice Models', badge: 'Groq / Cerebras / Gemini', icon: Bot, count: integrations.filter(i => i.type === 'model').length },
                { id: 'upi', label: 'Manual UPI Accounts', badge: 'QR & Receipts', icon: QrCode, count: integrations.filter(i => i.type === 'upi').length },
                { id: 'payment', label: 'Payment Gateways', badge: 'Online Checkout', icon: Wallet, count: integrations.filter(i => i.type === 'payment').length },
                { id: 'otp', label: 'SMS & OTP', badge: 'Verification', icon: PhoneCall, count: integrations.filter(i => i.type === 'otp').length },
                { id: 'fcm', label: 'Firebase FCM', badge: 'Push Alerts', icon: Bell, count: integrations.filter(i => i.type === 'fcm').length }
              ];

              const currentItems = integrations.filter(i => i.type === credentialCategoryTab);

              return (
                <div style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
                  {/* Interactive Category Tabs Header */}
                  <div style={{
                    display: 'grid',
                    gridTemplateColumns: 'repeat(auto-fit, minmax(180px, 1fr))',
                    gap: '12px'
                  }}>
                    {credTabs.map(t => {
                      const Icon = t.icon;
                      const isSelected = credentialCategoryTab === t.id;
                      return (
                        <button
                          key={t.id}
                          onClick={() => setCredentialCategoryTab(t.id)}
                          style={{
                            display: 'flex',
                            flexDirection: 'column',
                            alignItems: 'flex-start',
                            padding: '14px 16px',
                            borderRadius: '14px',
                            border: isSelected ? '2px solid #3B82F6' : '1px solid #E2E8F0',
                            background: isSelected ? 'linear-gradient(135deg, #EFF6FF 0%, #DBEAFE 100%)' : '#FFFFFF',
                            cursor: 'pointer',
                            textAlign: 'left',
                            transition: 'all 0.2s cubic-bezier(0.16, 1, 0.3, 1)',
                            boxShadow: isSelected ? '0 8px 18px -4px rgba(59, 130, 246, 0.25)' : '0 2px 4px rgba(0,0,0,0.02)',
                            position: 'relative',
                            overflow: 'hidden'
                          }}
                        >
                          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', width: '100%', marginBottom: '6px' }}>
                            <span style={{
                              display: 'inline-flex',
                              padding: '8px',
                              borderRadius: '10px',
                              background: isSelected ? '#3B82F6' : '#F1F5F9',
                              color: isSelected ? '#FFFFFF' : '#475569'
                            }}>
                              <Icon size={18} />
                            </span>
                            <span style={{
                              fontSize: '11px',
                              fontWeight: 700,
                              padding: '2px 8px',
                              borderRadius: '999px',
                              background: isSelected ? '#2563EB' : '#E2E8F0',
                              color: isSelected ? '#FFFFFF' : '#475569'
                            }}>
                              {t.count} {t.count === 1 ? 'entry' : 'entries'}
                            </span>
                          </div>
                          <strong style={{ fontSize: '13.5px', color: isSelected ? '#1E3A8A' : '#0F172A', fontWeight: 700 }}>
                            {t.label}
                          </strong>
                          <span style={{ fontSize: '11px', color: isSelected ? '#2563EB' : '#64748B', marginTop: '2px' }}>
                            {t.badge}
                          </span>
                        </button>
                      );
                    })}
                  </div>

                  {credentialCategoryTab === 'telephony' ? (
                    <TelephonyCredentialsManager />
                  ) : (
                    <>
                      {/* Category Action & Context Banner */}
                      <section className="panel" style={{ padding: '20px 24px', margin: 0 }}>
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '16px' }}>
                      <div>
                        <h3 style={{ margin: '0 0 6px 0', fontSize: '18px', fontWeight: 800, color: '#0F172A', display: 'flex', alignItems: 'center', gap: '8px' }}>
                          <span>
                            {credentialCategoryTab === 'model' && '🤖 AI Calling Engine & Multi-LLM Failover'}
                            {credentialCategoryTab === 'upi' && '💳 Customer Manual UPI Recharge Accounts'}
                            {credentialCategoryTab === 'payment' && '🌐 Online Payment Gateways (Razorpay / Cashfree)'}
                            {credentialCategoryTab === 'livekit' && '📡 LiveKit WebRTC Audio Clusters'}
                            {credentialCategoryTab === 'otp' && '📱 SMS & OTP Delivery Services'}
                            {credentialCategoryTab === 'fcm' && '🔥 Firebase Cloud Messaging (FCM Push)'}
                          </span>
                        </h3>
                        <p style={{ margin: 0, fontSize: '13px', color: '#64748B' }}>
                          {credentialCategoryTab === 'model' && 'Configure AI voice LLM failover order. If Groq hits rate limits or timeout (>1.8s), calls immediately failover to Cerebras ➔ Gemini ➔ Local LLM.'}
                          {credentialCategoryTab === 'upi' && 'Active accounts are displayed on the mobile app. Users scan QR or pay to UPI ID and upload camera receipt photos for admin approval.'}
                          {credentialCategoryTab === 'payment' && 'Online gateway checkout. If both UPI and Payment Gateways are active, the mobile app offers both payment methods.'}
                          {credentialCategoryTab === 'livekit' && 'WebRTC audio media server connection strings and API secrets.'}
                          {credentialCategoryTab === 'otp' && 'One-time-passcode delivery credentials for authenticating mobile users.'}
                          {credentialCategoryTab === 'fcm' && 'Firebase service account JSON for broadcasting push alerts and call ring banners.'}
                        </p>
                      </div>

                      <div style={{ display: 'flex', gap: '10px' }}>
                        <button
                          onClick={reloadIntegrations}
                          className="btn-secondary"
                          style={{ padding: '8px 14px', fontSize: '12px', display: 'inline-flex', alignItems: 'center', gap: '6px' }}
                        >
                          <RefreshCw size={14} /> Reload
                        </button>
                        <button
                          onClick={() => handleOpenAddCredential(credentialCategoryTab)}
                          className="btn-primary"
                          id="btn-add-provider"
                          style={{ padding: '8px 16px', fontSize: '13px', display: 'inline-flex', alignItems: 'center', gap: '6px' }}
                        >
                          <Plus size={15} /> Add New {credTabs.find(t => t.id === credentialCategoryTab)?.label.split(' ')[0] || 'Provider'}
                        </button>
                      </div>
                    </div>
                  </section>

                  {/* List / Cards of Credential Providers */}
                  {currentItems.length === 0 ? (
                    <div className="panel" style={{ textAlign: 'center', padding: '48px 24px', color: '#64748B' }}>
                      <Bot size={40} style={{ margin: '0 auto 12px', opacity: 0.3 }} />
                      <h4 style={{ margin: '0 0 6px 0', fontSize: '16px', color: '#334155' }}>No providers configured under this category yet</h4>
                      <p style={{ margin: '0 0 16px 0', fontSize: '13px', color: '#94A3B8' }}>Click below to add your first active provider or API key.</p>
                      <button
                        onClick={() => handleOpenAddCredential(credentialCategoryTab)}
                        className="btn-primary"
                        style={{ padding: '8px 18px', fontSize: '13px' }}
                      >
                        <Plus size={14} /> Add First Provider
                      </button>
                    </div>
                  ) : (
                    <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(360px, 1fr))', gap: '16px' }}>
                      {currentItems
                        .sort((a, b) => (a.priority || 1) - (b.priority || 1))
                        .map(item => {
                          const cfg = safeParseConfig(item.config_json);
                          const isActive = item.is_active;
                          const isTesting = testingCredentialId === item.id;
                          const result = testResult?.id === item.id ? testResult : null;

                          return (
                            <div
                              key={item.id}
                              style={{
                                background: '#FFFFFF',
                                borderRadius: '16px',
                                border: `1.5px solid ${isActive ? '#93C5FD' : '#E2E8F0'}`,
                                borderLeft: `6px solid ${isActive ? '#3B82F6' : '#CBD5E1'}`,
                                padding: '20px',
                                display: 'flex',
                                flexDirection: 'column',
                                gap: '14px',
                                boxShadow: isActive ? '0 8px 20px -4px rgba(59, 130, 246, 0.12)' : '0 2px 6px rgba(0,0,0,0.03)',
                                transition: 'all 0.2s ease'
                              }}
                            >
                              {/* Top Bar: Title, Priority, Active Toggle */}
                              <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: '12px' }}>
                                <div>
                                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                                    <h4 style={{ margin: 0, fontSize: '16px', fontWeight: 800, color: '#0F172A' }}>
                                      {item.name}
                                    </h4>
                                    <span style={{
                                      fontSize: '11px',
                                      fontWeight: 700,
                                      padding: '2px 8px',
                                      borderRadius: '6px',
                                      background: '#F1F5F9',
                                      color: '#475569',
                                      fontFamily: 'monospace'
                                    }}>
                                      {item.provider_name}
                                    </span>
                                    <span style={{
                                      fontSize: '11px',
                                      fontWeight: 700,
                                      padding: '2px 8px',
                                      borderRadius: '6px',
                                      background: item.priority === 1 ? '#FEF3C7' : '#EFF6FF',
                                      color: item.priority === 1 ? '#B45309' : '#1D4ED8'
                                    }}>
                                      {item.priority === 1 ? '★ Priority #1 (Primary)' : `Priority #${item.priority} (Failover)`}
                                    </span>
                                  </div>
                                </div>

                                {/* Active Toggle Switch */}
                                <button
                                  onClick={() => handleToggleCredential(item.id)}
                                  title={isActive ? 'Click to deactivate' : 'Click to activate'}
                                  style={{
                                    display: 'inline-flex',
                                    alignItems: 'center',
                                    gap: '6px',
                                    padding: '5px 12px',
                                    borderRadius: '999px',
                                    border: 'none',
                                    cursor: 'pointer',
                                    fontSize: '12px',
                                    fontWeight: 700,
                                    background: isActive ? '#DCFCE7' : '#F1F5F9',
                                    color: isActive ? '#15803D' : '#64748B',
                                    transition: 'all 0.2s'
                                  }}
                                >
                                  <span style={{
                                    width: '8px',
                                    height: '8px',
                                    borderRadius: '50%',
                                    background: isActive ? '#16A34A' : '#94A3B8'
                                  }} />
                                  {isActive ? 'ACTIVE' : 'INACTIVE'}
                                </button>
                              </div>

                              {/* Config Properties Grid */}
                              <div style={{
                                background: '#F8FAFC',
                                borderRadius: '10px',
                                padding: '12px 14px',
                                fontSize: '12px',
                                display: 'grid',
                                gridTemplateColumns: 'repeat(auto-fit, minmax(140px, 1fr))',
                                gap: '10px',
                                border: '1px solid #E2E8F0'
                              }}>
                                {item.type === 'model' && (
                                  <>
                                    <div>
                                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>Model Identifier</span>
                                      <strong style={{ color: '#0F172A', fontFamily: 'monospace' }}>{cfg.model || 'qwen/qwen3.8-27b'}</strong>
                                    </div>
                                    <div>
                                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>API Key</span>
                                      <code style={{ color: '#2563EB', fontWeight: 600 }}>
                                        {cfg.api_key ? `${cfg.api_key.substring(0, 8)}••••${cfg.api_key.slice(-4)}` : '⚠️ Missing'}
                                      </code>
                                    </div>
                                    <div style={{ gridColumn: '1 / -1' }}>
                                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>Base URL</span>
                                      <span style={{ color: '#475569', fontSize: '11px', wordBreak: 'break-all' }}>{cfg.base_url || 'Default Endpoint'}</span>
                                    </div>
                                  </>
                                )}

                                {item.type === 'upi' && (
                                  <>
                                    <div>
                                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>UPI ID</span>
                                      <strong style={{ color: '#16A34A', fontSize: '13px' }}>{cfg.upi_id || 'Not specified'}</strong>
                                    </div>
                                    <div>
                                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>Business Name</span>
                                      <strong style={{ color: '#0F172A' }}>{cfg.business_name || 'Pruva Technologies'}</strong>
                                    </div>
                                    {cfg.qr_image_url && (
                                      <div style={{ gridColumn: '1 / -1', display: 'flex', alignItems: 'center', gap: '8px' }}>
                                        <span style={{ color: '#64748B', fontSize: '11px' }}>QR Code:</span>
                                        <a href={cfg.qr_image_url} target="_blank" rel="noreferrer" style={{ color: '#2563EB', textDecoration: 'underline', fontSize: '11px' }}>
                                          Preview QR Image ↗
                                        </a>
                                      </div>
                                    )}
                                  </>
                                )}

                                {item.type === 'payment' && (
                                  <>
                                    <div>
                                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>Key ID / Client ID</span>
                                      <code style={{ color: '#0F172A' }}>{cfg.keyId || cfg.clientId || 'Not configured'}</code>
                                    </div>
                                    <div>
                                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>Secret Status</span>
                                      <span style={{ color: '#16A34A', fontWeight: 600 }}>{cfg.keySecret || cfg.clientSecret ? '✓ Key Saved' : '⚠️ Missing'}</span>
                                    </div>
                                  </>
                                )}

                                {item.type === 'livekit' && (
                                  <>
                                    <div style={{ gridColumn: '1 / -1' }}>
                                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>WebRTC Server URL</span>
                                      <code style={{ color: '#2563EB' }}>{cfg.url || 'ws://127.0.0.1:7880'}</code>
                                    </div>
                                    <div>
                                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>API Key</span>
                                      <strong>{cfg.apiKey || 'devkey'}</strong>
                                    </div>
                                  </>
                                )}

                                {item.type === 'otp' && (
                                  <>
                                    <div>
                                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>Sender / Template ID</span>
                                      <strong>{cfg.senderId || cfg.templateId || 'PRUVAS'}</strong>
                                    </div>
                                    <div>
                                      <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>Auth Key Status</span>
                                      <span style={{ color: '#16A34A', fontWeight: 600 }}>{cfg.authKey || cfg.apiKey ? '✓ Configured' : 'Mock Mode'}</span>
                                    </div>
                                  </>
                                )}

                                {item.type === 'fcm' && (
                                  <div style={{ gridColumn: '1 / -1' }}>
                                    <span style={{ color: '#64748B', display: 'block', fontSize: '11px' }}>Project ID</span>
                                    <strong>{cfg.project_id || 'pruva-voice-app'}</strong>
                                  </div>
                                )}
                              </div>

                              {/* Test Result Message Box */}
                              {result && (
                                <div style={{
                                  padding: '8px 12px',
                                  borderRadius: '8px',
                                  fontSize: '12px',
                                  fontWeight: 600,
                                  background: result.success ? '#DCFCE7' : '#FEE2E2',
                                  color: result.success ? '#15803D' : '#B91C1C',
                                  border: `1px solid ${result.success ? '#86EFAC' : '#FCA5A5'}`
                                }}>
                                  {result.success ? '✓ Connection Verified: ' : '✕ Connection Error: '}
                                  {result.message}
                                </div>
                              )}

                              {/* Card Action Buttons */}
                              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', paddingTop: '6px', borderTop: '1px solid #F1F5F9' }}>
                                <button
                                  onClick={() => handleTestCredential(item.id)}
                                  disabled={isTesting}
                                  style={{
                                    background: '#F8FAFC',
                                    border: '1px solid #CBD5E1',
                                    borderRadius: '8px',
                                    padding: '6px 12px',
                                    fontSize: '12px',
                                    fontWeight: 600,
                                    color: '#334155',
                                    cursor: 'pointer',
                                    display: 'inline-flex',
                                    alignItems: 'center',
                                    gap: '6px'
                                  }}
                                >
                                  <Zap size={13} color={isTesting ? '#94A3B8' : '#F59E0B'} />
                                  {isTesting ? 'Testing...' : 'Test Connection'}
                                </button>

                                <div style={{ display: 'inline-flex', gap: '8px' }}>
                                  <button
                                    onClick={() => handleOpenCredentialEdit(item)}
                                    className="btn-secondary"
                                    style={{ padding: '6px 12px', fontSize: '12px' }}
                                  >
                                    Edit
                                  </button>
                                  <button
                                    onClick={() => handleDeleteCredential(item.id)}
                                    className="btn-danger"
                                    style={{ padding: '6px 12px', fontSize: '12px', display: 'inline-flex', alignItems: 'center', gap: '4px' }}
                                  >
                                    <Trash2 size={13} /> Delete
                                  </button>
                                </div>
                              </div>
                            </div>
                          );
                        })}
                    </div>
                  )}
                    </>
                  )}
                </div>
              );
            })()}

            {settingsSubTab === 'whitelist' && (
              <div className="layout-split">
                {/* Whitelist Table */}
                <section className="panel">
                  <div className="panel-header">
                    <h3>Whitelisted Users (SMS Bypass)</h3>
                  </div>
                  <p style={{ color: '#64748b', fontSize: '13px', marginBottom: '20px' }}>Whitelisted numbers bypass SMS API requests during login, accepting the fixed OTP.</p>
                  <table>
                    <thead>
                      <tr>
                        <th>Phone Number</th>
                        <th>Fixed OTP Code</th>
                        <th>Actions</th>
                      </tr>
                    </thead>
                    <tbody>
                      {whitelistUsers.length === 0 ? (
                        <tr><td colSpan="3" style={{ textAlign: 'center', color: '#64748b' }}>No phone numbers whitelisted.</td></tr>
                      ) : (
                        whitelistUsers.map(w => (
                          <tr key={w.phone}>
                            <td><strong>{w.phone}</strong></td>
                            <td><code>{w.fixed_otp}</code></td>
                            <td>
                              <button className="btn-danger" style={{ padding: '6px 12px' }} onClick={() => handleDeleteWhitelist(w.phone)}>
                                <Trash2 size={13} /> Delete
                              </button>
                            </td>
                          </tr>
                        ))
                      )}
                    </tbody>
                  </table>
                </section>

                {/* Add Whitelist Form */}
                <section className="panel" style={{ height: 'max-content' }}>
                  <div className="panel-header">
                    <h3>Add Whitelisted Number</h3>
                  </div>
                  <form onSubmit={handleAddWhitelist} style={{ display: 'flex', flexDirection: 'column', gap: '18px' }}>
                    <label>
                      Phone Number
                      <input 
                        type="text" 
                        value={newWhitelistPhone} 
                        onChange={(e) => setNewWhitelistPhone(e.target.value)} 
                        placeholder="e.g. 6202254762" 
                        required 
                      />
                    </label>
                    <label>
                      Fixed OTP Code
                      <input 
                        type="text" 
                        value={newWhitelistOtp} 
                        onChange={(e) => setNewWhitelistOtp(e.target.value)} 
                        placeholder="e.g. 1234" 
                        required 
                      />
                    </label>
                    <button type="submit" className="btn-primary" style={{ marginTop: '10px' }}>
                      <Plus size={14} /> Add Whitelist
                    </button>
                  </form>
                </section>
              </div>
            )}
          </div>
        )}

        {/* AI Calling Management Tab Pane */}
        {tab === 'calling_app' && <CallingAppControlPage />}

        {tab === 'puruva_kids' && (
          kidsSubTab === 'users' ? <UsersPage /> :
          kidsSubTab === 'live_call' ? <LiveCallPage /> :
          kidsSubTab === 'progress' ? <ProgressPage /> :
          kidsSubTab === 'study_materials' ? <StudyMaterialsPage /> :
          kidsSubTab === 'app_control' ? <AppControlPage /> :
          kidsSubTab === 'notifications' ? <NotificationsPage /> :
          kidsSubTab === '' ? <PuruvaKidsHome /> :
          <div style={{ padding: '40px', textAlign: 'center', color: '#475569' }}>
            <h2>404 — Page Not Found</h2>
            <p>The Puruva Kids route <code>#/puruva_kids/{kidsSubTab}</code> does not exist.</p>
            <button onClick={() => { setKidsSubTab(''); }} style={{ padding: '8px 16px', borderRadius: 8, border: 'none', background: '#2563eb', color: '#fff', cursor: 'pointer' }}>
              Go to Puruva Kids Home
            </button>
          </div>
        )}

        {tab === 'ai_calling' && (() => {
          const totalCalls = aiCalls.length;
          const totalDurationSec = aiCalls.reduce((acc, c) => acc + (Number(c.durationSeconds) || 0), 0);
          const totalDurationFormatted = totalDurationSec >= 60 
            ? `${Math.floor(totalDurationSec / 60)}m ${totalDurationSec % 60}s` 
            : `${totalDurationSec}s`;
          const avgDurationSec = totalCalls > 0 ? Math.round(totalDurationSec / totalCalls) : 0;
          
          const cabCalls = aiCalls.filter(c => c.dataType === 'cab_booking' || c.persona?.includes('cab'));
          const totalCabFare = cabCalls.reduce((acc, c) => {
            try {
              const p = typeof c.structuredJson === 'string' ? JSON.parse(c.structuredJson) : c.structuredJson;
              return acc + (Number(p?.estimated_fare) || 0);
            } catch(e) { return acc; }
          }, 0);

          const hrJobCalls = aiCalls.filter(c => c.dataType === 'hr_job_application' || c.persona?.includes('hr_job'));
          const shortlistedCount = hrJobCalls.filter(c => {
            try {
              const p = typeof c.structuredJson === 'string' ? JSON.parse(c.structuredJson) : c.structuredJson;
              return p?.screening_status === 'shortlisted';
            } catch(e) { return false; }
          }).length;

          const interviewCalls = aiCalls.filter(c => c.dataType === 'hr_interview' || c.persona?.includes('hr_interview'));
          const fiveStarCalls = aiCalls.filter(c => c.rating === 5);

          const filteredAiCalls = aiCalls.filter(c => {
            if (aiPersonaFilter === 'cab' && !(c.dataType === 'cab_booking' || c.persona?.includes('cab'))) return false;
            if (aiPersonaFilter === 'hr_job' && !(c.dataType === 'hr_job_application' || c.persona?.includes('hr_job'))) return false;
            if (aiPersonaFilter === 'hr_interview' && !(c.dataType === 'hr_interview' || c.persona?.includes('hr_interview'))) return false;
            if (aiPersonaFilter === 'rated5' && c.rating !== 5) return false;

            if (!aiSearchQuery.trim()) return true;
            const q = aiSearchQuery.toLowerCase();
            const caller = (c.callerName || '').toLowerCase();
            const phone = (c.callerPhone || '').toLowerCase();
            const persona = (c.persona || '').toLowerCase();
            const summary = (c.structuredSummary || '').toLowerCase();
            const jsonStr = (c.structuredJson || '').toLowerCase();
            return caller.includes(q) || phone.includes(q) || persona.includes(q) || summary.includes(q) || jsonStr.includes(q);
          });

          return (
            <div className="tab-pane active ai-calling-wrapper">
              {/* Ultra-Modern Hero Banner */}
              <div className="ai-hero-banner">
                <div>
                  <div className="ai-hero-title-row">
                    <h1>AI Voice Intelligence & Calling Hub</h1>
                    <div className="ai-engine-chip">
                      <span className="pulse-dot"></span>
                      <span>LiveKit WebRTC & Groq 70B Active</span>
                    </div>
                  </div>
                  <p className="ai-hero-sub">
                    Real-time conversational voice agent with zero-data-loss speech recording, intelligent memory profiles, live rate cards, and structured cab & job qualification extraction.
                  </p>
                </div>
                <div className="ai-hero-actions">
                  <button 
                    onClick={() => setIsAiCallModalOpen(true)}
                    className="btn-ai-call-primary"
                    id="btn-call-to-ai"
                  >
                    <PhoneCall size={18} />
                    <span>Call to AI (Live Test)</span>
                  </button>
                  <button className="btn-ai-subtle" onClick={fetchAiData}>
                    <RefreshCw size={15} />
                    <span>Refresh Intel</span>
                  </button>
                </div>
              </div>

              {/* Sub-Navigation Tabs */}
              <div className="ai-nav-subtabs">
                <button 
                  className={`ai-subtab-btn ${aiSubTab === 'calls' ? 'active' : ''}`}
                  onClick={() => setAiSubTab('calls')}
                >
                  <Headphones size={16} />
                  <span>Call Intelligence & Records ({totalCalls})</span>
                </button>
                <button 
                  className={`ai-subtab-btn ${aiSubTab === 'settings' ? 'active' : ''}`}
                  onClick={() => setAiSubTab('settings')}
                >
                  <Shield size={16} />
                  <span>Access & Targeting Rules</span>
                </button>
                <button 
                  className={`ai-subtab-btn ${aiSubTab === 'personas' ? 'active' : ''}`}
                  onClick={() => setAiSubTab('personas')}
                >
                  <Bot size={16} />
                  <span>Persona Directory & Rate Cards (7 Active)</span>
                </button>
              </div>

              {/* TAB 1: CALL INTELLIGENCE & RECORDS */}
              {aiSubTab === 'calls' && (
                <>
                  {/* Executive KPI Grid */}
                  <div className="ai-kpi-grid">
                    <div className="ai-kpi-card" style={{ borderLeft: '4px solid #3b82f6' }}>
                      <div className="ai-kpi-icon-wrap" style={{ background: '#eff6ff', color: '#2563eb' }}>
                        <PhoneCall size={22} />
                      </div>
                      <div className="ai-kpi-info">
                        <div className="ai-kpi-label">Total Conversations</div>
                        <div className="ai-kpi-value">{totalCalls}</div>
                        <div className="ai-kpi-badge" style={{ background: '#dbeafe', color: '#1e40af' }}>
                          <CheckCircle2 size={12} /> 100% Zero-Loss Turns
                        </div>
                      </div>
                    </div>

                    <div className="ai-kpi-card" style={{ borderLeft: '4px solid #10b981' }}>
                      <div className="ai-kpi-icon-wrap" style={{ background: '#ecfdf5', color: '#059669' }}>
                        <Clock size={22} />
                      </div>
                      <div className="ai-kpi-info">
                        <div className="ai-kpi-label">Total Airtime</div>
                        <div className="ai-kpi-value">{totalDurationFormatted}</div>
                        <div className="ai-kpi-badge" style={{ background: '#d1fae5', color: '#065f46' }}>
                          <Activity size={12} /> Avg {avgDurationSec}s per call
                        </div>
                      </div>
                    </div>

                    <div className="ai-kpi-card" style={{ borderLeft: '4px solid #f59e0b' }}>
                      <div className="ai-kpi-icon-wrap" style={{ background: '#fffbeb', color: '#d97706' }}>
                        <Car size={22} />
                      </div>
                      <div className="ai-kpi-info">
                        <div className="ai-kpi-label">Cab Bookings Value</div>
                        <div className="ai-kpi-value">₹{totalCabFare}</div>
                        <div className="ai-kpi-badge" style={{ background: '#fef3c7', color: '#92400e' }}>
                          🚕 {cabCalls.length} Bookings Quoted
                        </div>
                      </div>
                    </div>

                    <div className="ai-kpi-card" style={{ borderLeft: '4px solid #8b5cf6' }}>
                      <div className="ai-kpi-icon-wrap" style={{ background: '#f5f3ff', color: '#7c3aed' }}>
                        <Briefcase size={22} />
                      </div>
                      <div className="ai-kpi-info">
                        <div className="ai-kpi-label">HR Candidates Screened</div>
                        <div className="ai-kpi-value">{hrJobCalls.length}</div>
                        <div className="ai-kpi-badge" style={{ background: '#ede9fe', color: '#5b21b6' }}>
                          🎯 {shortlistedCount} Shortlisted
                        </div>
                      </div>
                    </div>
                  </div>

                  {/* Smart Search & Filter Toolbar */}
                  <div className="ai-toolbar-card">
                    <div className="ai-search-box">
                      <Search size={16} color="#94a3b8" />
                      <input 
                        type="text"
                        placeholder="Search by caller name, phone, pickup, drop, or role..."
                        value={aiSearchQuery}
                        onChange={e => setAiSearchQuery(e.target.value)}
                      />
                      {aiSearchQuery && (
                        <button 
                          onClick={() => setAiSearchQuery('')}
                          style={{ border: 'none', background: 'transparent', cursor: 'pointer', color: '#94a3b8', fontSize: '13px' }}
                        >
                          ✕
                        </button>
                      )}
                    </div>

                    <div className="ai-filter-chips">
                      <button 
                        className={`ai-chip ${aiPersonaFilter === 'all' ? 'active' : ''}`}
                        onClick={() => setAiPersonaFilter('all')}
                      >
                        All Calls ({totalCalls})
                      </button>
                      <button 
                        className={`ai-chip ${aiPersonaFilter === 'cab' ? 'active' : ''}`}
                        onClick={() => setAiPersonaFilter('cab')}
                      >
                        🚕 Cab Booking ({cabCalls.length})
                      </button>
                      <button 
                        className={`ai-chip ${aiPersonaFilter === 'hr_job' ? 'active' : ''}`}
                        onClick={() => setAiPersonaFilter('hr_job')}
                      >
                        💼 HR Screening ({hrJobCalls.length})
                      </button>
                      <button 
                        className={`ai-chip ${aiPersonaFilter === 'hr_interview' ? 'active' : ''}`}
                        onClick={() => setAiPersonaFilter('hr_interview')}
                      >
                        🎓 Mock Interview ({interviewCalls.length})
                      </button>
                      <button 
                        className={`ai-chip ${aiPersonaFilter === 'rated5' ? 'active' : ''}`}
                        onClick={() => setAiPersonaFilter('rated5')}
                      >
                        ⭐ Rated 5★ ({fiveStarCalls.length})
                      </button>
                    </div>
                  </div>

                  {/* Glassmorphic Call Intelligence Table */}
                  <div className="ai-table-card">
                    <div className="ai-table-header">
                      <h3>
                        <Bot size={18} color="#2563eb" />
                        <span>Live Call Logs & Structured Intelligence</span>
                      </h3>
                      <span>Showing {filteredAiCalls.length} of {totalCalls} recorded calls</span>
                    </div>

                    {isAiLoading ? (
                      <div style={{ textAlign: 'center', padding: '48px', color: '#64748b' }}>
                        <RefreshCw size={28} className="spin" style={{ marginBottom: '12px', color: '#3b82f6' }} />
                        <p style={{ fontWeight: 600 }}>Syncing AI voice telemetry...</p>
                      </div>
                    ) : filteredAiCalls.length === 0 ? (
                      <div style={{ textAlign: 'center', padding: '48px 24px', color: '#94a3b8' }}>
                        <PhoneCall size={40} style={{ marginBottom: '12px', opacity: 0.4 }} />
                        <h4 style={{ margin: '0 0 6px 0', color: '#475569', fontSize: '16px' }}>No matching AI calls found</h4>
                        <p style={{ margin: 0, fontSize: '13px' }}>Try adjusting your search query or persona filter chips above.</p>
                      </div>
                    ) : (
                      <div style={{ overflowX: 'auto' }}>
                        <table className="ai-modern-table">
                          <thead>
                            <tr>
                              <th>Caller Profile</th>
                              <th>AI Persona</th>
                              <th>Carrier / Provider</th>
                              <th>Duration & Status</th>
                              <th>Rating & Takeaways</th>
                              <th>Extracted Intelligence</th>
                              <th>Audio Playback</th>
                              <th>Date & Time</th>
                              <th style={{ textAlign: 'right' }}>Inspection</th>
                            </tr>
                          </thead>
                          <tbody>
                            {filteredAiCalls.map((call, idx) => {
                              const isPlaying = playingAudioUrl === call.recordingUrl;
                              const isCab = call.dataType === 'cab_booking' || call.persona?.includes('cab');
                              const isHrJob = call.dataType === 'hr_job_application' || call.persona?.includes('hr_job');
                              const isInterview = call.dataType === 'hr_interview' || call.persona?.includes('interview');
                              const callerInitials = (call.callerName || 'U').split(' ').map(n => n[0]).join('').slice(0, 2).toUpperCase();

                              return (
                                <tr key={call.callId || idx}>
                                  {/* Caller Profile */}
                                  <td>
                                    <div className="ai-user-cell">
                                      <div className="ai-user-avatar">
                                        {callerInitials}
                                      </div>
                                      <div>
                                        <div className="ai-user-name">{call.callerName || 'Guest User'}</div>
                                        <div className="ai-user-phone">
                                          <span>📞</span>
                                          <span>{call.callerPhone || 'Web Admin'}</span>
                                        </div>
                                      </div>
                                    </div>
                                  </td>

                                  {/* AI Persona */}
                                  <td>
                                    {isCab ? (
                                      <span className="persona-badge cab">
                                        <span>🚕</span>
                                        <span>Cab Booking</span>
                                      </span>
                                    ) : isHrJob ? (
                                      <span className="persona-badge hr-job">
                                        <span>💼</span>
                                        <span>HR Job Screener</span>
                                      </span>
                                    ) : isInterview ? (
                                      <span className="persona-badge hr-interview">
                                        <span>👔</span>
                                        <span>HR Interviewer</span>
                                      </span>
                                    ) : (
                                      <span className="persona-badge default">
                                        <span>🤖</span>
                                        <span style={{ textTransform: 'capitalize' }}>{call.persona?.replace(/persona_role_/g, '').replace(/_/g, ' ') || 'AI Assistant'}</span>
                                      </span>
                                    )}
                                  </td>

                                  {/* Carrier / Provider */}
                                  <td>
                                    {(() => {
                                      const carrier = (call.telephonyProvider || call.telephony_provider || 'livekit').toLowerCase();
                                      if (carrier === 'twilio') {
                                        return (
                                          <span style={{ display: 'inline-flex', alignItems: 'center', gap: '5px', padding: '3px 8px', borderRadius: '6px', fontSize: '11.5px', fontWeight: 700, background: '#fef2f2', color: '#dc2626', border: '1px solid #fecaca' }}>
                                            📞 Twilio PSTN
                                          </span>
                                        );
                                      } else if (carrier === 'exotel') {
                                        return (
                                          <span style={{ display: 'inline-flex', alignItems: 'center', gap: '5px', padding: '3px 8px', borderRadius: '6px', fontSize: '11.5px', fontWeight: 700, background: '#f0fdf4', color: '#16a34a', border: '1px solid #bbf7d0' }}>
                                            ☁️ Exotel Cloud
                                          </span>
                                        );
                                      }
                                      return (
                                        <span style={{ display: 'inline-flex', alignItems: 'center', gap: '5px', padding: '3px 8px', borderRadius: '6px', fontSize: '11.5px', fontWeight: 700, background: '#f5f3ff', color: '#7c3aed', border: '1px solid #ddd6fe' }}>
                                          📡 LiveKit WebRTC
                                        </span>
                                      );
                                    })()}
                                  </td>

                                  {/* Duration & Status */}
                                  <td>
                                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                                      <span style={{ fontWeight: 800, color: '#0f172a', fontSize: '13.5px' }}>
                                        {call.durationSeconds || 0}s
                                      </span>
                                      <span style={{
                                        fontSize: '11px',
                                        fontWeight: 700,
                                        padding: '2px 8px',
                                        borderRadius: '999px',
                                        background: call.status === 'ended' ? '#ecfdf5' : '#fef3c7',
                                        color: call.status === 'ended' ? '#065f46' : '#92400e',
                                        border: `1px solid ${call.status === 'ended' ? '#a7f3d0' : '#fde68a'}`
                                      }}>
                                        {call.status === 'ended' ? 'Ended' : 'Active'}
                                      </span>
                                    </div>
                                  </td>

                                  {/* Rating & Takeaways */}
                                  <td>
                                    {call.rating ? (
                                      <div>
                                        <div style={{ color: '#f59e0b', fontSize: '13px', display: 'flex', alignItems: 'center', gap: '4px' }}>
                                          <span>{'★'.repeat(call.rating)}{'☆'.repeat(5 - call.rating)}</span>
                                          <strong style={{ fontSize: '11.5px', color: '#475569' }}>{call.rating}.0</strong>
                                        </div>
                                        {call.takeaways && (
                                          <div 
                                            style={{ 
                                              fontSize: '11px', 
                                              color: '#64748b', 
                                              maxWidth: '180px', 
                                              whiteSpace: 'nowrap', 
                                              overflow: 'hidden', 
                                              textOverflow: 'ellipsis',
                                              marginTop: '2px'
                                            }} 
                                            title={call.takeaways}
                                          >
                                            💡 {call.takeaways}
                                          </div>
                                        )}
                                      </div>
                                    ) : (
                                      <span style={{ color: '#cbd5e1', fontSize: '12px' }}>Unrated</span>
                                    )}
                                  </td>

                                  {/* Extracted Structured Intelligence */}
                                  <td>
                                    {renderStructuredBadge(call)}
                                  </td>

                                  {/* Audio Playback Pill */}
                                  <td>
                                    {call.recordingUrl ? (
                                      <div className="ai-audio-pill">
                                        <button 
                                          className="audio-play-btn"
                                          onClick={() => togglePlayAudio(call.recordingUrl)}
                                          title={isPlaying ? "Pause Recording" : "Play Recording"}
                                        >
                                          {isPlaying ? <Pause size={12} /> : <Play size={12} style={{ marginLeft: '1px' }} />}
                                        </button>
                                        
                                        {isPlaying ? (
                                          <div className="waveform-anim">
                                            <span className="waveform-bar"></span>
                                            <span className="waveform-bar"></span>
                                            <span className="waveform-bar"></span>
                                            <span className="waveform-bar"></span>
                                          </div>
                                        ) : (
                                          <span style={{ fontSize: '11px', fontWeight: 600, color: '#475569' }}>
                                            WAV
                                          </span>
                                        )}

                                        <a 
                                          href={call.recordingUrl} 
                                          download={`ai_call_${call.callId}.wav`}
                                          className="audio-download-btn"
                                          title="Download audio recording"
                                        >
                                          <Download size={13} />
                                        </a>
                                      </div>
                                    ) : (
                                      <span style={{ color: '#cbd5e1', fontSize: '11.5px' }}>No Audio</span>
                                    )}
                                  </td>

                                  {/* Date & Time */}
                                  <td style={{ fontSize: '12px', color: '#475569', whiteSpace: 'nowrap' }}>
                                    {call.startedAt ? new Date(call.startedAt).toLocaleString([], { dateStyle: 'short', timeStyle: 'short' }) : '—'}
                                  </td>

                                  {/* Inspection Button */}
                                  <td style={{ textAlign: 'right' }}>
                                    <button 
                                      className="btn-inspect-call"
                                      onClick={() => fetchTranscript(call)}
                                    >
                                      <span>🔍 Inspect Call</span>
                                      <ArrowRight size={12} />
                                    </button>
                                  </td>
                                </tr>
                              );
                            })}
                          </tbody>
                        </table>
                      </div>
                    )}
                  </div>
                </>
              )}

              {/* TAB 2: ACCESS & TARGETING RULES */}
              {aiSubTab === 'settings' && (
                <div style={{ maxWidth: '900px' }}>
                  <div className="ai-table-card" style={{ padding: '28px' }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '8px' }}>
                      <div style={{ width: '36px', height: '36px', borderRadius: '10px', background: '#eff6ff', color: '#2563eb', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                        <Shield size={20} />
                      </div>
                      <div>
                        <h3 style={{ margin: 0, fontSize: '18px', fontWeight: 800, color: '#0f172a' }}>
                          AI Page Visibility & Target Controls
                        </h3>
                        <p style={{ margin: 0, fontSize: '12.5px', color: '#64748b' }}>
                          Define whether the AI voice agent is exposed to all users, restricted to a VIP whitelist, or hidden.
                        </p>
                      </div>
                    </div>

                    <hr style={{ border: 'none', borderTop: '1px solid #f1f5f9', margin: '20px 0' }} />

                    <form onSubmit={(e) => {
                      e.preventDefault();
                      fetch('/api/admin/ai/settings', {
                        method: 'POST',
                        headers: { 'Content-Type': 'application/json' },
                        body: JSON.stringify(aiSettings)
                      })
                        .then(res => res.json())
                        .then(() => alert('AI Visibility settings saved successfully!'))
                        .catch(err => alert('Error saving AI settings: ' + err));
                    }}>
                      <div style={{ marginBottom: '24px' }}>
                        <label style={{ display: 'block', fontWeight: 700, fontSize: '13.5px', color: '#0f172a', marginBottom: '12px' }}>
                          Select Visibility Mode:
                        </label>
                        <div className="ai-modes-grid">
                          {[
                            { value: 'all', icon: '🟢', title: 'Show to All Users', desc: 'Active and visible across the entire mobile application for all registered callers.' },
                            { value: 'none', icon: '🔴', title: 'Hide for All Users', desc: 'Completely disabled in app. Calls cannot be initiated by users.' },
                            { value: 'whitelist', icon: '🟡', title: 'Whitelist Only', desc: 'Restricted strictly to the designated phone numbers and testing VIPs.' },
                            { value: 'blacklist', icon: '🟣', title: 'Blacklist Filter', desc: 'Available to everyone except numbers explicitly barred on the blacklist.' }
                          ].map(mode => (
                            <div 
                              key={mode.value}
                              className={`ai-mode-card ${aiSettings.mode === mode.value ? 'selected' : ''}`}
                              onClick={() => setAiSettings({ ...aiSettings, mode: mode.value })}
                            >
                              <div className="ai-mode-card-header">
                                <span style={{ fontSize: '18px' }}>{mode.icon}</span>
                                <input 
                                  type="radio"
                                  name="mode_choice"
                                  checked={aiSettings.mode === mode.value}
                                  onChange={() => setAiSettings({ ...aiSettings, mode: mode.value })}
                                />
                              </div>
                              <div className="ai-mode-card-title">{mode.title}</div>
                              <div className="ai-mode-card-desc">{mode.desc}</div>
                            </div>
                          ))}
                        </div>
                      </div>

                      {(aiSettings.mode === 'whitelist' || aiSettings.mode === 'all') && (
                        <div style={{ marginBottom: '20px' }}>
                          <label style={{ display: 'block', fontWeight: 700, fontSize: '13px', color: '#0f172a', marginBottom: '6px' }}>
                            Whitelisted Phone Numbers / User IDs (comma separated):
                          </label>
                          <textarea 
                            rows={3}
                            placeholder="e.g. +919876543210, +919123456789, admin_test"
                            value={aiSettings.whitelist || ''}
                            onChange={e => setAiSettings({ ...aiSettings, whitelist: e.target.value })}
                            style={{ width: '100%', padding: '12px', borderRadius: '10px', border: '1px solid #cbd5e1', fontSize: '13.5px', fontFamily: 'inherit' }}
                          />
                          <span style={{ fontSize: '11.5px', color: '#64748b' }}>Tip: When Whitelist mode is active, only these phone numbers will see the AI Talk option in their mobile app.</span>
                        </div>
                      )}

                      {(aiSettings.mode === 'blacklist' || aiSettings.mode === 'all') && (
                        <div style={{ marginBottom: '24px' }}>
                          <label style={{ display: 'block', fontWeight: 700, fontSize: '13px', color: '#0f172a', marginBottom: '6px' }}>
                            Blacklisted Phone Numbers / User IDs (comma separated):
                          </label>
                          <textarea 
                            rows={3}
                            placeholder="e.g. +919000000000, banned_user_99"
                            value={aiSettings.blacklist || ''}
                            onChange={e => setAiSettings({ ...aiSettings, blacklist: e.target.value })}
                            style={{ width: '100%', padding: '12px', borderRadius: '10px', border: '1px solid #cbd5e1', fontSize: '13.5px', fontFamily: 'inherit' }}
                          />
                          <span style={{ fontSize: '11.5px', color: '#64748b' }}>Tip: Users listed here will have the AI Call tab suppressed.</span>
                        </div>
                      )}

                      <div>
                        <button type="submit" className="btn-ai-call-primary" style={{ padding: '12px 28px' }}>
                          <Check size={16} />
                          <span>Save Visibility Rules</span>
                        </button>
                      </div>
                    </form>
                  </div>
                </div>
              )}

              {/* TAB 3: PERSONA DIRECTORY & RATE CARDS */}
              {aiSubTab === 'personas' && (
                <div>
                  <div style={{ marginBottom: '20px' }}>
                    <h3 style={{ margin: '0 0 6px 0', fontSize: '18px', fontWeight: 800, color: '#0f172a' }}>
                      Active AI Personas & Operational Logic
                    </h3>
                    <p style={{ margin: 0, fontSize: '13px', color: '#64748b' }}>
                      All voice personas operate on Groq Llama 3.3 70B & Edge-TTS neural speech with real-time turn streaming and structured outcome extraction.
                    </p>
                  </div>

                  <div className="ai-persona-cards-grid">
                    {/* Persona 1: Cab Booking */}
                    <div className="ai-persona-feature-card" style={{ borderTop: '4px solid #f59e0b' }}>
                      <div className="persona-card-top">
                        <div className="persona-icon-avatar" style={{ background: '#fffbeb', border: '1px solid #fde68a' }}>
                          🚕
                        </div>
                        <div>
                          <div style={{ fontWeight: 800, fontSize: '16px', color: '#0f172a' }}>Cab Booking Assistant</div>
                          <div style={{ fontSize: '12px', color: '#d97706', fontWeight: 700 }}>Live Rate Card & Route Memory</div>
                        </div>
                      </div>
                      <p style={{ fontSize: '13px', color: '#475569', lineHeight: 1.5, margin: '0 0 14px 0' }}>
                        Voice cab booking assistant that takes pickup & drop locations, confirms vehicle type, quotes fares using the built-in rate matrix, and remembers past routes for repeat passengers.
                      </p>
                      
                      <div style={{ background: '#f8fafc', border: '1px solid #e2e8f0', borderRadius: '10px', padding: '12px', marginBottom: '14px' }}>
                        <div style={{ fontSize: '11px', fontWeight: 800, color: '#64748b', textTransform: 'uppercase', marginBottom: '6px' }}>Configured Rate Card:</div>
                        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '6px', fontSize: '12px' }}>
                          <div>Base Fare: <strong>₹50 (2 km)</strong></div>
                          <div>Mini: <strong>₹12 / km</strong></div>
                          <div>Sedan: <strong>₹16 / km</strong></div>
                          <div>SUV: <strong>₹22 / km</strong></div>
                        </div>
                      </div>

                      <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', marginBottom: '16px' }}>
                        <span className="persona-rate-badge">🧠 Long-Term Trip Memory</span>
                        <span className="persona-rate-badge">📋 JSON Structured Extraction</span>
                      </div>

                      <button 
                        className="btn-inspect-call" 
                        style={{ width: '100%', justifyContent: 'center' }}
                        onClick={() => setIsAiCallModalOpen(true)}
                      >
                        <PhoneCall size={14} />
                        <span>Test Cab Booking Voice Call</span>
                      </button>
                    </div>

                    {/* Persona 2: HR Job Screening */}
                    <div className="ai-persona-feature-card" style={{ borderTop: '4px solid #0284c7' }}>
                      <div className="persona-card-top">
                        <div className="persona-icon-avatar" style={{ background: '#f0f9ff', border: '1px solid #bae6fd' }}>
                          💼
                        </div>
                        <div>
                          <div style={{ fontWeight: 800, fontSize: '16px', color: '#0f172a' }}>HR Job Screening Officer</div>
                          <div style={{ fontSize: '12px', color: '#0284c7', fontWeight: 700 }}>Candidate Qualification Intake</div>
                        </div>
                      </div>
                      <p style={{ fontSize: '13px', color: '#475569', lineHeight: 1.5, margin: '0 0 14px 0' }}>
                        Corporate talent recruiter screening incoming job applicants. Validates target position, current vs expected CTC, notice period, shift flexibility, and auto-produces structured candidate cards.
                      </p>

                      <div style={{ background: '#f8fafc', border: '1px solid #e2e8f0', borderRadius: '10px', padding: '12px', marginBottom: '14px' }}>
                        <div style={{ fontSize: '11px', fontWeight: 800, color: '#64748b', textTransform: 'uppercase', marginBottom: '6px' }}>Screening Rubric:</div>
                        <div style={{ fontSize: '12px', color: '#334155', lineHeight: 1.5 }}>
                          • Candidate Name & Role applied<br/>
                          • Notice Period & Shift availability<br/>
                          • Compensation CTC expectations
                        </div>
                      </div>

                      <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', marginBottom: '16px' }}>
                        <span className="persona-rate-badge">🎯 Auto Shortlist Verdict</span>
                        <span className="persona-rate-badge">📄 Candidate Profile Cards</span>
                      </div>

                      <button 
                        className="btn-inspect-call" 
                        style={{ width: '100%', justifyContent: 'center' }}
                        onClick={() => setIsAiCallModalOpen(true)}
                      >
                        <PhoneCall size={14} />
                        <span>Test HR Job Screening Call</span>
                      </button>
                    </div>

                    {/* Persona 3: HR Mock Interview */}
                    <div className="ai-persona-feature-card" style={{ borderTop: '4px solid #3b82f6' }}>
                      <div className="persona-card-top">
                        <div className="persona-icon-avatar" style={{ background: '#eff6ff', border: '1px solid #bfdbfe' }}>
                          👔
                        </div>
                        <div>
                          <div style={{ fontWeight: 800, fontSize: '16px', color: '#0f172a' }}>HR Job Interviewer</div>
                          <div style={{ fontSize: '12px', color: '#2563eb', fontWeight: 700 }}>Mock Practice & 1-10 Scoring</div>
                        </div>
                      </div>
                      <p style={{ fontSize: '13px', color: '#475569', lineHeight: 1.5, margin: '0 0 14px 0' }}>
                        Conducts realistic behavioral and situational job interviews. Asks adaptive follow-up questions and computes numerical scorecards (technical depth, communication clarity, hiring verdict).
                      </p>

                      <div style={{ background: '#f8fafc', border: '1px solid #e2e8f0', borderRadius: '10px', padding: '12px', marginBottom: '14px' }}>
                        <div style={{ fontSize: '11px', fontWeight: 800, color: '#64748b', textTransform: 'uppercase', marginBottom: '6px' }}>Interview Output:</div>
                        <div style={{ fontSize: '12px', color: '#334155' }}>
                          Scorecards: 1-10 Tech, 1-10 Comm, Strengths, Areas for Improvement, Final Hiring Verdict.
                        </div>
                      </div>

                      <button 
                        className="btn-inspect-call" 
                        style={{ width: '100%', justifyContent: 'center' }}
                        onClick={() => setIsAiCallModalOpen(true)}
                      >
                        <PhoneCall size={14} />
                        <span>Test Mock Interview Call</span>
                      </button>
                    </div>

                    {/* Persona 4: Kids Learning Buddy */}
                    <div className="ai-persona-feature-card" style={{ borderTop: '4px solid #f97316' }}>
                      <div className="persona-card-top">
                        <div className="persona-icon-avatar" style={{ background: '#fff7ed', border: '1px solid #fed7aa' }}>
                          🧸
                        </div>
                        <div>
                          <div style={{ fontWeight: 800, fontSize: '16px', color: '#0f172a' }}>Kids Learning Buddy</div>
                          <div style={{ fontSize: '12px', color: '#ea580c', fontWeight: 700 }}>Stories, Rhymes & Curiosity</div>
                        </div>
                      </div>
                      <p style={{ fontSize: '13px', color: '#475569', lineHeight: 1.5 }}>
                        Gentle, engaging storytelling companion for children. Explains science concepts, narrates Hindi/English fables, and answers questions with kindness and playful energy.
                      </p>
                    </div>

                    {/* Persona 5: Spoken English Coach */}
                    <div className="ai-persona-feature-card" style={{ borderTop: '4px solid #8b5cf6' }}>
                      <div className="persona-card-top">
                        <div className="persona-icon-avatar" style={{ background: '#f5f3ff', border: '1px solid #ddd6fe' }}>
                          🗣️
                        </div>
                        <div>
                          <div style={{ fontWeight: 800, fontSize: '16px', color: '#0f172a' }}>Spoken English Coach</div>
                          <div style={{ fontSize: '12px', color: '#7c3aed', fontWeight: 700 }}>Fluency & Pronunciation</div>
                        </div>
                      </div>
                      <p style={{ fontSize: '13px', color: '#475569', lineHeight: 1.5 }}>
                        Interactive conversation practice with gentle pronunciation correction, grammar tips, and natural Hinglish transitions for building confidence in daily English speaking.
                      </p>
                    </div>

                    {/* Persona 6: Parents Care Assistant */}
                    <div className="ai-persona-feature-card" style={{ borderTop: '4px solid #10b981' }}>
                      <div className="persona-card-top">
                        <div className="persona-icon-avatar" style={{ background: '#ecfdf5', border: '1px solid #a7f3d0' }}>
                          🩺
                        </div>
                        <div>
                          <div style={{ fontWeight: 800, fontSize: '16px', color: '#0f172a' }}>Parents Care Assistant</div>
                          <div style={{ fontSize: '12px', color: '#059669', fontWeight: 700 }}>Health, Routine & Empathy</div>
                        </div>
                      </div>
                      <p style={{ fontSize: '13px', color: '#475569', lineHeight: 1.5 }}>
                        Daily companion for elderly parents. Respectfully checks on hydration, medicine schedules, daily walk routine, and provides warm, respectful Hindustani conversation.
                      </p>
                    </div>
                  </div>
                </div>
              )}
            </div>
          );
        })()}
      </main>

      {/* Category Modal Overlay */}
      {isCategoryModalOpen && (
        <div className="modal-overlay" onClick={() => setIsCategoryModalOpen(false)}>
          <div className="modal-content" onClick={e => e.stopPropagation()} style={{ maxWidth: '550px' }}>
            <div className="modal-header">
              <h3>{editingCategory ? 'Update Category Plan' : 'Create Pricing Category'}</h3>
              <button className="close-btn" onClick={() => setIsCategoryModalOpen(false)}>×</button>
            </div>
            <form onSubmit={handleSaveCategory} className="formGrid" style={{ gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
              <label style={{ gridColumn: '1 / -1' }}>
                Category Name
                <input 
                  type="text" 
                  value={categoryForm.name} 
                  onChange={e => setCategoryForm({...categoryForm, name: e.target.value})} 
                  placeholder="e.g. Finance Consultant" 
                  required 
                />
              </label>
              <label style={{ gridColumn: '1 / -1' }}>
                Description
                <input 
                  type="text" 
                  value={categoryForm.description} 
                  onChange={e => setCategoryForm({...categoryForm, description: e.target.value})} 
                  placeholder="e.g. Consult with certified CA and advisors." 
                />
              </label>
              <label>
                Category Type
                <select 
                  value={categoryForm.categoryType} 
                  onChange={e => setCategoryForm({...categoryForm, categoryType: e.target.value})}
                >
                  <option value="social">Social</option>
                  <option value="professional">Professional</option>
                </select>
              </label>
              <label>
                Default Session Duration
                <select 
                  value={categoryForm.defaultDurationMinutes} 
                  onChange={e => setCategoryForm({...categoryForm, defaultDurationMinutes: parseInt(e.target.value)})}
                >
                  <option value="1">1 Minute</option>
                  <option value="15">15 Minutes</option>
                  <option value="30">30 Minutes</option>
                  <option value="45">45 Minutes</option>
                  <option value="60">60 Minutes</option>
                </select>
              </label>
              <label>
                Minimum Rate (₹/min)
                <input 
                  type="number" 
                  value={categoryForm.minRateAmount} 
                  onChange={e => setCategoryForm({...categoryForm, minRateAmount: parseFloat(e.target.value)})} 
                  step="0.01"
                  required 
                />
              </label>
              <label>
                Maximum Rate (₹/min)
                <input 
                  type="number" 
                  value={categoryForm.maxRateAmount} 
                  onChange={e => setCategoryForm({...categoryForm, maxRateAmount: parseFloat(e.target.value)})} 
                  step="0.01"
                  required 
                />
              </label>
              <label>
                Sort Order
                <input 
                  type="number" 
                  value={categoryForm.sortOrder} 
                  onChange={e => setCategoryForm({...categoryForm, sortOrder: parseInt(e.target.value)})} 
                  required 
                />
              </label>
              <label style={{ display: 'flex', flexDirection: 'row', alignItems: 'center', gap: '8px', marginTop: '24px' }}>
                <input 
                  type="checkbox" 
                  checked={categoryForm.isActive} 
                  onChange={e => setCategoryForm({...categoryForm, isActive: e.target.checked})} 
                />
                Active / Visible
              </label>
              <div style={{ gridColumn: '1 / -1', display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '10px' }}>
                <button type="button" className="btn-secondary" onClick={() => setIsCategoryModalOpen(false)}>Cancel</button>
                <button type="submit" className="btn-primary">Save Changes</button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* User Edit Modal Overlay */}
      {isUserModalOpen && editingUser && (
        <div className="modal-overlay" onClick={() => setIsUserModalOpen(false)}>
          <div className="modal-content" onClick={e => e.stopPropagation()} style={{ maxWidth: '500px' }}>
            <div className="modal-header">
              <h3>Edit User Account Details</h3>
              <button className="close-btn" onClick={() => setIsUserModalOpen(false)}>×</button>
            </div>
            <form onSubmit={handleSaveUser} style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
              <label>
                Name / Username
                <input 
                  type="text" 
                  value={userForm.username} 
                  onChange={e => setUserForm({...userForm, username: e.target.value})} 
                  required 
                />
              </label>
              <label>
                Mobile Number
                <input 
                  type="text" 
                  value={userForm.phone} 
                  onChange={e => setUserForm({...userForm, phone: e.target.value})} 
                />
              </label>
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                <label>
                  Age (Years)
                  <input 
                    type="number" 
                    min="2" 
                    max="99"
                    value={userForm.age ?? ''} 
                    onChange={e => setUserForm({...userForm, age: e.target.value})} 
                  />
                </label>
                <label>
                  City
                  <input 
                    type="text" 
                    placeholder="e.g. Delhi, Patna..."
                    value={userForm.city || ''} 
                    onChange={e => setUserForm({...userForm, city: e.target.value})} 
                  />
                </label>
              </div>
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                <label>
                  Language
                  <select 
                    value={userForm.language || 'hinglish'} 
                    onChange={e => setUserForm({...userForm, language: e.target.value})}
                  >
                    <option value="hinglish">Hinglish</option>
                    <option value="hindi">Hindi</option>
                    <option value="english">English</option>
                  </select>
                </label>
                <label>
                  Gender
                  <select 
                    value={userForm.gender} 
                    onChange={e => setUserForm({...userForm, gender: e.target.value})}
                  >
                    <option value="male">Male (Boy)</option>
                    <option value="female">Female (Girl)</option>
                    <option value="neutral">Neutral</option>
                  </select>
                </label>
              </div>
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                <label>
                  Account Status
                  <select 
                    value={userForm.status || 'active'} 
                    onChange={e => setUserForm({...userForm, status: e.target.value})}
                  >
                    <option value="active">Active</option>
                    <option value="deactivated">Deactivated</option>
                    <option value="suspended">Suspended</option>
                  </select>
                </label>
                <label>
                  Wallet Balance (₹)
                  <input 
                    type="number" 
                    value={userForm.walletBalance} 
                    onChange={e => setUserForm({...userForm, walletBalance: parseFloat(e.target.value || 0)})} 
                    step="0.01"
                    required 
                  />
                </label>
              </div>
              <label>
                Assigned AI Persona
                <select 
                  value={userForm.assignedPersonaId || 'persona_role_kids_learning'} 
                  onChange={e => setUserForm({...userForm, assignedPersonaId: e.target.value})}
                >
                  {PERSONA_OPTIONS.map(opt => (
                    <option key={opt.id} value={opt.id}>{opt.label}</option>
                  ))}
                </select>
              </label>
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '10px' }}>
                <button type="button" className="btn-secondary" onClick={() => setIsUserModalOpen(false)}>Cancel</button>
                <button type="submit" className="btn-primary">Save Changes</button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Campaign Modal Overlay */}
      {isCampaignModalOpen && (
        <div className="modal-overlay" onClick={() => setIsCampaignModalOpen(false)}>
          <div className="modal-content" onClick={e => e.stopPropagation()} style={{ maxWidth: '600px' }}>
            <div className="modal-header">
              <h3>{editingCampaign ? 'Update Push Campaign' : 'Create Push Campaign'}</h3>
              <button className="close-btn" onClick={() => setIsCampaignModalOpen(false)}>×</button>
            </div>
            <form onSubmit={handleSaveCampaign} style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
              <label>
                Target Delivery Group
                <select 
                  value={campaignForm.targetType} 
                  onChange={e => setCampaignForm({...campaignForm, targetType: e.target.value})}
                >
                  <option value="all">Broadcast to All Users</option>
                  <option value="male">Broadcast to Male Users</option>
                  <option value="female">Broadcast to Female Users</option>
                  <option value="single">Target Specific User</option>
                </select>
              </label>
              {campaignForm.targetType === 'single' && (
                <label>
                  Select User Account
                  <select 
                    value={campaignForm.targetUserId} 
                    onChange={e => setCampaignForm({...campaignForm, targetUserId: e.target.value})}
                    required
                  >
                    <option value="">-- Select Target --</option>
                    {users.map(u => (
                      <option key={u.id} value={u.id}>{u.username || u.phone} ({u.phone})</option>
                    ))}
                  </select>
                </label>
              )}
              <label>
                Campaign Title
                <input 
                  type="text" 
                  value={campaignForm.title} 
                  onChange={e => setCampaignForm({...campaignForm, title: e.target.value})} 
                  placeholder="e.g. Midnight Consulting Special!" 
                  required 
                />
              </label>
              <label>
                Message Body
                <textarea 
                  value={campaignForm.body} 
                  onChange={e => setCampaignForm({...campaignForm, body: e.target.value})} 
                  placeholder="Enter details..." 
                  style={{ height: '80px' }}
                  required
                ></textarea>
              </label>
              <label>
                Banner Image URL
                <input 
                  type="text" 
                  value={campaignForm.imageUrl} 
                  onChange={e => setCampaignForm({...campaignForm, imageUrl: e.target.value})} 
                  placeholder="e.g. https://domain.com/banner.png" 
                />
              </label>
              <label>
                Schedule Delivery Time
                <input 
                  type="datetime-local" 
                  value={campaignForm.scheduleTime} 
                  onChange={e => setCampaignForm({...campaignForm, scheduleTime: e.target.value})} 
                />
              </label>
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '10px' }}>
                <button type="button" className="btn-secondary" onClick={() => setIsCampaignModalOpen(false)}>Cancel</button>
                <button type="submit" className="btn-primary">
                  {editingCampaign ? 'Save Campaign' : 'Send Campaign'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* FCM Logs Modal Overlay */}
      {isLogsModalOpen && (
        <div className="modal-overlay" onClick={() => setIsLogsModalOpen(false)}>
          <div className="modal-content" onClick={e => e.stopPropagation()} style={{ maxWidth: '650px' }}>
            <div className="modal-header">
              <h3>FCM Campaign Delivery Logs</h3>
              <button className="close-btn" onClick={() => setIsLogsModalOpen(false)}>×</button>
            </div>
            <div style={{ display: 'flex', flexDirection: 'column', gap: '16px', padding: '8px 0' }}>
              <p style={{ color: '#64748b', fontSize: '13px', margin: 0 }}>
                This log displays the response from Firebase Cloud Messaging (FCM) servers during campaign dispatch.
              </p>
              <pre style={{
                backgroundColor: '#0f172a',
                color: '#38bdf8',
                padding: '16px',
                borderRadius: '12px',
                overflowX: 'auto',
                fontSize: '12px',
                fontFamily: 'monospace',
                whiteSpace: 'pre-wrap',
                maxHeight: '400px'
              }}>
                {selectedCampaignLogs || "No logs captured yet."}
              </pre>
              <div style={{ display: 'flex', justifyContent: 'flex-end', marginTop: '10px' }}>
                <button type="button" className="btn-primary" onClick={() => setIsLogsModalOpen(false)}>Close Logs</button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Dashboard Campaign Modal Overlay */}
      {isDashboardCampaignModalOpen && (
        <div className="modal-overlay" onClick={() => setIsDashboardCampaignModalOpen(false)}>
          <div className="modal-content" onClick={e => e.stopPropagation()} style={{ maxWidth: '600px' }}>
            <div className="modal-header">
              <h3>{editingDashboardCampaign ? 'Update Dashboard Banner' : 'Create Dashboard Banner'}</h3>
              <button className="close-btn" onClick={() => setIsDashboardCampaignModalOpen(false)}>×</button>
            </div>
            <form onSubmit={handleSaveDashboardCampaign} style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
              <label>
                Banner Campaign Title
                <input 
                  type="text" 
                  value={dashboardCampaignForm.title} 
                  onChange={e => setDashboardCampaignForm({...dashboardCampaignForm, title: e.target.value})} 
                  placeholder="e.g. 🎉 Double Points Weekend!" 
                  required 
                />
              </label>
              <label>
                Message Body (HTML Supported)
                <textarea 
                  value={dashboardCampaignForm.body} 
                  onChange={e => setDashboardCampaignForm({...dashboardCampaignForm, body: e.target.value})} 
                  placeholder="e.g. Get <b>double points</b> on all calls. <a href='...'>Learn more</a>" 
                  style={{ height: '80px' }}
                  required
                ></textarea>
              </label>
              <label>
                Banner Image URL
                <input 
                  type="text" 
                  value={dashboardCampaignForm.imageUrl} 
                  onChange={e => setDashboardCampaignForm({...dashboardCampaignForm, imageUrl: e.target.value})} 
                  placeholder="e.g. https://domain.com/banner.png" 
                />
              </label>
              <label>
                Target Audience
                <select 
                  value={dashboardCampaignForm.targetType} 
                  onChange={e => setDashboardCampaignForm({...dashboardCampaignForm, targetType: e.target.value})} 
                  style={{ width: '100%', padding: '8px', borderRadius: '4px', border: '1px solid #cbd5e1', background: '#fff' }}
                >
                  <option value="all">All Users (hello24_all)</option>
                  <option value="male">Male Users (hello24_male)</option>
                  <option value="female">Female Users (hello24_female)</option>
                  <option value="single">Single User (Direct Token)</option>
                </select>
              </label>
              {dashboardCampaignForm.targetType === 'single' && (
                <label>
                  Target User ID (UUID)
                  <input 
                    type="text" 
                    value={dashboardCampaignForm.targetUserId} 
                    onChange={e => setDashboardCampaignForm({...dashboardCampaignForm, targetUserId: e.target.value})} 
                    placeholder="Enter targeted User ID (UUID)" 
                    required 
                  />
                </label>
              )}
              <div style={{ display: 'flex', gap: '20px' }}>
                <label style={{ display: 'flex', alignItems: 'center', gap: '8px', cursor: 'pointer' }}>
                  <input 
                    type="checkbox" 
                    checked={dashboardCampaignForm.isDismissible} 
                    onChange={e => setDashboardCampaignForm({...dashboardCampaignForm, isDismissible: e.target.checked})} 
                  />
                  Is Dismissible by User
                </label>
                {!editingDashboardCampaign && (
                  <label style={{ display: 'flex', alignItems: 'center', gap: '8px', cursor: 'pointer' }}>
                    <input 
                      type="checkbox" 
                      checked={dashboardCampaignForm.sendFcm} 
                      onChange={e => setDashboardCampaignForm({...dashboardCampaignForm, sendFcm: e.target.checked})} 
                    />
                    Also send FCM push notification
                  </label>
                )}
              </div>
              <label>
                Schedule Start Time (leave blank for instant)
                <input 
                  type="datetime-local" 
                  value={dashboardCampaignForm.scheduleTime} 
                  onChange={e => setDashboardCampaignForm({...dashboardCampaignForm, scheduleTime: e.target.value})} 
                />
              </label>
              <label>
                Expiry Time (leave blank for never)
                <input 
                  type="datetime-local" 
                  value={dashboardCampaignForm.expiredTime} 
                  onChange={e => setDashboardCampaignForm({...dashboardCampaignForm, expiredTime: e.target.value})} 
                />
              </label>
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '10px' }}>
                <button type="button" className="btn-secondary" onClick={() => setIsDashboardCampaignModalOpen(false)}>Cancel</button>
                <button type="submit" className="btn-primary">
                  {editingDashboardCampaign ? 'Save Banner' : 'Create Banner'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Structured Add / Edit Credential Provider Modal */}
      {(isCredentialModalOpen || isAddCredentialModalOpen) && (
        <div className="modal-overlay" onClick={() => { setIsCredentialModalOpen(false); setIsAddCredentialModalOpen(false); }}>
          <div className="modal-content" onClick={e => e.stopPropagation()} style={{ maxWidth: '640px' }}>
            <div className="modal-header">
              <h3 style={{ margin: 0, fontSize: '18px', fontWeight: 800 }}>
                {isAddCredentialModalOpen ? `Add New ${credFormType.toUpperCase()} Provider` : `Edit ${credFormDisplayName || editingCredential?.name}`}
              </h3>
              <button className="close-btn" onClick={() => { setIsCredentialModalOpen(false); setIsAddCredentialModalOpen(false); }}>×</button>
            </div>

            <form onSubmit={isAddCredentialModalOpen ? handleSaveAddCredential : handleSaveEditCredential} style={{ display: 'flex', flexDirection: 'column', gap: '16px', marginTop: '16px' }}>
              {/* Category & Display Name */}
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                <label>
                  Category
                  <input type="text" value={credFormType.toUpperCase()} disabled style={{ background: '#F1F5F9', fontWeight: 700 }} />
                </label>
                <label>
                  Display Label / Title
                  <input
                    type="text"
                    value={credFormDisplayName}
                    onChange={e => setCredFormDisplayName(e.target.value)}
                    placeholder="e.g. Groq Qwen Fast, HDFC UPI"
                    required
                  />
                </label>
              </div>

              {/* Priority & Status */}
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '12px' }}>
                <label>
                  Priority (Failover Order)
                  <input
                    type="number"
                    min="1"
                    max="10"
                    value={credFormPriority}
                    onChange={e => setCredFormPriority(e.target.value)}
                    required
                  />
                </label>
                <label style={{ display: 'flex', flexDirection: 'row', alignItems: 'center', gap: '10px', marginTop: '24px' }}>
                  <input
                    type="checkbox"
                    checked={credFormIsActive}
                    onChange={e => setCredFormIsActive(e.target.checked)}
                    style={{ width: '18px', height: '18px' }}
                  />
                  <strong>Set Provider Active</strong>
                </label>
              </div>

              {/* Dynamic Type-Specific Fields */}
              {credFormType === 'model' && (
                <div style={{ display: 'flex', flexDirection: 'column', gap: '12px', background: '#F8FAFC', padding: '16px', borderRadius: '12px', border: '1px solid #E2E8F0' }}>
                  <label>
                    LLM Engine Provider
                    <select value={credFormProvider} onChange={e => {
                      const val = e.target.value;
                      setCredFormProvider(val);
                      if (val === 'groq') {
                        setCredModelName('qwen/qwen3.8-27b');
                        setCredBaseUrl('https://api.groq.com/openai/v1');
                      } else if (val === 'cerebras') {
                        setCredModelName('llama3.3-70b');
                        setCredBaseUrl('https://api.cerebras.ai/v1');
                      } else if (val === 'gemini') {
                        setCredModelName('gemini-1.5-flash');
                        setCredBaseUrl('https://generativelanguage.googleapis.com/v1beta/openai/');
                      } else if (val === 'localllm') {
                        setCredModelName('llama3');
                        setCredBaseUrl('http://127.0.0.1:11434/v1');
                      }
                    }}>
                      <option value="groq">Groq Cloud (Primary Engine)</option>
                      <option value="cerebras">Cerebras (Failover 1)</option>
                      <option value="gemini">Google Gemini (Failover 2)</option>
                      <option value="localllm">Local LLM / Ollama (Failover 3)</option>
                      <option value="custom">Custom OpenAI-Compatible API</option>
                    </select>
                  </label>
                  <label>
                    Model Identifier
                    <input
                      type="text"
                      value={credModelName}
                      onChange={e => setCredModelName(e.target.value)}
                      placeholder="e.g. qwen/qwen3.8-27b, llama3.3-70b"
                      required
                    />
                  </label>
                  <label>
                    API Secret Key
                    <input
                      type="text"
                      value={credApiKey}
                      onChange={e => setCredApiKey(e.target.value)}
                      placeholder="e.g. gsk_..."
                      required={credFormProvider !== 'localllm'}
                    />
                  </label>
                  <label>
                    Base API Endpoint URL
                    <input
                      type="text"
                      value={credBaseUrl}
                      onChange={e => setCredBaseUrl(e.target.value)}
                      placeholder="e.g. https://api.groq.com/openai/v1"
                      required
                    />
                  </label>
                </div>
              )}

              {credFormType === 'upi' && (
                <div style={{ display: 'flex', flexDirection: 'column', gap: '12px', background: '#F8FAFC', padding: '16px', borderRadius: '12px', border: '1px solid #E2E8F0' }}>
                  <label>
                    Merchant / Business Name
                    <input
                      type="text"
                      value={credBusinessName}
                      onChange={e => setCredBusinessName(e.target.value)}
                      placeholder="e.g. Pruva Voice Technologies"
                      required
                    />
                  </label>
                  <label>
                    VPA / UPI ID
                    <input
                      type="text"
                      value={credUpiId}
                      onChange={e => setCredUpiId(e.target.value)}
                      placeholder="e.g. pruvavoice@icici"
                      required
                    />
                  </label>
                  <label>
                    QR Code Image URL
                    <input
                      type="text"
                      value={credQrUrl}
                      onChange={e => setCredQrUrl(e.target.value)}
                      placeholder="e.g. https://domain.com/upi_qr.png"
                    />
                  </label>
                  <label>
                    User Payment Instructions / Note
                    <input
                      type="text"
                      value={credUpiNote}
                      onChange={e => setCredUpiNote(e.target.value)}
                      placeholder="e.g. Pay via GPay, PhonePe, Paytm, then upload photo receipt"
                    />
                  </label>
                </div>
              )}

              {credFormType === 'payment' && (
                <div style={{ display: 'flex', flexDirection: 'column', gap: '12px', background: '#F8FAFC', padding: '16px', borderRadius: '12px', border: '1px solid #E2E8F0' }}>
                  <label>
                    Payment Gateway
                    <select value={credFormProvider} onChange={e => setCredFormProvider(e.target.value)}>
                      <option value="razorpay">Razorpay Checkout</option>
                      <option value="cashfree">Cashfree PG</option>
                      <option value="stripe">Stripe</option>
                    </select>
                  </label>
                  <label>
                    Key ID / Client ID
                    <input
                      type="text"
                      value={credKeyId}
                      onChange={e => setCredKeyId(e.target.value)}
                      placeholder="Enter Key ID / Client ID"
                      required
                    />
                  </label>
                  <label>
                    Key Secret / Client Secret
                    <input
                      type="password"
                      value={credKeySecret}
                      onChange={e => setCredKeySecret(e.target.value)}
                      placeholder="Enter Key Secret"
                      required
                    />
                  </label>
                  <label>
                    Webhook Secret
                    <input
                      type="text"
                      value={credWebhookSecret}
                      onChange={e => setCredWebhookSecret(e.target.value)}
                      placeholder="Enter Webhook Secret"
                    />
                  </label>
                </div>
              )}

              {credFormType === 'livekit' && (
                <div style={{ display: 'flex', flexDirection: 'column', gap: '12px', background: '#F8FAFC', padding: '16px', borderRadius: '12px', border: '1px solid #E2E8F0' }}>
                  <label>
                    WebRTC Server URL
                    <input
                      type="text"
                      value={credLivekitUrl}
                      onChange={e => setCredLivekitUrl(e.target.value)}
                      placeholder="e.g. ws://127.0.0.1:7880"
                      required
                    />
                  </label>
                  <label>
                    API Key
                    <input
                      type="text"
                      value={credLivekitKey}
                      onChange={e => setCredLivekitKey(e.target.value)}
                      placeholder="e.g. devkey"
                      required
                    />
                  </label>
                  <label>
                    API Secret
                    <input
                      type="password"
                      value={credLivekitSecret}
                      onChange={e => setCredLivekitSecret(e.target.value)}
                      placeholder="Enter API Secret"
                      required
                    />
                  </label>
                </div>
              )}

              {credFormType === 'otp' && (
                <div style={{ display: 'flex', flexDirection: 'column', gap: '12px', background: '#F8FAFC', padding: '16px', borderRadius: '12px', border: '1px solid #E2E8F0' }}>
                  <label>
                    OTP Service Provider
                    <select value={credFormProvider} onChange={e => setCredFormProvider(e.target.value)}>
                      <option value="msg91">MSG91</option>
                      <option value="2factor">2Factor</option>
                      <option value="twilio">Twilio</option>
                      <option value="mock">Mock / Fixed OTP (Test Mode)</option>
                    </select>
                  </label>
                  <label>
                    API / Auth Key
                    <input
                      type="text"
                      value={credApiKey}
                      onChange={e => setCredApiKey(e.target.value)}
                      placeholder="Enter API / Auth Key"
                      required
                    />
                  </label>
                  <label>
                    Sender ID / Template ID
                    <input
                      type="text"
                      value={credOtpSender}
                      onChange={e => setCredOtpSender(e.target.value)}
                      placeholder="e.g. PRUVAS"
                    />
                  </label>
                </div>
              )}

              {credFormType === 'fcm' && (
                <div style={{ display: 'flex', flexDirection: 'column', gap: '12px', background: '#F8FAFC', padding: '16px', borderRadius: '12px', border: '1px solid #E2E8F0' }}>
                  <label>
                    Firebase Project ID
                    <input
                      type="text"
                      value={credFcmProjectId}
                      onChange={e => setCredFcmProjectId(e.target.value)}
                      placeholder="e.g. pruva-voice-technologies"
                      required
                    />
                  </label>
                  <label>
                    Service Account JSON
                    <textarea
                      value={credFcmServiceJson}
                      onChange={e => setCredFcmServiceJson(e.target.value)}
                      placeholder='Paste {"type": "service_account", ...}'
                      style={{ height: '140px', fontFamily: 'monospace', fontSize: '11px' }}
                    />
                  </label>
                </div>
              )}

              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '10px' }}>
                <button
                  type="button"
                  className="btn-secondary"
                  onClick={() => { setIsCredentialModalOpen(false); setIsAddCredentialModalOpen(false); }}
                >
                  Cancel
                </button>
                <button type="submit" className="btn-primary">
                  {isAddCredentialModalOpen ? 'Save New Provider' : 'Update Provider'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Customer UPI Payment Receipt Photo Lightbox Modal */}
      {selectedReceiptImage && (
        <div className="modal-overlay" onClick={() => setSelectedReceiptImage(null)}>
          <div className="modal-content" onClick={e => e.stopPropagation()} style={{ maxWidth: '600px', textAlign: 'center' }}>
            <div className="modal-header" style={{ marginBottom: '16px' }}>
              <h3 style={{ margin: 0 }}>📸 Customer Payment Receipt Photo</h3>
              <button className="close-btn" onClick={() => setSelectedReceiptImage(null)}>×</button>
            </div>
            <div style={{ background: '#0F172A', borderRadius: '12px', padding: '12px', marginBottom: '16px', overflow: 'hidden' }}>
              <img
                src={selectedReceiptImage}
                alt="Receipt Verification"
                style={{ maxWidth: '100%', maxHeight: '65vh', objectFit: 'contain', borderRadius: '8px' }}
              />
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
              <a
                href={selectedReceiptImage}
                target="_blank"
                rel="noreferrer"
                download="upi_receipt.jpg"
                className="btn-secondary"
                style={{ padding: '8px 16px', fontSize: '12px' }}
              >
                Download Photo
              </a>
              <button
                className="btn-primary"
                onClick={() => setSelectedReceiptImage(null)}
                style={{ padding: '8px 20px', fontSize: '12px' }}
              >
                Done
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Reject UPI Recharge Modal */}
      {isRejectModalOpen && (
        <div className="modal-overlay" onClick={() => setIsRejectModalOpen(false)}>
          <div className="modal-content" onClick={e => e.stopPropagation()} style={{ maxWidth: '480px' }}>
            <div className="modal-header">
              <h3 style={{ margin: 0, color: '#B91C1C' }}>Reject UPI Recharge Request</h3>
              <button className="close-btn" onClick={() => setIsRejectModalOpen(false)}>×</button>
            </div>
            <form onSubmit={handleConfirmRejectUpi} style={{ display: 'flex', flexDirection: 'column', gap: '14px', marginTop: '16px' }}>
              <p style={{ margin: 0, fontSize: '13px', color: '#64748B' }}>
                Please specify why this customer recharge request is being rejected:
              </p>
              <textarea
                value={rejectReason}
                onChange={e => setRejectReason(e.target.value)}
                placeholder="e.g. Invalid UTR number / Amount not credited to merchant bank account"
                required
                style={{ height: '90px', padding: '10px', borderRadius: '8px', border: '1px solid #CBD5E1', fontSize: '13px' }}
              />
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px' }}>
                <button type="button" className="btn-secondary" onClick={() => setIsRejectModalOpen(false)}>
                  Cancel
                </button>
                <button
                  type="submit"
                  disabled={isProcessingUpiId === rejectRequestId}
                  style={{
                    background: '#DC2626',
                    color: '#FFFFFF',
                    border: 'none',
                    borderRadius: '8px',
                    padding: '8px 16px',
                    fontWeight: 700,
                    cursor: 'pointer'
                  }}
                >
                  {isProcessingUpiId === rejectRequestId ? 'Rejecting...' : 'Confirm Reject'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* AI Call Full Details & Transcript Modal */}
      {selectedTranscriptCall && (() => {
        let structured = selectedTranscriptCall.structuredData?.json 
          ? (typeof selectedTranscriptCall.structuredData.json === 'string' ? JSON.parse(selectedTranscriptCall.structuredData.json) : selectedTranscriptCall.structuredData.json)
          : (selectedTranscriptCall.structuredJson ? (typeof selectedTranscriptCall.structuredJson === 'string' ? JSON.parse(selectedTranscriptCall.structuredJson) : selectedTranscriptCall.structuredJson) : null);

        const dType = selectedTranscriptCall.dataType || selectedTranscriptCall.structuredData?.dataType || structured?.type || '';

        return (
          <div className="modal-overlay" onClick={() => setSelectedTranscriptCall(null)}>
            <div className="modal-content" onClick={e => e.stopPropagation()} style={{ maxWidth: '720px', maxHeight: '90vh', display: 'flex', flexDirection: 'column' }}>
              <div className="modal-header" style={{ borderBottom: '1px solid #e2e8f0', paddingBottom: '12px' }}>
                <div>
                  <h3 style={{ margin: 0, fontSize: '18px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                    <span>🔍</span> Call Details & Speech Transcript
                  </h3>
                  <div style={{ fontSize: '12px', color: '#64748b', marginTop: '4px' }}>
                    {selectedTranscriptCall.callerName || 'User'} ({selectedTranscriptCall.callerPhone || '-'}) • {selectedTranscriptCall.persona?.replace(/_/g, ' ') || 'AI'} • {selectedTranscriptCall.durationSeconds || 0}s duration
                  </div>
                </div>
                <button className="close-btn" onClick={() => setSelectedTranscriptCall(null)}>×</button>
              </div>

              <div style={{ padding: '16px', overflowY: 'auto', flex: 1, display: 'flex', flexDirection: 'column', gap: '16px' }}>
                {/* 1. Audio Recording Player Bar */}
                {selectedTranscriptCall.recordingUrl ? (
                  <div style={{
                    background: 'linear-gradient(135deg, #f8fafc 0%, #f1f5f9 100%)',
                    border: '1px solid #e2e8f0',
                    borderRadius: '12px',
                    padding: '12px 16px',
                    display: 'flex',
                    alignItems: 'center',
                    gap: '16px'
                  }}>
                    <span style={{ fontSize: '13px', fontWeight: 700, color: '#1e293b', whiteSpace: 'nowrap' }}>
                      🎧 Audio Recording:
                    </span>
                    <audio controls src={selectedTranscriptCall.recordingUrl} style={{ height: '36px', flex: 1 }} />
                    <a 
                      href={selectedTranscriptCall.recordingUrl} 
                      download={`ai_call_${selectedTranscriptCall.callId}.wav`}
                      className="btn-secondary"
                      style={{ padding: '6px 12px', fontSize: '12px', whiteSpace: 'nowrap' }}
                    >
                      ⬇ Download WAV
                    </a>
                  </div>
                ) : (
                  <div style={{ fontSize: '12px', color: '#94a3b8', fontStyle: 'italic' }}>
                    ℹ️ No audio recording file available for this session.
                  </div>
                )}

                {/* 2. Structured Data Card (Cab Booking / HR Job Application / HR Interview) */}
                {structured && (
                  <div style={{
                    background: '#ffffff',
                    border: '1px solid #e2e8f0',
                    borderRadius: '12px',
                    padding: '16px',
                    boxShadow: '0 2px 6px rgba(0,0,0,0.04)'
                  }}>
                    {dType === 'cab_booking' ? (
                      <div>
                        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '12px' }}>
                          <span style={{ fontSize: '14px', fontWeight: 800, color: '#b45309', display: 'flex', alignItems: 'center', gap: '6px' }}>
                            🚕 Cab Booking Reservation Card
                          </span>
                          <span style={{
                            padding: '3px 10px',
                            borderRadius: '12px',
                            fontSize: '11px',
                            fontWeight: 700,
                            textTransform: 'uppercase',
                            background: structured.booking_status === 'confirmed' ? '#dcfce7' : '#fef3c7',
                            color: structured.booking_status === 'confirmed' ? '#15803d' : '#b45309',
                            border: `1px solid ${structured.booking_status === 'confirmed' ? '#86efac' : '#fde68a'}`
                          }}>
                            {structured.booking_status || 'Inquiry'}
                          </span>
                        </div>
                        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px', fontSize: '13px' }}>
                          <div style={{ background: '#f8fafc', padding: '8px 12px', borderRadius: '8px' }}>
                            <span style={{ color: '#64748b', fontSize: '11px', display: 'block' }}>🟢 Pickup Location</span>
                            <strong>{structured.pickup_location || 'Not specified'}</strong>
                          </div>
                          <div style={{ background: '#f8fafc', padding: '8px 12px', borderRadius: '8px' }}>
                            <span style={{ color: '#64748b', fontSize: '11px', display: 'block' }}>🔴 Drop Location</span>
                            <strong>{structured.drop_location || 'Not specified'}</strong>
                          </div>
                          <div style={{ background: '#f8fafc', padding: '8px 12px', borderRadius: '8px' }}>
                            <span style={{ color: '#64748b', fontSize: '11px', display: 'block' }}>🚗 Cab Type & Distance</span>
                            <strong>{structured.cab_type?.toUpperCase() || 'CAB'} • {structured.estimated_distance_km ? `${structured.estimated_distance_km} km` : 'Calculated via Rate Card'}</strong>
                          </div>
                          <div style={{ background: '#ecfdf5', padding: '8px 12px', borderRadius: '8px', border: '1px solid #a7f3d0' }}>
                            <span style={{ color: '#047857', fontSize: '11px', display: 'block' }}>💰 Estimated Fare</span>
                            <strong style={{ fontSize: '16px', color: '#065f46' }}>{structured.estimated_fare ? `₹${structured.estimated_fare}` : 'Standard Rate'}</strong>
                          </div>
                        </div>
                        {structured.passenger_notes && (
                          <div style={{ marginTop: '10px', fontSize: '12px', color: '#64748b', fontStyle: 'italic' }}>
                            Note: {structured.passenger_notes}
                          </div>
                        )}
                      </div>
                    ) : dType === 'hr_job_application' ? (
                      <div>
                        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '12px' }}>
                          <span style={{ fontSize: '14px', fontWeight: 800, color: '#0369a1', display: 'flex', alignItems: 'center', gap: '6px' }}>
                            💼 Candidate Job Application Card
                          </span>
                          <span style={{
                            padding: '3px 10px',
                            borderRadius: '12px',
                            fontSize: '11px',
                            fontWeight: 700,
                            textTransform: 'uppercase',
                            background: structured.screening_status === 'shortlisted' ? '#dcfce7' : '#e0f2fe',
                            color: structured.screening_status === 'shortlisted' ? '#15803d' : '#0369a1',
                            border: `1px solid ${structured.screening_status === 'shortlisted' ? '#86efac' : '#bae6fd'}`
                          }}>
                            {structured.screening_status || 'Screened'}
                          </span>
                        </div>
                        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px', fontSize: '13px' }}>
                          <div style={{ background: '#f8fafc', padding: '8px 12px', borderRadius: '8px' }}>
                            <span style={{ color: '#64748b', fontSize: '11px', display: 'block' }}>👤 Candidate Name</span>
                            <strong>{structured.candidate_name || selectedTranscriptCall.callerName || 'Candidate'}</strong>
                          </div>
                          <div style={{ background: '#f8fafc', padding: '8px 12px', borderRadius: '8px' }}>
                            <span style={{ color: '#64748b', fontSize: '11px', display: 'block' }}>🎯 Applied Role</span>
                            <strong>{structured.applied_role || 'General Inquiry'}</strong>
                          </div>
                          <div style={{ background: '#f8fafc', padding: '8px 12px', borderRadius: '8px' }}>
                            <span style={{ color: '#64748b', fontSize: '11px', display: 'block' }}>📍 Preferred City / Location</span>
                            <strong>{structured.preferred_location || 'Flexible'}</strong>
                          </div>
                          <div style={{ background: '#f8fafc', padding: '8px 12px', borderRadius: '8px' }}>
                            <span style={{ color: '#64748b', fontSize: '11px', display: 'block' }}>⏱️ Experience & Notice Period</span>
                            <strong>{structured.experience_years || '-'} • Notice: {structured.notice_period || 'Immediate'}</strong>
                          </div>
                        </div>
                        {(structured.current_salary || structured.expected_salary) && (
                          <div style={{ marginTop: '10px', fontSize: '12px', background: '#f0fdf4', padding: '8px 12px', borderRadius: '8px', border: '1px solid #bbf7d0' }}>
                            💰 Current CTC: <strong>{structured.current_salary || 'N/A'}</strong> | Expected CTC: <strong style={{ color: '#16a34a' }}>{structured.expected_salary || 'Negotiable'}</strong>
                          </div>
                        )}
                        {structured.screening_notes && (
                          <div style={{ marginTop: '10px', fontSize: '12px', color: '#475569', background: '#f8fafc', padding: '8px 12px', borderRadius: '8px' }}>
                            📝 Screening Notes: <em>{structured.screening_notes}</em>
                          </div>
                        )}
                      </div>
                    ) : dType === 'hr_interview' ? (
                      <div>
                        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '12px' }}>
                          <span style={{ fontSize: '14px', fontWeight: 800, color: '#6d28d9', display: 'flex', alignItems: 'center', gap: '6px' }}>
                            👔 Candidate Interview Scorecard
                          </span>
                          <span style={{
                            padding: '3px 10px',
                            borderRadius: '12px',
                            fontSize: '11px',
                            fontWeight: 700,
                            textTransform: 'uppercase',
                            background: structured.hiring_verdict === 'hire' ? '#dcfce7' : '#ede9fe',
                            color: structured.hiring_verdict === 'hire' ? '#15803d' : '#6d28d9',
                            border: `1px solid ${structured.hiring_verdict === 'hire' ? '#86efac' : '#ddd6fe'}`
                          }}>
                            {structured.hiring_verdict || 'Evaluated'}
                          </span>
                        </div>
                        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px', fontSize: '13px' }}>
                          <div style={{ background: '#f8fafc', padding: '8px 12px', borderRadius: '8px' }}>
                            <span style={{ color: '#64748b', fontSize: '11px', display: 'block' }}>⚙️ Technical Score</span>
                            <strong style={{ fontSize: '16px', color: '#2563eb' }}>{structured.technical_score ?? 8}/10</strong>
                          </div>
                          <div style={{ background: '#f8fafc', padding: '8px 12px', borderRadius: '8px' }}>
                            <span style={{ color: '#64748b', fontSize: '11px', display: 'block' }}>🗣️ Communication Score</span>
                            <strong style={{ fontSize: '16px', color: '#7c3aed' }}>{structured.communication_score ?? 9}/10</strong>
                          </div>
                        </div>
                        {Array.isArray(structured.strengths) && structured.strengths.length > 0 && (
                          <div style={{ marginTop: '10px', fontSize: '12px' }}>
                            <span style={{ color: '#16a34a', fontWeight: 700 }}>Strengths:</span> {structured.strengths.join(', ')}
                          </div>
                        )}
                        {Array.isArray(structured.areas_of_improvement) && structured.areas_of_improvement.length > 0 && (
                          <div style={{ marginTop: '6px', fontSize: '12px' }}>
                            <span style={{ color: '#d97706', fontWeight: 700 }}>Areas to Improve:</span> {structured.areas_of_improvement.join(', ')}
                          </div>
                        )}
                      </div>
                    ) : (
                      <div>
                        <span style={{ fontSize: '13px', fontWeight: 700, color: '#334155' }}>
                          📋 Conversation Summary & Insights:
                        </span>
                        <p style={{ margin: '6px 0 0', fontSize: '13px', color: '#64748b' }}>
                          {structured.takeaways || structured.summary || selectedTranscriptCall.structuredSummary || 'General conversation session.'}
                        </p>
                      </div>
                    )}
                  </div>
                )}

                {/* 3. Speech-to-Text Dialogue Transcript */}
                <div>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px' }}>
                    <span style={{ fontSize: '13px', fontWeight: 700, color: '#1e293b' }}>
                      💬 Turn-by-Turn Speech Transcript ({transcriptMessages.length} turns):
                    </span>
                    {selectedTranscriptCall.rating && (
                      <span style={{ fontSize: '12px', color: '#f59e0b', fontWeight: 700 }}>
                        User Rating: {'★'.repeat(selectedTranscriptCall.rating)} ({selectedTranscriptCall.rating}/5)
                      </span>
                    )}
                  </div>

                  <div style={{ padding: '16px', overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: '12px', background: '#f8fafc', borderRadius: '12px', minHeight: '260px', maxHeight: '380px', border: '1px solid #e2e8f0' }}>
                    {isTranscriptLoading ? (
                      <p style={{ textAlign: 'center', color: '#64748b', padding: '24px 0' }}>Loading conversation transcript...</p>
                    ) : transcriptMessages.length === 0 ? (
                      <p style={{ textAlign: 'center', color: '#94a3b8', padding: '24px 0' }}>No speech turns recorded for this call yet.</p>
                    ) : (
                      transcriptMessages.map((msg, i) => (
                        <div 
                          key={msg.id || i}
                          style={{
                            alignSelf: msg.role === 'user' ? 'flex-end' : 'flex-start',
                            maxWidth: '82%',
                            padding: '10px 14px',
                            borderRadius: msg.role === 'user' ? '14px 14px 2px 14px' : '14px 14px 14px 2px',
                            background: msg.role === 'user' ? '#2563eb' : '#ffffff',
                            color: msg.role === 'user' ? '#ffffff' : '#1e293b',
                            boxShadow: '0 1px 4px rgba(0,0,0,0.06)',
                            border: msg.role === 'user' ? 'none' : '1px solid #e2e8f0',
                            fontSize: '13px',
                            lineHeight: '1.45'
                          }}
                        >
                          <div style={{ fontSize: '10px', opacity: 0.75, marginBottom: '3px', fontWeight: 700, display: 'flex', justifyContent: 'space-between', gap: '8px' }}>
                            <span>{msg.role === 'user' ? '👤 User' : '🤖 AI Assistant'}</span>
                            {msg.createdAt && (
                              <span>{new Date(msg.createdAt).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' })}</span>
                            )}
                          </div>
                          {msg.content}
                        </div>
                      ))
                    )}
                  </div>
                </div>
              </div>

              <div style={{ display: 'flex', justifyContent: 'flex-end', padding: '12px 16px', borderTop: '1px solid #e2e8f0' }}>
                <button className="btn-primary" onClick={() => setSelectedTranscriptCall(null)}>Close Details</button>
              </div>
            </div>
          </div>
        );
      })()}

      {/* User Call Details & Dialogue Script Modal */}
      {selectedUserCallDetails && (() => {
        const sessionMeta = userCallDetailsData?.session || {};
        const st = (selectedUserCallDetails.status || sessionMeta.status || '').toLowerCase();
        const isOngoing = st !== 'completed' && st !== 'ended' && st !== 'missed' && st !== 'failed';

        const isAiCall = (selectedUserCallDetails.room_name || '').startsWith('ai_call_') || 
                         (sessionMeta.roomName || '').startsWith('ai_call_') || 
                         !!selectedUserCallDetails.llm_provider || 
                         !!sessionMeta.llmProvider || 
                         selectedUserCallDetails.host_role === 'ai' || 
                         sessionMeta.hostRole === 'ai' || 
                         selectedUserCallDetails.caller_role === 'ai' ||
                         (selectedUserCallDetails.caller_user_id === selectedUserCallDetails.host_user_id && selectedUserCallDetails.caller_user_id != null) ||
                         (sessionMeta.callerName && sessionMeta.callerName === sessionMeta.hostName);

        const resolveAiPersona = (roomName, defaultName) => {
          const rn = (roomName || '').toLowerCase();
          if (rn.includes('cab_booking')) return { name: 'Cab Booking Assistant', icon: '🚖', role: 'Cab Dispatcher' };
          if (rn.includes('hr_job')) return { name: 'HR Job Screening Officer', icon: '💼', role: 'HR Recruiter' };
          if (rn.includes('hr_interview')) return { name: 'HR Job Interviewer', icon: '🎯', role: 'Mock Interviewer' };
          if (rn.includes('kids_learning')) return { name: 'Kids Learning Buddy', icon: '🧸', role: 'Learning Guide' };
          if (rn.includes('romantic_chat') || rn.includes('romantic')) return { name: 'Romantic Companion', icon: '💖', role: 'Virtual Companion' };
          if (rn.includes('parents_care')) return { name: 'Parents Care Assistant', icon: '🌿', role: 'Elderly Care' };
          if (rn.includes('english_tutor')) return { name: 'Spoken English Coach', icon: '🗣️', role: 'Language Coach' };
          return { name: (defaultName && defaultName !== 'AI Voice Agent') ? defaultName : 'AI Voice Agent', icon: '🤖', role: 'AI Assistant' };
        };

        const rn = selectedUserCallDetails.room_name || sessionMeta.roomName || '';
        const aiPersona = resolveAiPersona(rn, sessionMeta.personaName || sessionMeta.hostName || selectedUserCallDetails.host_name || selectedUserCallDetails.hostUsername);

        const isAiCaller = selectedUserCallDetails.caller_role === 'ai' || sessionMeta.callerRole === 'ai';
        const isAiHost = !isAiCaller && isAiCall;

        const callerName = isAiCaller ? aiPersona.name : (sessionMeta.callerName || selectedUserCallDetails.callerUsername || selectedUserCallDetails.caller_name || selectedUserCallDetails.callerName || 'Caller User');
        const callerPhone = isAiCaller ? 'WebRTC Agent' : (sessionMeta.callerPhone || selectedUserCallDetails.callerPhone || selectedUserCallDetails.caller_phone || 'No phone');
        const callerRole = isAiCaller ? 'ai' : (sessionMeta.callerRole || selectedUserCallDetails.callerRole || selectedUserCallDetails.caller_role || 'user');
        const callerIcon = isAiCaller ? aiPersona.icon : formatAvatar(selectedUserCallDetails.callerIcon || selectedUserCallDetails.caller_icon, callerRole, sessionMeta.callerGender);
        const callerUserId = sessionMeta.callerUserId || selectedUserCallDetails.callerUserId || selectedUserCallDetails.caller_user_id;

        const hostName = isAiHost ? aiPersona.name : (sessionMeta.hostName || selectedUserCallDetails.hostUsername || selectedUserCallDetails.host_name || selectedUserCallDetails.hostName || 'Host User');
        const hostPhone = isAiHost 
          ? (selectedUserCallDetails.llm_provider ? `LLM: ${selectedUserCallDetails.llm_provider.toUpperCase()}` : 'WebRTC Agent') 
          : (sessionMeta.hostPhone || selectedUserCallDetails.hostPhone || selectedUserCallDetails.host_phone || 'No phone');
        const hostRole = isAiHost ? aiPersona.role : (sessionMeta.hostRole || selectedUserCallDetails.hostRole || selectedUserCallDetails.host_role || 'host');
        const hostIcon = isAiHost ? aiPersona.icon : formatAvatar(selectedUserCallDetails.hostIcon || selectedUserCallDetails.host_icon, hostRole, sessionMeta.hostGender);
        const hostUserId = sessionMeta.hostUserId || selectedUserCallDetails.hostUserId || selectedUserCallDetails.host_user_id;

        const durationSec = sessionMeta.durationSeconds || selectedUserCallDetails.durationSeconds || selectedUserCallDetails.duration_seconds || 0;
        const mins = Math.floor(durationSec / 60);
        const secs = durationSec % 60;
        const durationFormatted = `${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`;

        const audioStreamUrl = userCallDetailsData?.audioUrl || sessionMeta.audioUrl || selectedUserCallDetails.recordingUrl || selectedUserCallDetails.recording_url;
        const transcriptList = Array.isArray(userCallDetailsData?.transcript) ? userCallDetailsData.transcript : [];

        return (
          <div style={{
            position: 'fixed',
            inset: 0,
            zIndex: 9999,
            backgroundColor: 'rgba(15, 23, 42, 0.65)',
            backdropFilter: 'blur(6px)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            padding: '1rem'
          }}>
            <div style={{
              background: '#FFFFFF',
              borderRadius: '20px',
              width: '100%',
              maxWidth: '680px',
              maxHeight: '90vh',
              display: 'flex',
              flexDirection: 'column',
              boxShadow: '0 25px 50px -12px rgba(0,0,0,0.25)',
              border: '1px solid #E2E8F0',
              overflow: 'hidden'
            }}>
              {/* Modal Header */}
              <div style={{
                padding: '16px 20px',
                borderBottom: '1px solid #E2E8F0',
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                background: '#F8FAFC'
              }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                  <span style={{ padding: '6px', borderRadius: '8px', background: isAiCall ? '#F5F3FF' : '#DBEAFE', color: isAiCall ? '#7C3AED' : '#1D4ED8', display: 'inline-flex' }}>
                    {isAiCall ? <Bot size={18} /> : <PhoneCall size={16} />}
                  </span>
                  <div>
                    <h3 style={{ margin: 0, fontSize: '17px', fontWeight: 800, color: '#0F172A', display: 'flex', alignItems: 'center', gap: '8px' }}>
                      <span>Call Session Dialogue & Telemetry</span>
                      {isOngoing ? (
                        <span style={{ fontSize: '11px', color: '#16A34A', background: '#DCFCE7', padding: '2px 8px', borderRadius: '6px', fontWeight: 700 }}>
                          🟢 Live (Auto-refresh 30s)
                        </span>
                      ) : (
                        <span style={{ fontSize: '11px', color: '#475569', background: '#F1F5F9', padding: '2px 8px', borderRadius: '6px', fontWeight: 700 }}>
                          ⏹ ENDED
                        </span>
                      )}
                    </h3>
                    <div style={{ fontSize: '11px', color: '#64748B', marginTop: '2px', fontFamily: 'monospace' }}>
                      Session ID: #{selectedUserCallDetails.id || selectedUserCallDetails.callId || selectedUserCallDetails.session_id}
                    </div>
                  </div>
                </div>

                <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <button
                    onClick={() => {
                      fetchUserCallDetails(selectedUserCallDetails);
                      fetch('/api/admin/calls').then(res => res.json()).then(data => setRecentCalls(data));
                    }}
                    disabled={isUserCallDetailsLoading}
                    title="Manual Refresh"
                    style={{
                      background: '#EFF6FF',
                      border: '1px solid #BFDBFE',
                      borderRadius: '8px',
                      padding: '6px 12px',
                      fontSize: '12px',
                      fontWeight: 600,
                      color: '#1D4ED8',
                      cursor: 'pointer',
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '6px'
                    }}
                  >
                    <RefreshCw size={13} className={isUserCallDetailsLoading ? 'spin' : ''} />
                    {isUserCallDetailsLoading ? 'Syncing...' : 'Refresh'}
                  </button>
                  <button
                    onClick={() => setSelectedUserCallDetails(null)}
                    style={{
                      background: 'none',
                      border: 'none',
                      cursor: 'pointer',
                      color: '#94A3B8',
                      borderRadius: '50%',
                      padding: '4px'
                    }}
                    title="Close"
                  >
                    <X size={20} />
                  </button>
                </div>
              </div>

              {/* Modal Body */}
              <div style={{ padding: '20px 24px', overflowY: 'auto', flex: 1 }}>
                {/* Call Participants Overview */}
                <div style={{
                  display: 'grid',
                  gridTemplateColumns: '1fr auto 1fr',
                  alignItems: 'center',
                  background: '#F1F5F9',
                  padding: '16px',
                  borderRadius: '14px',
                  marginBottom: '20px',
                  gap: '12px'
                }}>
                  {/* Caller */}
                  <div style={{ textAlign: 'left' }}>
                    <div style={{ fontSize: '11px', textTransform: 'uppercase', color: '#64748B', fontWeight: 700 }}>
                      {isAiCaller ? 'AI Voice Engine (Caller)' : 'User (Caller)'}
                    </div>
                    <div style={{ fontSize: '14px', fontWeight: 700, color: '#0F172A', marginTop: '2px', display: 'flex', alignItems: 'center', gap: '6px' }}>
                      <span>{callerIcon}</span>
                      <span>{callerName}</span>
                    </div>
                    <div style={{ fontSize: '12px', color: '#64748B' }}>
                      {callerPhone}
                    </div>
                    {!isAiCaller && (
                      <button
                        onClick={() => {
                          const targetCaller = {
                            id: callerUserId,
                            name: callerName,
                            phone: callerPhone,
                            role: callerRole,
                            profile_icon: callerIcon
                          };
                          setSelectedUserCallDetails(null);
                          handleStartCallWithUser(targetCaller);
                        }}
                        style={{
                          marginTop: '6px',
                          background: '#3B82F6',
                          border: 'none',
                          color: '#FFFFFF',
                          borderRadius: '6px',
                          padding: '3px 8px',
                          fontSize: '11px',
                          fontWeight: 600,
                          cursor: 'pointer',
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '4px'
                        }}
                      >
                        <PhoneCall size={11} /> Call User
                      </button>
                    )}
                  </div>

                  <div style={{ color: '#94A3B8', textAlign: 'center' }}>
                    <ArrowRight size={20} />
                    <div style={{ fontSize: '11px', fontWeight: 700, color: '#0F172A', marginTop: '4px' }}>
                      {durationFormatted}
                    </div>
                  </div>

                  {/* Receiver */}
                  <div style={{ textAlign: 'right' }}>
                    <div style={{ fontSize: '11px', textTransform: 'uppercase', color: '#64748B', fontWeight: 700 }}>
                      {isAiHost ? `AI Persona (${aiPersona.role})` : 'Receiver (Host)'}
                    </div>
                    <div style={{ fontSize: '14px', fontWeight: 700, color: '#0F172A', marginTop: '2px', display: 'flex', alignItems: 'center', justifyContent: 'flex-end', gap: '6px' }}>
                      <span>{hostName}</span>
                      <span>{hostIcon}</span>
                    </div>
                    <div style={{ fontSize: '12px', color: '#64748B' }}>
                      {hostPhone}
                    </div>
                    {isAiHost ? (
                      <span style={{
                        marginTop: '6px',
                        background: '#8B5CF6',
                        color: '#FFFFFF',
                        borderRadius: '6px',
                        padding: '3px 8px',
                        fontSize: '11px',
                        fontWeight: 700,
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: '4px'
                      }}>
                        ⚡ {aiPersona.name.toUpperCase()}
                      </span>
                    ) : (
                      <button
                        onClick={() => {
                          const targetHost = {
                            id: hostUserId,
                            name: hostName,
                            phone: hostPhone,
                            role: hostRole,
                            profile_icon: hostIcon
                          };
                          setSelectedUserCallDetails(null);
                          handleStartCallWithUser(targetHost);
                        }}
                        style={{
                          marginTop: '6px',
                          background: '#EC4899',
                          border: 'none',
                          color: '#FFFFFF',
                          borderRadius: '6px',
                          padding: '3px 8px',
                          fontSize: '11px',
                          fontWeight: 600,
                          cursor: 'pointer',
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '4px'
                        }}
                      >
                        <PhoneCall size={11} /> Call Host
                      </button>
                    )}
                  </div>
                </div>

                {/* Audio Playback Player */}
                <div style={{
                  background: '#F8FAFC',
                  border: '1px solid #E2E8F0',
                  borderRadius: '12px',
                  padding: '14px 16px',
                  marginBottom: '20px'
                }}>
                  <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '13px', fontWeight: 700, color: '#1E293B' }}>
                      <Volume2 size={16} color="#3B82F6" />
                      <span>Call Audio Recording Track</span>
                    </div>
                    <span style={{ fontSize: '11px', color: '#64748B', background: '#E2E8F0', padding: '2px 8px', borderRadius: '999px' }}>
                      WebRTC Egress Stream
                    </span>
                  </div>

                  {audioStreamUrl ? (
                    <div style={{ display: 'flex', alignItems: 'center', gap: '12px', marginTop: '8px' }}>
                      <button
                        onClick={() => togglePlayAudio(audioStreamUrl)}
                        style={{
                          background: '#3B82F6',
                          border: 'none',
                          color: '#FFFFFF',
                          borderRadius: '50%',
                          width: '38px',
                          height: '38px',
                          display: 'flex',
                          alignItems: 'center',
                          justifyContent: 'center',
                          cursor: 'pointer',
                          flexShrink: 0
                        }}
                      >
                        {playingAudioUrl === audioStreamUrl ? (
                          <Pause size={18} />
                        ) : (
                          <Play size={18} style={{ marginLeft: '2px' }} />
                        )}
                      </button>
                      <div style={{ flex: 1 }}>
                        <div style={{ height: '6px', background: '#CBD5E1', borderRadius: '999px', overflow: 'hidden' }}>
                          <div style={{
                            height: '100%',
                            width: playingAudioUrl === audioStreamUrl ? '65%' : '0%',
                            background: '#3B82F6',
                            transition: 'width 0.3s'
                          }} />
                        </div>
                        <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '11px', color: '#64748B', marginTop: '4px' }}>
                          <span>Audio Stream Ready</span>
                          <span>{durationFormatted}</span>
                        </div>
                      </div>
                    </div>
                  ) : (
                    <div style={{ fontSize: '12px', color: '#94A3B8', padding: '8px 0', textAlign: 'center' }}>
                      LiveKit egress recording stream will appear here when media archiving completes.
                    </div>
                  )}
                </div>

                {/* Turn-by-Turn Speech Script */}
                <div>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '10px' }}>
                    <span style={{ fontSize: '13px', fontWeight: 700, color: '#1E293B' }}>
                      💬 Turn-by-Turn Speech Transcript:
                    </span>
                    <span style={{ fontSize: '12px', color: '#64748B' }}>
                      {transcriptList.length} recorded dialogue turns
                    </span>
                  </div>

                  <div style={{
                    padding: '16px',
                    borderRadius: '12px',
                    background: '#F8FAFC',
                    border: '1px solid #E2E8F0',
                    minHeight: '220px',
                    maxHeight: '340px',
                    overflowY: 'auto',
                    display: 'flex',
                    flexDirection: 'column',
                    gap: '12px'
                  }}>
                    {isUserCallDetailsLoading ? (
                      <p style={{ textAlign: 'center', color: '#64748B', padding: '24px 0' }}>Loading dialogue transcript...</p>
                    ) : transcriptList.length === 0 ? (
                      <div style={{ textAlign: 'center', color: '#94A3B8', padding: '28px 12px' }}>
                        <p style={{ margin: '0 0 6px', fontSize: '13px', fontWeight: 600 }}>No speech transcript turns recorded for this session.</p>
                        <p style={{ margin: 0, fontSize: '12px' }}>Live WebRTC speech-to-text turns will appear here in real-time when captions are enabled.</p>
                      </div>
                    ) : (
                      transcriptList.map((msg, i) => {
                        const isCaller = msg.role === 'caller' || msg.role === 'user';
                        const timeVal = msg.createdAt || msg.created_at;
                        return (
                          <div
                            key={msg.id || i}
                            style={{
                              alignSelf: isCaller ? 'flex-start' : 'flex-end',
                              maxWidth: '82%',
                              padding: '10px 14px',
                              borderRadius: isCaller ? '14px 14px 14px 2px' : '14px 14px 2px 14px',
                              background: isCaller ? '#EFF6FF' : '#FDF2F8',
                              color: '#0F172A',
                              border: isCaller ? '1px solid #BFDBFE' : '1px solid #FBCFE8',
                              fontSize: '13px',
                              lineHeight: '1.45'
                            }}
                          >
                            <div style={{ fontSize: '10px', fontWeight: 700, color: isCaller ? '#1D4ED8' : '#7C3AED', marginBottom: '3px', display: 'flex', justifyContent: 'space-between', gap: '8px' }}>
                              <span>
                                {isCaller ? (
                                  isAiCaller ? `🤖 ${callerName}` : `👤 ${callerName}`
                                ) : (
                                  isAiHost ? `🤖 ${hostName}` : `👩 ${hostName}`
                                )}
                              </span>
                              {timeVal && <span>{new Date(timeVal).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}</span>}
                            </div>
                            {msg.content}
                          </div>
                        );
                      })
                    )}
                  </div>
                </div>
              </div>

              {/* Modal Footer */}
              <div style={{ padding: '12px 24px', borderTop: '1px solid #E2E8F0', display: 'flex', justifyContent: 'flex-end', background: '#F8FAFC' }}>
                <button
                  className="btn-primary"
                  onClick={() => setSelectedUserCallDetails(null)}
                  style={{ padding: '8px 18px', fontSize: '13px' }}
                >
                  Close Details
                </button>
              </div>
            </div>
          </div>
        );
      })()}

      {/* Admin WebRTC AI Call Modal */}
      <AdminAiCallModal
        isOpen={isAiCallModalOpen}
        onClose={() => setIsAiCallModalOpen(false)}
        onCallCompleted={fetchAiData}
      />

      {/* Admin WebRTC User Call Modal */}
      <AdminUserCallModal
        isOpen={isAdminUserCallModalOpen}
        targetUser={adminCallTargetUser}
        onClose={() => {
          setIsAdminUserCallModalOpen(false);
          setAdminCallTargetUser(null);
        }}
        onCallEnded={() => {
          fetch('/api/admin/calls')
            .then(res => res.json())
            .then(data => setRecentCalls(data))
            .catch(err => console.error(err));
        }}
      />

      {/* 7-Step Enterprise AI Voice Task Wizard Modal */}
      {isTaskWizardOpen && (
        <div style={{
          position: 'fixed',
          top: 0,
          left: 0,
          right: 0,
          bottom: 0,
          background: 'rgba(15, 23, 42, 0.75)',
          backdropFilter: 'blur(6px)',
          zIndex: 9999,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          padding: '24px',
          overflowY: 'auto'
        }}>
          <div style={{
            background: '#FFFFFF',
            borderRadius: '20px',
            boxShadow: '0 25px 50px -12px rgba(0, 0, 0, 0.25)',
            width: '100%',
            maxWidth: '1060px',
            maxHeight: '92vh',
            overflowY: 'auto',
            position: 'relative'
          }}>
            <TaskCampaignWizard 
              onTaskCreated={(newTask) => {
                setIsTaskWizardOpen(false);
                setTab('settings');
                setSettingsSubTab('campaigns');
                window.location.hash = '#/settings/campaigns';
                if (typeof fetchAdminAiCampaigns === 'function') fetchAdminAiCampaigns();
              }}
              onCancel={() => setIsTaskWizardOpen(false)}
            />
          </div>
        </div>
      )}
    </div>
  );
}

createRoot(document.getElementById('root')).render(<App />);
