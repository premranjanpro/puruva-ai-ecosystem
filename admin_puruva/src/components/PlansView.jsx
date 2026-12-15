import React from 'react';
import { Plus } from 'lucide-react';

export default function PlansView({
  planSubTab,
  categories,
  handleOpenCategoryAdd,
  handleOpenCategoryEdit,
  handleDeleteCategory,
  campaignsList,
  handleOpenCampaignAdd,
  setSelectedCampaignLogs,
  setIsLogsModalOpen,
  handleOpenCampaignEdit,
  handleDeleteCampaign,
  dashboardCampaignsList,
  handleOpenDashboardCampaignAdd,
  handleOpenDashboardCampaignEdit,
  handleDeleteDashboardCampaign,
}) {
  return (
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
                    <td style={{ textTransform: 'capitalize' }}>{c.category_type || 'Social'}</td>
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
          <p style={{ color: '#64748b', fontSize: '13px', marginBottom: '20px' }}>Create, update, and schedule push campaigns to trigger instant FCM marketing broadcasts.</p>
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
          <p style={{ color: '#64748b', fontSize: '13px', marginBottom: '20px' }}>Create and schedule campaigns displayed as banners directly on the user's dashboard app.</p>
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
  );
}
