'use strict';

(() => {
  const transcript = document.getElementById('transcript');
  const questionInput = document.getElementById('question');
  const sendButton = document.getElementById('send');
  const sendIcon = document.getElementById('sendIcon');
  const typing = document.getElementById('typing');
  const typingLabel = document.getElementById('typingLabel');
  const remainingBadge = document.getElementById('remainingBadge');

  const banner = document.getElementById('banner');
  const bannerIcon = document.getElementById('bannerIcon');
  const bannerTitle = document.getElementById('bannerTitle');
  const bannerDetail = document.getElementById('bannerDetail');
  const bannerAction = document.getElementById('bannerAction');

  const configModal = document.getElementById('configModal');
  const apiKeyInput = document.getElementById('apiKey');
  const configPath = document.getElementById('configPath');
  const configError = document.getElementById('configError');
  const saveConfigButton = document.getElementById('saveConfig');
  const cancelConfigButton = document.getElementById('cancelConfig');
  const openConfigButton = document.getElementById('openConfig');

  const API = window.chatAPI;

  const state = {
    remaining: 0,
    hasKey: false,
    configPath: '',
    model: 'deepseek-flash',
    baseURL: 'https://api.deepseek.com',
    name: '小鲸',
    avatar: '',
    sending: false,
    error: '',
    history: [],
    modalMode: 'key'
  };

  const welcome = '打工人，今天想聊点什么？喂我白米饭，心情好的话会给你加 0～2 次 AI 对话额度。';

  function escapeText(text) {
    return String(text == null ? '' : text);
  }

  function addMessage(role, text) {
    const row = document.createElement('div');
    row.className = `message ${role}`;

    if (role === 'assistant') {
      const avatar = document.createElement('img');
      avatar.className = 'avatar message-avatar';
      avatar.src = state.avatar || 'avatar.png';
      avatar.alt = '';
      row.appendChild(avatar);
    }

    const bubble = document.createElement('div');
    bubble.className = 'bubble';
    bubble.textContent = escapeText(text);
    row.appendChild(bubble);
    transcript.appendChild(row);
    scrollToBottom();
    return row;
  }

  function scrollToBottom() {
    requestAnimationFrame(() => {
      transcript.scrollTop = transcript.scrollHeight;
    });
  }

  function applyPersonalization(name, avatar) {
    if (typeof name === 'string' && name.trim()) {
      state.name = name.trim();
      const nameElement = document.querySelector('.identity .name');
      if (nameElement) nameElement.textContent = state.name;
      if (typingLabel) typingLabel.textContent = `${state.name}正在海里思考……`;
      questionInput.placeholder = `问问${state.name}……`;
      document.title = `${state.name} · DeepSeek AI 对话`;
    }
    if (typeof avatar === 'string') state.avatar = avatar;
    const source = state.avatar || 'avatar.png';
    for (const image of document.querySelectorAll('img.avatar')) {
      image.src = source;
    }
  }

  function updateSendState() {
    const hasQuestion = questionInput.value.trim().length > 0;
    sendButton.disabled = state.sending || !state.hasKey || state.remaining <= 0 || !hasQuestion;
    sendIcon.textContent = state.sending ? '…' : '➤';
    questionInput.disabled = state.sending || !state.hasKey;
  }

  function renderBadge() {
    remainingBadge.textContent = `剩余 ${state.remaining} 次`;
    remainingBadge.classList.toggle('empty', state.remaining <= 0);
  }

  function hideBanner() {
    banner.classList.add('hidden');
    bannerAction.onclick = null;
  }

  function showBanner(type, title, detail, actionTitle, action) {
    banner.classList.remove('hidden');
    banner.classList.toggle('error', type === 'error');
    bannerIcon.textContent = type === 'error' ? '!' : 'i';
    bannerTitle.textContent = title;
    bannerDetail.textContent = detail;
    bannerAction.textContent = actionTitle;
    bannerAction.classList.toggle('hidden', !actionTitle);
    bannerAction.onclick = action || null;
  }

  function renderBanner() {
    if (!state.hasKey) {
      showBanner(
        'info',
        '还没有配置 DeepSeek API Key',
        '密钥只保存在本机，不会进入 Git。',
        '配置 API Key',
        openConfigModal
      );
      return;
    }
    if (state.remaining <= 0) {
      showBanner(
        'info',
        '对话次数用完了',
        '喂一碗白米饭，心情好会随机增加 0～2 次。',
        '去喂饭',
        requestFeed
      );
      return;
    }
    if (state.error) {
      showBanner('error', '这次没有问成', state.error, '', null);
      return;
    }
    hideBanner();
  }

  function renderAll() {
    renderBadge();
    renderBanner();
    updateSendState();
  }

  function applyState(next) {
    if (!next) return;
    if (Number.isFinite(next.remaining)) state.remaining = next.remaining;
    if (typeof next.hasKey === 'boolean') state.hasKey = next.hasKey;
    if (next.configPath) state.configPath = next.configPath;
    if (next.model) state.model = next.model;
    if (next.baseURL) state.baseURL = next.baseURL;
    applyPersonalization(next.name, next.avatar);
    configPath.textContent = state.configPath || '%APPDATA%\\ClaudePet\\config.json';
    renderAll();
  }

  async function init() {
    addMessage('assistant', welcome);
    try {
      const current = await API.getState();
      applyState(current);
    } catch (error) {
      state.error = error && error.message ? error.message : String(error);
      renderAll();
    }
    updateSendState();
    questionInput.focus();
  }

  async function sendQuestion() {
    const text = questionInput.value.trim();
    if (!text || state.sending) return;
    if (!state.hasKey) {
      openConfigModal();
      return;
    }
    if (state.remaining <= 0) {
      state.error = '';
      renderBanner();
      return;
    }

    state.sending = true;
    state.error = '';
    addMessage('user', text);
    questionInput.value = '';
    typing.classList.remove('hidden');
    updateSendState();
    renderBanner();

    try {
      const result = await API.send({
        question: text,
        history: state.history
      });
      if (result && result.ok) {
        addMessage('assistant', result.answer);
        state.history.push({ role: 'user', content: text });
        state.history.push({ role: 'assistant', content: result.answer });
        if (state.history.length > 16) {
          state.history = state.history.slice(-16);
        }
        state.error = '';
      } else {
        state.error = (result && result.error) || '请求失败，再试一次吧。';
      }
      applyState(result);
    } catch (error) {
      state.error = error && error.message ? error.message : String(error);
    } finally {
      state.sending = false;
      typing.classList.add('hidden');
      updateSendState();
      renderBanner();
      scrollToBottom();
      questionInput.focus();
    }
  }

  function openConfigModal() {
    state.modalMode = 'key';
    apiKeyInput.value = '';
    configError.classList.add('hidden');
    configPath.textContent = state.configPath || '%APPDATA%\\ClaudePet\\config.json';
    configModal.classList.remove('hidden');
    requestAnimationFrame(() => apiKeyInput.focus());
  }

  function closeConfigModal() {
    configModal.classList.add('hidden');
    apiKeyInput.value = '';
    configError.classList.add('hidden');
    questionInput.focus();
  }

  async function saveConfigKey() {
    const key = apiKeyInput.value.trim();
    if (!key) {
      configError.textContent = '请先粘贴 API Key。';
      configError.classList.remove('hidden');
      return;
    }
    saveConfigButton.disabled = true;
    try {
      const result = await API.saveKey(key);
      if (!result || !result.ok) {
        configError.textContent = (result && result.error) || '保存失败。';
        configError.classList.remove('hidden');
        return;
      }
      state.hasKey = !!result.hasKey;
      if (result.configPath) state.configPath = result.configPath;
      closeConfigModal();
      state.error = '';
      applyState(result);
      const fresh = await API.getState();
      applyState(fresh);
    } catch (error) {
      configError.textContent = error && error.message ? error.message : String(error);
      configError.classList.remove('hidden');
    } finally {
      saveConfigButton.disabled = false;
    }
  }

  function requestFeed() {
    try {
      API.requestFeed();
      state.error = '';
      renderBanner();
    } catch (error) {
      state.error = '打开喂饭失败，请从右键菜单喂我。';
      renderBanner();
    }
  }

  sendButton.addEventListener('click', sendQuestion);
  questionInput.addEventListener('input', updateSendState);
  questionInput.addEventListener('keydown', (event) => {
    if (event.key === 'Enter' && !event.isComposing) {
      event.preventDefault();
      sendQuestion();
    }
  });

  saveConfigButton.addEventListener('click', saveConfigKey);
  cancelConfigButton.addEventListener('click', closeConfigModal);
  openConfigButton.addEventListener('click', async () => {
    try {
      const result = await API.openConfigFile();
      if (result && !result.ok) {
        configError.textContent = result.error || '打开配置文件失败。';
        configError.classList.remove('hidden');
      }
    } catch (error) {
      configError.textContent = error && error.message ? error.message : String(error);
      configError.classList.remove('hidden');
    }
  });

  configModal.addEventListener('click', (event) => {
    if (event.target === configModal) closeConfigModal();
  });
  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && !configModal.classList.contains('hidden')) {
      closeConfigModal();
    }
  });

  API.onQuota((data) => {
    if (!data) return;
    state.remaining = Number.isFinite(data.remaining) ? data.remaining : state.remaining;
    if (typeof data.hasKey === 'boolean') state.hasKey = data.hasKey;
    renderAll();
  });

  API.onConfigChanged((data) => {
    if (!data) return;
    if (typeof data.hasKey === 'boolean') state.hasKey = data.hasKey;
    if (data.configPath) state.configPath = data.configPath;
    state.error = '';
    applyState(data);
  });

  API.onOpenConfig(() => {
    openConfigModal();
  });

  API.onPersonalization((data) => {
    if (!data) return;
    applyPersonalization(data.name, data.avatar);
  });

  init();
})();
