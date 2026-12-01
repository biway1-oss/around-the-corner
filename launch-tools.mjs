const byId = id => document.getElementById(id);

function element(tag, text) {
  const node = document.createElement(tag);
  node.textContent = text;
  return node;
}

export function attachLaunchTools(db) {
  let userId;
  let providerMode = false;
  let notificationRequest = 0;
  const bell = byId('notificationToggle');
  const panel = byId('notificationPanel');
  const badge = byId('notificationCount');
  const items = byId('notificationItems');
  const markRead = byId('markNotificationsRead');
  const admin = byId('atcAdmin');
  const verification = byId('atcVerification');
  const credentialForm = byId('atcVerificationForm');
  const referralStatus = byId('atcReferralStatus');

  const referral = new URL(location.href).searchParams.get('ref');
  if (/^[a-f0-9]{32}$/i.test(referral ?? '')) byId('atcReferralCode').value = referral;

  function setBadge(unread) {
    badge.textContent = String(unread);
    badge.hidden = unread === 0;
    bell.setAttribute('aria-label', unread ? `Notifications, ${unread} unread` : 'Notifications');
    markRead.hidden = unread === 0;
  }

  async function loadNotifications() {
    const account = userId;
    const request = ++notificationRequest;
    if (!account) {
      items.replaceChildren();
      setBadge(0);
      byId('atcBellStatus').textContent = 'Sign in to view your notifications.';
      return;
    }
    const [recent, unread] = await Promise.all([
      db.from('atc_job_notifications').select('kind,title,body,read_at').eq('recipient_id', account)
        .order('created_at', { ascending: false }).limit(20),
      db.from('atc_job_notifications').select('id', { count: 'exact', head: true })
        .eq('recipient_id', account).is('read_at', null),
    ]);
    if (request !== notificationRequest || account !== userId) return;
    if (recent.error || unread.error) {
      byId('atcBellStatus').textContent = 'Notifications are temporarily unavailable.';
      return;
    }
    setBadge(unread.count ?? 0);
    byId('atcBellStatus').textContent = recent.data.length ? '' : 'No notifications yet.';
    items.replaceChildren(...recent.data.map(notice => {
      const card = element('div', '');
      card.className = 'notification-item' + (notice.read_at ? '' : ' unread');
      card.append(element('strong', notice.title), element('p', notice.body));
      if (['message', 'quote_received', 'quote_decided'].includes(notice.kind)) {
        const link = element('a', 'Open Messages & quotes');
        link.href = '#v11LiveInbox';
        link.addEventListener('click', () => setPanel(false));
        card.append(link);
      }
      return card;
    }));
  }

  function setPanel(open) {
    panel.hidden = !open;
    bell.setAttribute('aria-expanded', String(open));
  }

  bell.addEventListener('click', () => {
    setPanel(panel.hidden);
    if (!panel.hidden) void loadNotifications();
  });
  document.addEventListener('click', event => {
    if (!event.target.closest('.notification-wrap')) setPanel(false);
  });
  document.addEventListener('keydown', event => {
    if (event.key === 'Escape' && !panel.hidden) {
      setPanel(false);
      bell.focus();
    }
  });
  markRead.addEventListener('click', async () => {
    markRead.disabled = true;
    const { error } = await db.rpc('atc_mark_all_notifications_read');
    markRead.disabled = false;
    if (error) byId('atcBellStatus').textContent = error.message;
    else void loadNotifications();
  });

  async function loadVerification() {
    verification.hidden = !userId || !providerMode;
    if (verification.hidden) return;
    const account = userId;
    const { data, error } = await db.from('atc_provider_verifications')
      .select('status').eq('provider_id', account).maybeSingle();
    if (userId !== account) return;
    byId('atcVerificationStatus').textContent = error?.message ?? ({
      pending: 'Your credentials are awaiting review.',
      verified: 'Your credentials have been reviewed and approved.',
      declined: 'Your request was declined. You can submit updated credentials.',
    }[data?.status] ?? 'Request a review of your business or trade credentials.');
    credentialForm.hidden = Boolean(error) || ['pending', 'verified'].includes(data?.status);
  }

  async function loadAdmin() {
    const account = userId;
    if (!account) return;
    const status = byId('atcAdminStatus');
    const queue = byId('atcAdminQueue');
    const { data, error } = await db.rpc('atc_admin_snapshot');
    if (userId !== account) return;
    if (error) {
      queue.replaceChildren();
      status.textContent = error.message;
      return;
    }
    status.textContent = '';
    const counts = Object.entries(data.jobs).map(([label, count]) => `${label}: ${count}`);
    queue.replaceChildren(
      element('p', counts.length ? counts.join(' · ') : 'No jobs'),
      element('p', `${data.referrals} referrals · ${data.test_payments} simulated payments`),
      element('h3', 'Pending provider reviews'),
    );
    if (!data.verification_queue.length) queue.append(element('p', 'No requests to review.'));
    for (const request of data.verification_queue) {
      const card = element('article', '');
      card.className = 'tile';
      card.append(element('strong', request.business_name), element('p', request.service),
        element('p', request.credential_reference));
      for (const [label, approve] of [['Approve', true], ['Decline', false]]) {
        const button = element('button', label);
        button.type = 'button';
        button.className = 'btn secondary';
        button.addEventListener('click', async () => {
          if (!window.confirm(`${label} verification for ${request.business_name}?`)) return;
          const buttons = card.querySelectorAll('button');
          buttons.forEach(control => { control.disabled = true; });
          const result = await db.rpc('atc_review_verification', {
            p_provider: request.provider_id, p_approve: approve,
          });
          if (userId !== account) return;
          if (result.error) {
            status.textContent = result.error.message;
            buttons.forEach(control => { control.disabled = false; });
          } else await loadAdmin();
        });
        card.append(button);
      }
      queue.append(card);
    }
  }

  function submit(form, action) {
    form.addEventListener('submit', async event => {
      event.preventDefault();
      const account = userId;
      const button = form.querySelector('button');
      button.disabled = true;
      try { await action(account); } finally { button.disabled = false; }
    });
  }

  submit(credentialForm, async account => {
    const { error } = await db.rpc('atc_request_verification', {
      p_business: byId('atcBusiness').value,
      p_service: byId('atcTrade').value,
      p_credential: byId('atcCredential').value,
    });
    if (account !== userId) return;
    if (error) byId('atcVerificationStatus').textContent = error.message;
    else {
      credentialForm.reset();
      await loadVerification();
    }
  });

  byId('atcReferralLink').addEventListener('click', async () => {
    const account = userId;
    const { data, error } = await db.rpc('atc_get_referral_code');
    if (account !== userId) return;
    if (error) referralStatus.textContent = error.message;
    else {
      const url = new URL(location.pathname, location.origin);
      url.searchParams.set('ref', data);
      const input = byId('atcShareLink');
      input.value = url.href;
      input.focus();
      input.select();
      referralStatus.textContent = 'Your invitation link is ready to copy.';
    }
  });

  const referralForm = byId('atcReferralForm');
  submit(referralForm, async account => {
    const { error } = await db.rpc('atc_claim_referral', { p_code: byId('atcReferralCode').value });
    if (account !== userId) return;
    referralStatus.textContent = error?.message ?? 'Referral recorded.';
    if (!error) referralForm.reset();
  });

  byId('atcAdminRefresh').addEventListener('click', loadAdmin);
  admin.addEventListener('toggle', () => { if (admin.open && !admin.hidden) void loadAdmin(); });
  document.addEventListener('atc-v19-role', event => {
    providerMode = event.detail.role === 'provider';
    void loadVerification();
  });

  async function setAccount(account) {
    if (userId === account) return;
    userId = account;
    items.replaceChildren();
    setBadge(0);
    admin.hidden = true;
    byId('atcAdminQueue').replaceChildren();
    byId('atcAdminStatus').textContent = '';
    byId('atcShareLink').value = '';
    referralStatus.textContent = '';
    credentialForm.reset();
    byId('atcVerificationStatus').textContent = '';
    void loadVerification();
    void loadNotifications();
    if (!account) return;
    const { data } = await db.rpc('atc_is_marketplace_admin');
    if (account === userId) {
      admin.hidden = data !== true;
      if (data && admin.open) void loadAdmin();
    }
  }

  void db.auth.getUser().then(({ data }) => setAccount(data?.user?.id ?? null));
  db.auth.onAuthStateChange((_event, session) => {
    setTimeout(() => void setAccount(session?.user?.id ?? null), 0);
  });
  setInterval(() => { if (!document.hidden && userId) void loadNotifications(); }, 30000);
}
