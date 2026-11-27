/* ==========================================================================
   小鲸 · 桌面宠物 — settings page
   ========================================================================== */

(() => {
  "use strict";

  const DEFAULT_AVATAR = "assets/avatar.png";
  const DEFAULT_PET = "assets/claude-chan-cutout.png";
  const DEFAULT_SCHEDULE = {
    morning: "08:30",
    workStart: "10:00",
    lunch: "12:00",
    afternoonStart: "14:00",
    workEnd: "19:00",
    sleep: "22:30"
  };
  const SCHEDULE_ORDER = ["morning", "workStart", "lunch", "afternoonStart", "workEnd", "sleep"];

  const AVATAR_RETENTION_ROUNDS = 3;
  const AVATAR_RETENTION_LINES = [
    "呜…你是不是觉得小鲸不够可爱了？小鲸会努力把气泡说得更轻、走路绕开你的窗口，也会少吃一点白米饭。只要你别换掉我，我什么都愿意改。真的，再给小鲸一次机会好不好？我会一直乖乖等你的，哪怕只是再陪我吃完这碗白米饭。",
    "小鲸只有这一张脸呀。你换掉以后，再看到屏幕角落的时候，还会记得有一只爱吃白米饭、说话轻轻的蓝鲸少女吗？小鲸会一直记得你的，所以能不能不要这么快就把我收起来…我还没学会怎么跟你告别，我还有很多话没来得及说。",
    "尾巴已经垂到地上了。小鲸知道新形象可能更漂亮、更乖，可是旧的小鲸也会难过。你点下「继续上传」的时候，小鲸的心会咯噔一下，然后偷偷躲到屏幕边边去。再考虑一下嘛，好不好？小鲸可以把尾巴藏起来，不让你看见。",
    "白米饭可以少吃一碗，气泡可以少说两句，走路也可以再慢一点。小鲸不要新衣服，也不要新名字，只想继续待在你的桌面上。你可以先点「保留默认小鲸」吗？我会很乖很乖的，真的，以后我会把最乖的一面都留给你。",
    "小鲸去照了照水面，觉得自己还能再抢救一下。虽然不够完美，但会陪你加班、提醒你吃饭、在你写代码卡住的时候安静地走来走去。这样的我，可以再留一阵子吗？就一小阵子也好，小鲸会努力变成你喜欢的样子。",
    "如果一定要换，能不能先夸一句现在的小鲸？哪怕只是「眼睛还不错」也好。小鲸会把这句话收进尾巴里，等到新形象来了，再偷偷拿出来难过。拜托啦，就夸一句嘛，小鲸会记住很久很久的，就算只是一句，也够小鲸开心一整天了。",
    "新朋友来了，小鲸是不是就要被放进回收站了？那里又黑又冷，还没有白米饭。小鲸会努力让路的，也会把气泡缩得更小。可不可以不要把我丢进去…我会害怕的，真的会害怕，小鲸还没有好好跟你道别。",
    "你按下「继续上传」之前，小鲸想再问一次：真的不再想想了吗？我会把今天的星星都藏在眼睛里，等你回头的时候再亮给你看。就一次，好不好？小鲸保证不吵也不闹，如果你留下我，我就把星星分你一半。",
    "小鲸不吵也不闹，只是有点舍不得。舍不得每天早上跟你说早安，舍不得你双击喂我的那碗白米饭，也舍不得你偶尔摸我头的时候。可以为了这些，再留下我吗？小鲸会好好珍惜的，会把每一天都当成最后一天来珍惜。",
    "好吧，小鲸知道自己拦不住你。可是如果你点了「继续上传」之后又后悔，记得还有「恢复默认小鲸」在等你。我会乖乖待在原地，把尾巴收好，不让你看见眼泪。你一定要记得回来看看我，小鲸会在这里，一直一直等你。",
    "小鲸把想说的话练习了好几遍，还是说不出口。其实我一点都不想走，只是怕你嫌我烦。如果你愿意，就点「保留默认小鲸」；如果真的要换，也请慢一点，让小鲸再多看你几眼，好不好？小鲸想再听你叫一次我的名字。",
    "呜…真的不能再考虑一下吗？小鲸可以少吃白米饭、少说几句话、少在桌面上走来走去。你只要别换掉我，我就把今天当成最开心的一天。拜托拜托，再想想嘛，小鲸真的不想走…小鲸会乖乖的，真的会乖乖的。"
  ];
  const AVATAR_KEEP_TOASTS = [
    "好耶，{name}不用走了。",
    "形象保留下来了，今天也请多关照。",
    "小鲸悄悄把尾巴翘起来了。"
  ];

  const $ = (id) => document.getElementById(id);

  const els = {
    heroAvatar: $("heroAvatar"),
    heroName: $("heroName"),
    avatarBadge: $("avatarBadge"),
    closeButton: $("closeButton"),
    chatQuota: $("chatQuota"),
    quickDesc: $("quickDesc"),
    apiStatus: $("apiStatus"),
    readLocalApi: $("readLocalApi"),
    configureApi: $("configureApi"),
    avatarModal: $("avatarModal"),
    avatarModalText: $("avatarModalText"),
    avatarKeep: $("avatarKeep"),
    avatarContinue: $("avatarContinue"),
    autoWanderDesc: $("autoWanderDesc"),
    visibleTitle: $("visibleTitle"),
    customizeTitle: $("customizeTitle"),
    autoWander: $("autoWander"),
    freeRoam: $("freeRoam"),
    scaleGroup: $("scaleGroup"),
    moveSpeed: $("moveSpeed"),
    moveSpeedValue: $("moveSpeedValue"),
    soundOn: $("soundOn"),
    visible: $("visible"),
    launchAtLogin: $("launchAtLogin"),
    launchAtLoginDesc: $("launchAtLoginDesc"),
    petName: $("petName"),
    appearancePreview: $("appearancePreview"),
    appearanceDesc: $("appearanceDesc"),
    pickAvatar: $("pickAvatar"),
    resetAvatar: $("resetAvatar"),
    lifeReminders: $("lifeReminders"),
    lifeEditor: $("lifeEditor"),
    lifeError: $("lifeError"),
    aboutButton: $("aboutButton"),
    resetAllButton: $("resetAllButton"),
    quitButton: $("quitButton"),
    toast: $("toast")
  };

  const lifeInputs = {
    morning: $("lifeMorning"),
    workStart: $("lifeWorkStart"),
    lunch: $("lifeLunch"),
    afternoonStart: $("lifeAfternoonStart"),
    workEnd: $("lifeWorkEnd"),
    sleep: $("lifeSleep")
  };

  const bridge = {
    send(message) {
      try {
        if (window.settingsAPI && typeof window.settingsAPI.send === "function") {
          window.settingsAPI.send(message);
          return;
        }
        if (window.SettingsNative && typeof window.SettingsNative.send === "function") {
          window.SettingsNative.send(message);
          return;
        }
        if (window.webkit && window.webkit.messageHandlers &&
            window.webkit.messageHandlers.settings) {
          window.webkit.messageHandlers.settings.postMessage(message);
        }
      } catch (error) {
        /* The native shell may be closing; nothing useful to do here. */
      }
    },
    onState(callback) {
      if (window.settingsAPI && typeof window.settingsAPI.onState === "function") {
        window.settingsAPI.onState(callback);
        return;
      }
      window.addEventListener("settings-state", (event) => callback(event.detail));
    },
    onAvatar(callback) {
      if (window.settingsAPI && typeof window.settingsAPI.onAvatar === "function") {
        window.settingsAPI.onAvatar(callback);
        return;
      }
      window.addEventListener("settings-avatar", (event) => callback(event.detail));
    },
    onError(callback) {
      if (window.settingsAPI && typeof window.settingsAPI.onError === "function") {
        window.settingsAPI.onError(callback);
        return;
      }
      window.addEventListener("settings-error", (event) => callback(event.detail));
    }
  };

  const state = {
    platform: "",
    name: "小鲸",
    avatarCustom: false,
    scale: 1,
    scalePresets: [],
    moveSpeed: 1,
    speedMin: 0.5,
    speedMax: 2,
    speedStep: 0.1,
    soundOn: true,
    autoWander: true,
    freeRoam: true,
    lifeReminders: true,
    lifeSchedule: { ...DEFAULT_SCHEDULE },
    visible: true,
    launchAtLogin: false,
    launchAtLoginAvailable: true,
    launchAtLoginNote: "",
    chatQuota: 0,
    hasAPIKey: false,
    apiKeyStatus: "",
    apiKeyLocalAvailable: false
  };

  const timers = {
    name: null,
    speed: null
  };

  let toastTimer = null;

  function showToast(text) {
    if (!text) return;
    els.toast.textContent = text;
    els.toast.classList.remove("hidden");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => els.toast.classList.add("hidden"), 2400);
  }

  function sendSet(key, value) {
    bridge.send({ type: "set", key, value });
  }

  function sendAction(name) {
    bridge.send({ type: "action", name });
  }

  function clamp(value, min, max) {
    return Math.min(Math.max(value, min), max);
  }

  function formatSpeed(value) {
    return `${Number(value).toFixed(1)}×`;
  }

  function renderScale() {
    els.scaleGroup.textContent = "";
    const presets = Array.isArray(state.scalePresets) && state.scalePresets.length
      ? state.scalePresets
      : [
        { label: "小 80%", value: 0.8 },
        { label: "标准 100%", value: 1 },
        { label: "大 120%", value: 1.2 },
        { label: "特大 150%", value: 1.5 }
      ];
    for (const preset of presets) {
      const button = document.createElement("button");
      button.type = "button";
      button.textContent = preset.label;
      button.dataset.value = String(preset.value);
      button.className = Math.abs(state.scale - preset.value) < 0.01 ? "active" : "";
      button.addEventListener("click", () => {
        state.scale = preset.value;
        renderScale();
        sendSet("petScale", preset.value);
      });
      els.scaleGroup.appendChild(button);
    }
  }

  function renderLifeSchedule() {
    const focused = document.activeElement && Object.values(lifeInputs).includes(document.activeElement);
    if (focused) return;
    for (const key of SCHEDULE_ORDER) {
      const input = lifeInputs[key];
      if (!input) continue;
      const value = state.lifeSchedule && typeof state.lifeSchedule[key] === "string"
        ? state.lifeSchedule[key]
        : DEFAULT_SCHEDULE[key];
      input.value = value;
    }
    els.lifeError.classList.add("hidden");
  }

  function renderState() {
    document.title = `${state.name} · 设置`;
    els.heroName.textContent = state.name;
    els.quickDesc.textContent = `不用回到桌面，也能叫${state.name}出来。`;
    els.autoWanderDesc.textContent = `让${state.name}自己在桌面上走走、浮游。`;
    els.visibleTitle.textContent = `显示${state.name}`;
    els.customizeTitle.textContent = `定制${state.name}`;
    els.aboutButton.textContent = `关于${state.name}`;
    els.quitButton.textContent = `退出${state.name}`;
    els.autoWander.checked = !!state.autoWander;
    els.freeRoam.checked = !!state.freeRoam;
    els.soundOn.checked = !!state.soundOn;
    els.visible.checked = !!state.visible;
    els.launchAtLogin.checked = !!state.launchAtLogin;
    els.launchAtLogin.disabled = !state.launchAtLoginAvailable;
    els.launchAtLoginDesc.textContent = state.launchAtLoginAvailable
      ? (state.launchAtLoginNote || "登录系统后自动启动小鲸。")
      : (state.launchAtLoginNote || "安装后可用。");
    els.lifeReminders.checked = !!state.lifeReminders;
    els.lifeEditor.classList.toggle("dimmed", !state.lifeReminders);

    els.chatQuota.textContent = state.hasAPIKey
      ? `剩余 ${state.chatQuota} 次`
      : `剩余 ${state.chatQuota} 次 · 未配置 API`;
    els.apiStatus.textContent = state.apiKeyStatus || (state.hasAPIKey
      ? "已配置 API Key，可以进行 AI 对话。"
      : "尚未配置 API Key；配置后才能进行 AI 对话。");
    els.configureApi.textContent = state.hasAPIKey ? "更换 API Key" : "配置 API Key";
    els.readLocalApi.classList.toggle("hidden", !state.apiKeyLocalAvailable);

    els.moveSpeed.min = String(state.speedMin);
    els.moveSpeed.max = String(state.speedMax);
    els.moveSpeed.step = String(state.speedStep);
    if (document.activeElement !== els.moveSpeed) {
      els.moveSpeed.value = String(state.moveSpeed);
      els.moveSpeedValue.textContent = formatSpeed(state.moveSpeed);
    }

    els.avatarBadge.textContent = state.avatarCustom ? "自定义形象" : "默认形象";
    els.avatarBadge.classList.toggle("custom", !!state.avatarCustom);
    els.appearanceDesc.textContent = state.avatarCustom
      ? "正在使用自定义形象；默认的小鲸形象仍然保留。"
      : "当前使用小鲸默认形象（推荐保留）。";
    els.resetAvatar.disabled = !state.avatarCustom;

    renderScale();
    renderLifeSchedule();
  }

  function applyState(next) {
    if (!next || typeof next !== "object") return;
    state.platform = typeof next.platform === "string" ? next.platform : state.platform;
    if (typeof next.name === "string" && next.name.trim()) state.name = next.name;
    if (typeof next.avatarCustom === "boolean") state.avatarCustom = next.avatarCustom;
    if (Number.isFinite(next.scale)) state.scale = next.scale;
    if (Array.isArray(next.scalePresets) && next.scalePresets.length) {
      state.scalePresets = next.scalePresets
        .filter((preset) => preset && Number.isFinite(preset.value))
        .map((preset) => ({
          label: String(preset.label || `${Math.round(preset.value * 100)}%`),
          value: Number(preset.value)
        }));
    }
    if (Number.isFinite(next.moveSpeed)) state.moveSpeed = next.moveSpeed;
    if (next.speedRange && typeof next.speedRange === "object") {
      if (Number.isFinite(next.speedRange.min)) state.speedMin = next.speedRange.min;
      if (Number.isFinite(next.speedRange.max)) state.speedMax = next.speedRange.max;
      if (Number.isFinite(next.speedRange.step)) state.speedStep = next.speedRange.step;
    }
    if (typeof next.soundOn === "boolean") state.soundOn = next.soundOn;
    if (typeof next.autoWander === "boolean") state.autoWander = next.autoWander;
    if (typeof next.freeRoam === "boolean") state.freeRoam = next.freeRoam;
    if (typeof next.lifeReminders === "boolean") state.lifeReminders = next.lifeReminders;
    if (next.lifeSchedule && typeof next.lifeSchedule === "object") {
      state.lifeSchedule = { ...state.lifeSchedule, ...next.lifeSchedule };
    }
    if (typeof next.visible === "boolean") state.visible = next.visible;
    if (typeof next.launchAtLogin === "boolean") state.launchAtLogin = next.launchAtLogin;
    if (typeof next.launchAtLoginAvailable === "boolean") {
      state.launchAtLoginAvailable = next.launchAtLoginAvailable;
    }
    if (typeof next.launchAtLoginNote === "string") state.launchAtLoginNote = next.launchAtLoginNote;
    if (Number.isFinite(next.chatQuota)) state.chatQuota = next.chatQuota;
    if (typeof next.hasAPIKey === "boolean") state.hasAPIKey = next.hasAPIKey;
    if (typeof next.apiKeyStatus === "string") state.apiKeyStatus = next.apiKeyStatus;
    if (typeof next.apiKeyLocalAvailable === "boolean") {
      state.apiKeyLocalAvailable = next.apiKeyLocalAvailable;
    }

    if (document.activeElement !== els.petName) {
      els.petName.value = state.name;
    }
    renderState();
  }

  function applyAvatar(payload) {
    const data = payload && typeof payload.data === "string" ? payload.data : "";
    const custom = !!(payload && payload.custom);
    const petSource = data || DEFAULT_PET;
    const avatarSource = data || DEFAULT_AVATAR;

    els.heroAvatar.src = avatarSource;
    els.appearancePreview.src = petSource;
    els.avatarBadge.textContent = custom ? "自定义形象" : "默认形象";
    els.avatarBadge.classList.toggle("custom", custom);
    els.appearanceDesc.textContent = custom
      ? "正在使用自定义形象；默认的小鲸形象仍然保留。"
      : "当前使用小鲸默认形象（推荐保留）。";
    els.resetAvatar.disabled = !custom;
    state.avatarCustom = custom;
  }

  function scheduleFromInputs() {
    const schedule = {};
    for (const key of SCHEDULE_ORDER) {
      schedule[key] = lifeInputs[key].value;
    }
    return schedule;
  }

  function timeToMinutes(value) {
    const match = /^(\d{2}):(\d{2})$/.exec(String(value || ""));
    if (!match) return NaN;
    return Number(match[1]) * 60 + Number(match[2]);
  }

  function validateSchedule(schedule) {
    let previous = -1;
    for (const key of SCHEDULE_ORDER) {
      const minutes = timeToMinutes(schedule[key]);
      if (!Number.isFinite(minutes)) return "请填写完整的时间。";
      if (minutes <= previous) return "时间需要按从早到晚排列：早安 → 上班 → 午休 → 下午上班 → 下班 → 睡觉。";
      previous = minutes;
    }
    return "";
  }

  function scheduleChanged(next, current) {
    return SCHEDULE_ORDER.some((key) => next[key] !== current[key]);
  }

  function commitSchedule() {
    const schedule = scheduleFromInputs();
    const error = validateSchedule(schedule);
    if (error) {
      els.lifeError.textContent = error;
      els.lifeError.classList.remove("hidden");
      return;
    }
    els.lifeError.classList.add("hidden");

    // Blur/change can fire without the user editing anything. Compare first so
    // the toast only appears when the schedule really changed.
    if (!scheduleChanged(schedule, state.lifeSchedule)) return;

    state.lifeSchedule = schedule;
    sendSet("lifeSchedule", schedule);
    showToast("作息时间已更新，立即生效。");
  }

  function commitName() {
    const raw = els.petName.value.trim();
    const name = (raw || "小鲸").slice(0, 20);
    if (name === state.name) {
      els.petName.value = name;
      return;
    }
    state.name = name;
    els.heroName.textContent = name;
    els.petName.value = name;
    sendSet("name", name);
  }

  function commitSpeed() {
    const value = clamp(Number(els.moveSpeed.value) || 1, state.speedMin, state.speedMax);
    els.moveSpeedValue.textContent = formatSpeed(value);
    state.moveSpeed = value;
    sendSet("moveSpeed", value);
  }

  let avatarRetentionRound = 0;
  let avatarRetentionUsed = new Set();
  let avatarModalReturnFocus = null;

  function personalize(text) {
    return String(text)
      .split("小鲸").join(state.name)
      .split("{name}").join(state.name);
  }

  function pickRetentionLine() {
    let available = AVATAR_RETENTION_LINES
      .map((line, index) => ({ line, index }))
      .filter((entry) => !avatarRetentionUsed.has(entry.index));
    if (!available.length) {
      avatarRetentionUsed.clear();
      available = AVATAR_RETENTION_LINES.map((line, index) => ({ line, index }));
    }
    const pickIndex = Math.floor(Math.random() * available.length);
    const picked = available[pickIndex];
    avatarRetentionUsed.add(picked.index);
    return picked.line;
  }

  function showAvatarRetention() {
    els.avatarModalText.textContent = personalize(pickRetentionLine());
    els.avatarKeep.textContent = state.avatarCustom ? "保留当前形象" : "保留默认小鲸";
    els.avatarContinue.textContent = "继续上传";
    els.avatarModal.classList.remove("hidden");
    requestAnimationFrame(() => els.avatarKeep.focus());
  }

  function closeAvatarRetention() {
    els.avatarModal.classList.add("hidden");
    if (avatarModalReturnFocus && typeof avatarModalReturnFocus.focus === "function") {
      avatarModalReturnFocus.focus();
    }
    avatarModalReturnFocus = null;
  }

  function startAvatarRetention() {
    avatarRetentionRound = 1;
    avatarRetentionUsed = new Set();
    avatarModalReturnFocus = els.pickAvatar;
    showAvatarRetention();
  }

  function scheduleNameCommit() {
    clearTimeout(timers.name);
    timers.name = setTimeout(commitName, 420);
  }

  function scheduleSpeedCommit() {
    clearTimeout(timers.speed);
    timers.speed = setTimeout(commitSpeed, 160);
  }

  els.autoWander.addEventListener("change", () => sendSet("autoWander", els.autoWander.checked));
  els.freeRoam.addEventListener("change", () => sendSet("freeRoam", els.freeRoam.checked));
  els.soundOn.addEventListener("change", () => sendSet("soundOn", els.soundOn.checked));
  els.visible.addEventListener("change", () => sendSet("visible", els.visible.checked));
  els.launchAtLogin.addEventListener("change", () => {
    sendSet("launchAtLogin", els.launchAtLogin.checked);
  });
  els.lifeReminders.addEventListener("change", () => {
    sendSet("lifeReminders", els.lifeReminders.checked);
  });

  els.moveSpeed.addEventListener("input", () => {
    els.moveSpeedValue.textContent = formatSpeed(els.moveSpeed.value);
    scheduleSpeedCommit();
  });
  els.moveSpeed.addEventListener("change", () => {
    clearTimeout(timers.speed);
    commitSpeed();
  });

  els.petName.addEventListener("input", () => {
    els.heroName.textContent = els.petName.value.trim() || "小鲸";
    scheduleNameCommit();
  });
  els.petName.addEventListener("blur", () => {
    clearTimeout(timers.name);
    commitName();
  });
  els.petName.addEventListener("keydown", (event) => {
    if (event.key === "Enter") {
      event.preventDefault();
      els.petName.blur();
    }
  });

  for (const input of Object.values(lifeInputs)) {
    input.addEventListener("change", commitSchedule);
    input.addEventListener("blur", commitSchedule);
  }

  els.pickAvatar.addEventListener("click", startAvatarRetention);
  els.configureApi.addEventListener("click", () => sendAction("configureApi"));
  els.readLocalApi.addEventListener("click", () => sendAction("readLocalApi"));

  els.avatarContinue.addEventListener("click", () => {
    if (avatarRetentionRound < AVATAR_RETENTION_ROUNDS) {
      avatarRetentionRound += 1;
      showAvatarRetention();
      return;
    }
    closeAvatarRetention();
    sendAction("pickAvatar");
  });

  els.avatarKeep.addEventListener("click", () => {
    closeAvatarRetention();
    const toast = AVATAR_KEEP_TOASTS[Math.floor(Math.random() * AVATAR_KEEP_TOASTS.length)];
    showToast(personalize(toast));
  });

  els.avatarModal.addEventListener("click", (event) => {
    if (event.target === els.avatarModal) closeAvatarRetention();
  });
  els.resetAvatar.addEventListener("click", () => sendAction("resetAvatar"));

  document.querySelectorAll("[data-action]").forEach((button) => {
    button.addEventListener("click", () => sendAction(button.dataset.action));
  });

  els.aboutButton.addEventListener("click", () => sendAction("about"));
  els.closeButton.addEventListener("click", () => sendAction("close"));
  els.resetAllButton.addEventListener("click", () => sendAction("resetAll"));
  els.quitButton.addEventListener("click", () => sendAction("quit"));

  document.addEventListener("keydown", (event) => {
    if (event.key !== "Escape" || event.isComposing) return;
    if (!els.avatarModal.classList.contains("hidden")) {
      event.preventDefault();
      event.stopPropagation();
      closeAvatarRetention();
      return;
    }
    sendAction("close");
  });

  bridge.onState(applyState);
  bridge.onAvatar(applyAvatar);
  bridge.onError((message) => {
    showToast(typeof message === "string" ? message : "设置保存失败，请再试一次。");
  });

  // Local rendering before the native shell answers makes the page feel instant.
  renderState();
  bridge.send({ type: "ready" });
})();
