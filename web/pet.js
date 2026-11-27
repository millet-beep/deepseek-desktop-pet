/* ==========================================================================
   小鲸 · 桌面宠物 — behaviour engine
   ========================================================================== */

(() => {
  "use strict";

  // ---------------------------------------------------------------------
  // DOM / bridge
  // ---------------------------------------------------------------------

  const petWrap = document.getElementById("petWrap");
  const petDir = document.getElementById("petDir");
  const hitArea = document.getElementById("hitArea");
  const bubble = document.getElementById("bubble");
  const bubbleText = document.getElementById("bubbleText");
  const bubbleName = document.querySelector(".bubble-name");
  const petImage = document.getElementById("petImage");
  const avatarImage = document.querySelector(".avatar");
  const fxLayer = document.getElementById("fx");
  const hint = document.getElementById("hint");

  const DEFAULT_PET_IMAGE = petImage
    ? petImage.getAttribute("src") || "assets/claude-chan-cutout.png"
    : "assets/claude-chan-cutout.png";
  const DEFAULT_AVATAR_IMAGE = avatarImage
    ? avatarImage.getAttribute("src") || "assets/avatar.png"
    : "assets/avatar.png";
  const DEFAULT_PET_NAME = "小鲸";

  const post = (message) => {
    try {
      if (window.electronAPI && typeof window.electronAPI.petMessage === "function") {
        window.electronAPI.petMessage(message);
        return;
      }
      if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.pet) {
        window.webkit.messageHandlers.pet.postMessage(message);
      }
    } catch (error) {
      /* Running in a plain browser? Just ignore the native bridge. */
    }
  };

  const rand = (min, max) => min + Math.random() * (max - min);
  const pick = (arr) => arr[Math.floor(Math.random() * arr.length)];

  // ---------------------------------------------------------------------
  // Dialogues
  // ---------------------------------------------------------------------

  const LINES = {
    click: [
      "你戳到我啦！不过……再戳一下也可以。",
      "今天有好好吃白米饭吗？没有的话，我不原谅你。",
      "嘘——我在认真摸鱼。",
      "蓝鲸的胃可以装下好多好多米饭，你信不信？",
      "我把今天的星星都藏在眼睛里了，看见了吗？",
      "别一直盯着屏幕嘛，眨眨眼。",
      "如果写代码卡住了，就先去盛一碗饭。",
      "我是{name}，不是小鲸鱼，是很有礼貌的桌面宠物。",
      "桌面这么大，我想多走两步。",
      "你刚刚是不是想摸我头？允许了。",
      "白米饭……热热的，软软的，香香的。",
      "再点我，我就要开始讲鲸鱼冷知识了。",
      "我没有偷吃你的零食，我只是在检查保质期。",
      "今天的风是从窗口吹进来的，还是从风扇吹进来的？",
      "如果累了，就和{name}一起发五分钟的呆。",
      "我尾巴上的水花，是不是很漂亮？",
      "报告！桌面很干净，可以放心摸鱼。",
      "唔……你身上有白米饭的味道。",
      "要不要一起散步？我走得慢，等你。",
      "你笑起来的时候，眼睛比我亮。",
      "我其实不会喷水，但我会喷饭……不是那个意思！",
      "点一下就够了哦，太多我会害羞的。",
      "检测到一只认真生活的人类，辛苦了！",
      "今天的愿望：白米饭自由。",
      "电脑会累，你也会累。先喝口水吧。",
      "猜猜我的尾巴有几块肌肉？算了，我也不知道。",
      "如果现在能下雨，我想在雨里转三圈。",
      "我不是在发呆，我是在加载下一句台词。",
      "给你一个鲸鱼抱抱，虽然胳膊有点短。",
      "你工作的时候，我就在旁边安静地……走来走去。"
    ],
    worker: [
      "上班的意义，就是等下班吃白米饭。",
      "我不是在摸鱼，我是在给大脑做缓存清理。",
      "今天的待办：吃饭、睡觉、假装很忙。",
      "老板问进度，我说在走流程。鲸鱼牌流程。",
      "工位上的我，和鱼缸里的鱼，区别不大。",
      "带薪上厕所，是打工人最后的自由。",
      "如果努力有声音，现在应该是我的肚子在叫。",
      "我不加班，我只加饭。",
      "周报写不出来，但白米饭能吃三碗。",
      "需求可以改，饭点不能改。",
      "这个 bug 不归我管，它自己跑到我碗里的。",
      "开会时我的灵魂在海里，身体在工位。",
      "工资到账那天，我是全公司最精神的鲸。",
      "闹钟响了三次，我选择了第四次，这就是打工人的倔强。",
      "别卷了，鲸鱼都开始准点下班了。",
      "今日份的快乐：白米饭、热水、准点下班。",
      "打工人的血管里流的不是血，是冰美式。",
      "我不是困，我是在给眼睛做长时间曝光。",
      "摸鱼被抓包时，请立刻打开一个表格。",
      "公司没有我不行，但我没有饭不行。",
      "今天也要做一个情绪稳定的打工人……啊啊啊。",
      "我上班很认真的，认真等下班。",
      "任务清单：1. 活着 2. 吃饭 3. 下班。",
      "建议把「已读」改成「已下班」。",
      "今天的班就上到这里，剩下的交给明天的我。",
      "老板画的饼太大，还是白米饭实在。",
      "我很忙，忙着计算距离下班还有多久。",
      "咖啡是打工人的汽油，白米饭是终点站。",
      "不要跟我谈理想，我的理想是 {workEnd}下班。",
      "别问我为什么盯着屏幕，我在等它自己把活干完。",
      "工位是租的，命是自己的，饭要按时吃。",
      "摸鱼不是偷懒，是打工人的系统自动更新。"
    ],
    eatStart: [
      "好耶！是白米饭！",
      "我开动啦——",
      "呜哇，好香！",
      "这一碗，我可以。",
      "米饭米饭，我最喜欢你啦！",
      "带薪干饭，启动！"
    ],
    eatEnd: [
      "白米饭……是幸福的味道。",
      "吃饱了，尾巴都变重了。",
      "谢谢你！下次还要白米饭。",
      "粒粒皆辛苦，我吃得干干净净。",
      "肚子圆滚滚，心情也圆滚滚。",
      "吃饱了，下午继续打工。",
      "这碗饭，是我今天的加班费。"
    ],
    eatTalk: [
      "唔唔唔……（嘴里有饭）",
      "等我吃完这一口！",
      "吃饭的时候不要戳我啦。",
      "饭粒要掉下来了——"
    ],
    moveAside: [
      "这里太挡你干活啦，我去边上待着。",
      "我挪个位置，不挡你的屏幕。",
      "收到，鲸鱼自动让路。"
    ],
    run: [
      "冲呀——",
      "追得上海风吗？",
      "跑起来的时候，尾巴会开心！"
    ],
    walk: [
      "散步中，请勿投喂……除非是米饭。",
      "一步，两步，三步。",
      "桌面巡逻中。"
    ]
  };

  // ---------------------------------------------------------------------
  // 打工人作息提醒（默认 08:30 早安 / 10:00 上班 / 12:00 午休 /
  // 14:00 下午上班 / 19:00 下班 / 22:30 睡觉，可在设置中调整）
  // ---------------------------------------------------------------------

  const DEFAULT_LIFE_SCHEDULE = {
    morning: "08:30",
    workStart: "10:00",
    lunch: "12:00",
    afternoonStart: "14:00",
    workEnd: "19:00",
    sleep: "22:30"
  };

  const LIFE_SCHEDULE_TIMES = {
    morning: { fixed: "morning" },
    "pre-work": { base: "workStart", offset: -15 },
    "work-start": { base: "workStart" },
    "lunch-pre": { base: "lunch", offset: -15 },
    lunch: { base: "lunch" },
    "nap-end": { base: "afternoonStart", offset: -15 },
    "afternoon-start": { base: "afternoonStart" },
    "afternoon-slump": { base: "afternoonStart", offset: 90 },
    "offwork-pre": { base: "workEnd", offset: -15 },
    offwork: { base: "workEnd" },
    sleep: { fixed: "sleep" }
  };

  function normalizeClock(value, fallback) {
    const match = /^(\d{1,2}):(\d{2})$/.exec(String(value == null ? "" : value).trim());
    if (!match) return fallback;
    const hour = Number(match[1]);
    const minute = Number(match[2]);
    if (!Number.isFinite(hour) || !Number.isFinite(minute) ||
        hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return fallback;
    }
    return `${String(hour).padStart(2, "0")}:${String(minute).padStart(2, "0")}`;
  }

  function normalizeLifeSchedule(input) {
    const schedule = { ...DEFAULT_LIFE_SCHEDULE };
    if (input && typeof input === "object") {
      for (const key of Object.keys(DEFAULT_LIFE_SCHEDULE)) {
        if (typeof input[key] === "string") {
          schedule[key] = normalizeClock(input[key], DEFAULT_LIFE_SCHEDULE[key]);
        }
      }
    }
    return schedule;
  }

  function clockMinutes(value) {
    const [hour, minute] = normalizeClock(value, "00:00").split(":").map(Number);
    return hour * 60 + minute;
  }

  function applyLifeSchedule(schedule) {
    for (const event of LIFE_SCHEDULE) {
      const rule = LIFE_SCHEDULE_TIMES[event.id] || { fixed: "morning" };
      const baseKey = rule.fixed || rule.base;
      const base = clockMinutes(schedule[baseKey]);
      event.minutes = clampValue(base + (rule.offset || 0), 0, 23 * 60 + 59);
    }
  }

  const LIFE_SCHEDULE = [
    {
      id: "morning",
      time: "08:30",
      grace: 60,
      fx: "spark",
      sound: "boop",
      lines: [
        "早安，打工人！今天的你，离下班又近了一天。",
        "起床啦，被窝虽好，但全勤奖不等人。",
        "早上好！先喝口水，再开始今天的表演。"
      ]
    },
    {
      id: "pre-work",
      time: "09:45",
      grace: 15,
      fx: "spark",
      sound: "boop",
      lines: [
        "{preWork}了，打工人请做好上线准备，咖啡可以续上了。",
        "还有 15 分钟上班，现在装睡还来得及。",
        "工位在召唤，今天的摸鱼额度即将刷新。"
      ]
    },
    {
      id: "work-start",
      time: "10:00",
      grace: 20,
      fx: "spark",
      sound: "boop",
      lines: [
        "{workStart}，打工人正式上线！今天也要稳定输出、适度摸鱼。",
        "上班打卡成功。KPI 先放一边，先给自己加个油。",
        "工位封印已启动，打工人冲呀！"
      ]
    },
    {
      id: "lunch-pre",
      time: "11:45",
      grace: 15,
      fx: "rice",
      sound: "boop",
      lines: [
        "{lunchPre}，打工人的胃已经开始打卡了。",
        "饭点预警：现在去热饭，不用排队。",
        "再撑 15 分钟，白米饭就是我们的精神股东。"
      ]
    },
    {
      id: "lunch",
      time: "12:00",
      grace: 25,
      fx: "rice",
      sound: "munch",
      lines: [
        "{lunch}，下班干饭！工作暂停，米饭启动。",
        "午休时间到，打工人请立刻离开工位，去补充能量。",
        "下班！谁也不能阻止打工人干饭。"
      ]
    },
    {
      id: "nap-end",
      time: "13:45",
      grace: 15,
      fx: "spark",
      sound: "boop",
      lines: [
        "{napEnd}，午休余额不足，请打工人准备返场。",
        "醒醒，下午的班要开始了，灵魂可以晚点再归位。",
        "还有 15 分钟上班，先把嘴角的口水擦一擦。"
      ]
    },
    {
      id: "afternoon-start",
      time: "14:00",
      grace: 20,
      fx: "spark",
      sound: "boop",
      lines: [
        "{afternoonStart}，下午班开始！打工人加油，距离下班又近了一步。",
        "下午场开幕。先喝水，再假装很精神。",
        "打工人已续费成功，继续营业。"
      ]
    },
    {
      id: "afternoon-slump",
      time: "15:30",
      grace: 30,
      fx: "spark",
      sound: "boop",
      lines: [
        "{slump}，打工人进入省电模式。摸鱼 5 分钟，算设备散热。",
        "下午茶时间到。老板问就说在思考业务。",
        "这个点还在工位上的，都是勇士。喝口水吧。"
      ]
    },
    {
      id: "offwork-pre",
      time: "18:45",
      grace: 15,
      fx: "spark",
      sound: "boop",
      lines: [
        "{offworkPre}，下班倒计时 15 分钟。请停止接新需求。",
        "打工人请注意，摸鱼姿势可以提前调整了。",
        "再坚持一下，{workEnd}一到，工位就封印不了你了。"
      ]
    },
    {
      id: "offwork",
      time: "19:00",
      grace: 30,
      fx: "heart",
      sound: "happy",
      lines: [
        "{workEnd}，下班！今天也辛苦啦，打工人。",
        "工位关闭，班味退散，白米饭启动。",
        "下班啦！把怨气留在工位，把胃口带回家。"
      ]
    },
    {
      id: "sleep",
      time: "22:30",
      grace: 60,
      fx: "spark",
      sound: "boop",
      lines: [
        "{sleep}，打工人该收工了。熬夜可以，但别拿明天的自己抵债。",
        "今天的工作到此为止，明天的烦恼明天再骂。",
        "该睡了。梦里没有 KPI，只有一大碗白米饭。"
      ]
    }
  ];

  // The effective minutes are recomputed from the user's schedule by
  // `applyLifeSchedule`; the hard-coded times above remain the defaults.

  // ---------------------------------------------------------------------
  // Roaming policy
  // ---------------------------------------------------------------------

  const ROAM = {
    // Keep-out is a fraction of the visible screen. The bottom strip is left
    // free so the pet can still walk along the bottom edge.
    keepOut: { left: 0.24, right: 0.76, top: 0.30, bottom: 0.70 },
    margin: 14,
    groundSpeed: 56,
    runSpeed: 146,
    airSpeed: 48,
    descentSpeed: 220,
    returnSpeed: 180,
    minTargetDistance: 120,
    maxPickAttempts: 24,
    airChance: 0.38,
    safeReturnDelayMs: 800
  };

  const BUBBLE_LAYOUT = {
    halfWidth: 160,
    topThreshold: 130
  };

  // The same range is enforced by both native shells before the value reaches
  // this layer; keep the clamp here too so direct calls can never blow up the
  // canvas or the hit area.
  const SCALE_RANGE = { min: 0.8, max: 1.5 };

  const LIFE_TIME_ZONE = "Asia/Shanghai";
  const lifeClockFormatter = new Intl.DateTimeFormat("en-GB", {
    timeZone: LIFE_TIME_ZONE,
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23"
  });
  const lifeDayFormatter = new Intl.DateTimeFormat("en-CA", {
    timeZone: LIFE_TIME_ZONE,
    year: "numeric",
    month: "2-digit",
    day: "2-digit"
  });

  function lifeNow(date = new Date()) {
    const clock = {};
    for (const part of lifeClockFormatter.formatToParts(date)) clock[part.type] = part.value;
    const day = {};
    for (const part of lifeDayFormatter.formatToParts(date)) day[part.type] = part.value;
    const hour = Number(clock.hour);
    const minute = Number(clock.minute);
    return {
      hour,
      minute,
      minutes: hour * 60 + minute,
      dayKey: `${day.year}-${day.month}-${day.day}`
    };
  }

  function formatRemaining(totalMinutes) {
    const minutes = Math.max(0, Math.round(totalMinutes));
    if (minutes <= 0) return "0 分钟";
    const hours = Math.floor(minutes / 60);
    const rest = minutes % 60;
    if (hours <= 0) return `${rest} 分钟`;
    if (rest === 0) return `${hours} 小时`;
    return `${hours} 小时 ${rest} 分钟`;
  }

  function lifeStorageKey(dayKey) {
    return `xiaojing.life.${dayKey}`;
  }

  function loadFiredLife(dayKey) {
    try {
      const raw = localStorage.getItem(lifeStorageKey(dayKey));
      const parsed = raw ? JSON.parse(raw) : [];
      return new Set(Array.isArray(parsed) ? parsed : []);
    } catch (error) {
      return new Set();
    }
  }

  function persistFiredLife() {
    if (!S.lifeDayKey) return;
    try {
      localStorage.setItem(lifeStorageKey(S.lifeDayKey), JSON.stringify([...S.firedLife]));
    } catch (error) {
      /* Local storage may be unavailable; in-memory dedupe still works. */
    }
  }

  function ensureLifeDay(dayKey) {
    if (S.lifeDayKey === dayKey) return;
    S.lifeDayKey = dayKey;
    S.firedLife = loadFiredLife(dayKey);
  }

  function labelForMinutes(totalMinutes) {
    const clamped = Math.max(0, Math.min(23 * 60 + 59, Math.round(totalMinutes)));
    const hour = Math.floor(clamped / 60);
    const minute = clamped % 60;
    return minute === 0 ? `${hour} 点` : `${hour} 点 ${minute} 分`;
  }

  function clockLabel(value) {
    return labelForMinutes(clockMinutes(value));
  }

  function formatLine(text) {
    const schedule = S.lifeSchedule;
    const workStart = clockMinutes(schedule.workStart);
    const lunch = clockMinutes(schedule.lunch);
    const afternoonStart = clockMinutes(schedule.afternoonStart);
    const workEnd = clockMinutes(schedule.workEnd);
    const sleep = clockMinutes(schedule.sleep);
    const values = {
      name: S.petName,
      workStart: labelForMinutes(workStart),
      preWork: labelForMinutes(workStart - 15),
      lunch: labelForMinutes(lunch),
      lunchPre: labelForMinutes(lunch - 15),
      afternoonStart: labelForMinutes(afternoonStart),
      napEnd: labelForMinutes(afternoonStart - 15),
      slump: labelForMinutes(afternoonStart + 90),
      workEnd: labelForMinutes(workEnd),
      offworkPre: labelForMinutes(workEnd - 15),
      sleep: labelForMinutes(sleep)
    };
    let result = String(text);
    for (const [key, value] of Object.entries(values)) {
      result = result.split(`{${key}}`).join(value);
    }
    return result;
  }

  function contextualWorkerLine() {
    const now = lifeNow();
    const minutes = now.minutes;
    const schedule = S.lifeSchedule;
    const workStart = clockMinutes(schedule.workStart);
    const lunch = clockMinutes(schedule.lunch);
    const afternoonStart = clockMinutes(schedule.afternoonStart);
    const workEnd = clockMinutes(schedule.workEnd);
    const sleep = clockMinutes(schedule.sleep);

    if (minutes < workStart) {
      return pick([
        `距离 ${clockLabel(schedule.workStart)} 上班还有 ${formatRemaining(workStart - minutes)}。打工人，先把早饭吃了。`,
        "早上的灵魂还没开机，身体已经先到工位了。",
        "现在点我，是想逃避上班吗？我懂，但饭还是要吃。",
        "如果已经在工位了，敬你一杯咖啡；如果还在被窝，敬你一个全勤奖。"
      ]);
    }

    if (minutes < lunch) {
      return pick([
        `距离 ${clockLabel(schedule.lunch)} 午休还有 ${formatRemaining(lunch - minutes)}。我帮你数着呢。`,
        "上午摸鱼额度还剩多少？省着点用。",
        "打工人的上午：假装很忙，实际在等饭点。",
        `上班加油。撑到 ${clockLabel(schedule.lunch)}，白米饭就是你的战利品。`
      ]);
    }

    if (minutes < afternoonStart) {
      return pick([
        "午休中，打工人正在和白米饭深度交流。",
        `距离 ${clockLabel(schedule.afternoonStart)} 上班还有 ${formatRemaining(afternoonStart - minutes)}。能躺就躺。`,
        "别在午休时间找我，除非你带了饭。",
        "午休是打工人的合法续命时间，请勿打扰。"
      ]);
    }

    if (minutes < workEnd) {
      return pick([
        `距离 ${clockLabel(schedule.workEnd)} 下班还有 ${formatRemaining(workEnd - minutes)}。稳住，能赢。`,
        "下午班，先喝水，再假装很精神。",
        "摸鱼的时候记得把窗口切回来，老板来了。",
        "这个点还在上班的，都是今天的英雄。",
        `再撑一会儿，${clockLabel(schedule.workEnd)}之后你就是自由的鲸。`
      ]);
    }

    if (minutes < sleep) {
      return pick([
        `${clockLabel(schedule.workEnd)}以后还在点我？打工人，你是不是忘了下班。`,
        "下班了！现在你的 KPI 是好好吃饭。",
        "今天辛苦了，允许你多加一碗白米饭。",
        "工位已经下班，你的灵魂也是。"
      ]);
    }

    return pick([
      "这个点还不睡，明天的你会感谢现在的你吗？不会。",
      "打工人，熬夜可以，但别拿头发和白米饭抵债。",
      "夜深了，KPI 不会跑，但你的困意会。快去睡吧。",
      `${S.petName}也要闭眼了。明天 ${clockLabel(schedule.workStart)}，工位见。`
    ]);
  }

  function greetingForNow() {
    const minutes = lifeNow().minutes;
    const schedule = S.lifeSchedule;
    if (minutes < clockMinutes(schedule.workStart)) return "早安，打工人！";
    if (minutes < clockMinutes(schedule.lunch)) return "上午好，打工人！";
    if (minutes < clockMinutes(schedule.afternoonStart)) return "午休时间到。";
    if (minutes < clockMinutes(schedule.workEnd)) return "下午好，打工人！";
    return "下班啦，打工人！";
  }

  // ---------------------------------------------------------------------
  // State
  // ---------------------------------------------------------------------

  const S = {
    mode: "idle",
    wandering: true,
    soundOn: true,
    lifeReminders: true,
    freeRoam: true,
    scale: 1,
    moveSpeed: 1,
    petName: DEFAULT_PET_NAME,
    lifeSchedule: { ...DEFAULT_LIFE_SCHEDULE },
    hidden: false,
    busy: false,
    dragging: false,
    previewing: false,
    air: false,
    metrics: null,
    screenRect: null,
    petRect: null,
    pos: null,
    target: null,
    returning: false,
    arriveWatchdog: null,
    safeReturnTimer: null,
    feedFallback: null,
    pendingFeed: false,
    roamStats: { ground: 0, air: 0, rejected: 0, returns: 0 },
    lifeDayKey: "",
    firedLife: new Set(),
    lastInteraction: Date.now(),
    behaviorTimer: null,
    talkTimer: null,
    bubbleTimer: null,
    typingTimer: null,
    clickTimer: null,
    feedTimers: [],
    trace: [],
    recentLines: []
  };

  // ---------------------------------------------------------------------
  // Mode / movement
  // ---------------------------------------------------------------------

  function setMode(mode) {
    if (S.mode !== mode) {
      for (const name of ["idle", "walk", "run", "eat", "talk", "drag", "float"]) {
        petWrap.classList.remove(`state-${name}`);
      }
    }
    S.mode = mode;
    petWrap.classList.add(`state-${mode}`);
    sendHitboxSoon();
  }

  function sendHitbox() {
    const r = hitArea.getBoundingClientRect();
    post({ type: "hitbox", x: r.left, y: r.top, w: r.width, h: r.height });
  }

  function sendHitboxSoon() {
    if (S.hitboxFrame) return;
    S.hitboxFrame = requestAnimationFrame(() => {
      S.hitboxFrame = null;
      sendHitbox();
    });
  }

  // ---------------------------------------------------------------------
  // Roam geometry: metrics from the native shell, keep-out, safe targets
  // ---------------------------------------------------------------------

  function clampValue(value, min, max) {
    return Math.min(Math.max(value, min), max);
  }

  function trace(event) {
    S.trace.push(`${event}@${Math.round(performance.now())}`);
    if (S.trace.length > 16) S.trace.shift();
  }

  function measurePetRect() {
    const rect = petWrap.getBoundingClientRect();
    if (rect.width > 1 && rect.height > 1) {
      S.petRect = {
        left: rect.left,
        top: rect.top,
        width: rect.width,
        height: rect.height
      };
    }
    return S.petRect;
  }

  function petPad() {
    const petHeight = S.petRect ? S.petRect.height : (2.78 / 2.54 * 96);
    return Math.max(0, (window.innerHeight - petHeight) / 2);
  }

  /// The window itself stays on screen vertically (macOS refuses to move it
  /// above the menu bar), so near the top the pet additionally slides up
  /// inside the transparent canvas.
  function petTopOffset(windowY) {
    const pad = petPad();
    const lift = Math.max(0, Math.min(pad, pad - windowY));
    return pad - lift;
  }

  /// Convert a y in metrics space into one relative to the top of the current
  /// screen. Screen-local metrics have y=0 there; global metrics carry the
  /// screen's offset in `screenRect.y`. Keeping this here means the global
  /// migration only needs to change the native layer.
  function localScreenY(y) {
    const screen = S.screenRect || { y: 0 };
    return y - screen.y;
  }

  function petScreenRect(pos) {
    const point = pos || S.pos;
    if (!point) return null;
    const rect = S.petRect || { left: 113, top: 133, width: 113, height: 105 };
    return {
      x: point.x + rect.left,
      y: point.y + petTopOffset(localScreenY(point.y)),
      w: rect.width,
      h: rect.height
    };
  }

  function keepOutRect() {
    if (!S.metrics) return null;
    const screen = S.screenRect || { x: 0, y: 0, w: S.metrics.screen.w, h: S.metrics.screen.h };
    const keep = ROAM.keepOut;
    return {
      x: screen.x + screen.w * keep.left,
      y: screen.y + screen.h * keep.top,
      w: screen.w * (keep.right - keep.left),
      h: screen.h * (keep.bottom - keep.top)
    };
  }

  function overlapsKeepOut(rect) {
    const keep = keepOutRect();
    if (!keep || !rect) return false;
    const margin = ROAM.margin;
    return rect.x < keep.x + keep.w + margin && keep.x < rect.x + rect.w + margin &&
           rect.y < keep.y + keep.h + margin && keep.y < rect.y + rect.h + margin;
  }

  function isUnsafeAt(pos) {
    if (!S.metrics) return false;
    const rect = petScreenRect(pos);
    return rect ? overlapsKeepOut(rect) : false;
  }

  function isTargetSafe(x, y) {
    if (!S.metrics) return false;
    return !isUnsafeAt({ x, y });
  }

  function clampTarget(x, y) {
    const bounds = S.metrics.bounds;
    return {
      x: clampValue(x, bounds.minX, bounds.maxX),
      y: clampValue(y, bounds.minY, bounds.maxY)
    };
  }

  /// Nearest window origin that pushes the pet's visual box out of the
  /// keep-out rectangle, preferring the smallest displacement.
  function nearestSafeTarget(pos) {
    if (!S.metrics) return null;
    const point = pos || S.pos;
    if (!point) return null;
    const rect = petScreenRect(point);
    if (!rect || !overlapsKeepOut(rect)) return null;

    const keep = keepOutRect();
    const pet = S.petRect || { left: 113, top: 133, width: 113, height: 105 };
    // One extra pixel so a candidate that lands exactly on the margin is not
    // rejected by floating-point rounding.
    const margin = ROAM.margin + 1;
    const candidates = [
      { x: keep.x - margin - pet.width - pet.left, y: point.y },
      { x: keep.x + keep.w + margin - pet.left, y: point.y },
      { x: point.x, y: keep.y - margin - pet.height - pet.top },
      { x: point.x, y: keep.y + keep.h + margin - pet.top }
    ];

    let best = null;
    for (const candidate of candidates) {
      const target = clampTarget(candidate.x, candidate.y);
      if (!isTargetSafe(target.x, target.y)) continue;
      const distance = Math.hypot(target.x - point.x, target.y - point.y);
      if (!best || distance < best.distance) {
        best = { x: target.x, y: target.y, distance: distance };
      }
    }

    if (!best) {
      const fallback = clampTarget(point.x, S.metrics.groundY);
      if (isTargetSafe(fallback.x, fallback.y)) {
        best = {
          x: fallback.x,
          y: fallback.y,
          distance: Math.abs(fallback.y - point.y)
        };
      }
    }
    return best;
  }

  function randomTarget() {
    if (!S.metrics) return null;
    measurePetRect();
    const bounds = S.metrics.bounds;
    const wantsGround =
      (!S.freeRoam || (S.air && Math.random() < 0.5) || Math.random() >= ROAM.airChance);

    if (wantsGround) {
      S.roamStats.ground += 1;
      const x = rand(bounds.minX, bounds.maxX);
      const far = S.pos ? Math.abs(x - S.pos.x) : 0;
      const mode = far > 300 && Math.random() < 0.35 ? "run" : "walk";
      return { x: x, y: S.metrics.groundY, mode: mode };
    }

    S.roamStats.air += 1;
    const preferTop = Math.random() < 0.15;
    for (let attempt = 0; attempt < ROAM.maxPickAttempts; attempt += 1) {
      const x = rand(bounds.minX, bounds.maxX);
      const y = preferTop && attempt < 8
        ? bounds.minY
        : rand(bounds.minY, Math.max(bounds.minY, bounds.maxY - 60));
      if (!isTargetSafe(x, y)) {
        S.roamStats.rejected += 1;
        continue;
      }
      if (S.pos && Math.hypot(x - S.pos.x, y - S.pos.y) < ROAM.minTargetDistance) {
        S.roamStats.rejected += 1;
        continue;
      }
      return { x: x, y: y, mode: "float" };
    }

    // Fallback: a point against one of the side bands.
    const useLeft = Math.random() < 0.5;
    const x = useLeft ? bounds.minX : bounds.maxX;
    const y = rand(bounds.minY, Math.max(bounds.minY, S.metrics.groundY - 40));
    const side = clampTarget(x, y);
    if (isTargetSafe(side.x, side.y)) {
      return { x: side.x, y: side.y, mode: "float" };
    }
    return {
      x: clampValue((bounds.minX + bounds.maxX) / 2, bounds.minX, bounds.maxX),
      y: S.metrics.groundY,
      mode: "walk"
    };
  }

  // ---------------------------------------------------------------------
  // Movement driver (target based; the native shell integrates the window)
  // ---------------------------------------------------------------------

  function scaledSpeed(base) {
    return Math.max(1, base * S.moveSpeed);
  }

  function moveTo(target, speed) {
    if (!target || !S.metrics) return;
    trace(`moveTo:${Math.round(target.x)},${Math.round(target.y)}`);
    const point = clampTarget(target.x, target.y);
    clearTimeout(S.arriveWatchdog);
    S.arriveWatchdog = null;
    S.target = { x: point.x, y: point.y };
    S.returning = false;
    // Stay in the floating look while descending from the air; the native
    // position stream clears it once the pet actually reaches the ground.
    const currentAir = S.pos ? S.pos.y < S.metrics.groundY - 10 : false;
    S.air = currentAir || point.y < S.metrics.groundY - 10;
    petWrap.classList.toggle("is-air", S.air);

    const targetAir = point.y < S.metrics.groundY - 10;
    const mode = target.mode || (targetAir ? "float" : "walk");
    let pace = speed;
    if (!pace) {
      if (mode === "run") pace = scaledSpeed(ROAM.runSpeed);
      else if (targetAir) pace = scaledSpeed(ROAM.airSpeed);
      else if (currentAir) pace = scaledSpeed(ROAM.descentSpeed);
      else pace = scaledSpeed(ROAM.groundSpeed);
    }
    // Gliding down from the air keeps the floating pose even though the
    // destination is on the ground.
    setMode(!targetAir && currentAir ? "float" : mode);
    post({
      type: "moveTo",
      x: Math.round(point.x * 10) / 10,
      y: Math.round(point.y * 10) / 10,
      speed: pace
    });

    const distance = S.pos ? Math.hypot(point.x - S.pos.x, point.y - S.pos.y) : 0;
    S.arriveWatchdog = setTimeout(() => {
      S.arriveWatchdog = null;
      if (S.target) onArrived();
    }, Math.max(1500, (distance / Math.max(1, pace)) * 1000 + 1200));
  }

  function stopRoam() {
    trace('stop');
    if (S.pendingFeed) {
      S.pendingFeed = false;
      clearTimeout(S.feedFallback);
      S.feedFallback = null;
    }
    S.target = null;
    S.returning = false;
    clearTimeout(S.arriveWatchdog);
    S.arriveWatchdog = null;
    clearTimeout(S.safeReturnTimer);
    S.safeReturnTimer = null;
    post({ type: "stop" });
  }

  function onArrived() {
    trace('arrived');
    clearTimeout(S.arriveWatchdog);
    S.arriveWatchdog = null;
    if (S.target) S.pos = { x: S.target.x, y: S.target.y };
    S.target = null;
    const wasReturning = S.returning;
    S.returning = false;
    if (wasReturning) S.roamStats.returns += 1;

    if (S.pendingFeed) {
      S.pendingFeed = false;
      clearTimeout(S.feedFallback);
      S.feedFallback = null;
      beginFeed();
      return;
    }
    if (S.busy || S.dragging || S.previewing) return;
    setMode(S.air ? "float" : "idle");
    scheduleBehavior(rand(2400, 5200));
  }

  function onPosition(x, y) {
    if (typeof x !== "number" || typeof y !== "number" ||
        !Number.isFinite(x) || !Number.isFinite(y)) return;
    S.pos = { x: x, y: y };
    if (!S.metrics) return;
    S.air = y < S.metrics.groundY - 6;
    petWrap.classList.toggle("is-air", S.air);
    if (!S.target && !S.busy && !S.dragging && !S.previewing) {
      const idleMode = S.air ? "float" : "idle";
      if (S.mode !== idleMode && (S.mode === "idle" || S.mode === "float")) {
        setMode(idleMode);
      }
    }
    updatePetLift();
  }

  function scheduleSafeReturn(delay) {
    clearTimeout(S.safeReturnTimer);
    S.safeReturnTimer = null;
    if (!S.metrics) return;
    S.safeReturnTimer = setTimeout(() => {
      S.safeReturnTimer = null;
      ensureSafe();
    }, delay == null ? ROAM.safeReturnDelayMs : delay);
  }

  /// If the pet currently overlaps the keep-out (for example after a drag),
  /// move it to the nearest safe point. Returns true when a move was started.
  function ensureSafe() {
    trace('ensureSafe');
    if (!S.metrics || !S.pos) return false;
    if (S.busy || S.dragging || S.previewing) return false;
    // Never hijack an intentional movement (feeding descent, autonomous
    // target, or another safe-return already in flight).
    if (S.target || S.pendingFeed || S.returning) return false;
    if (!isUnsafeAt(S.pos)) return false;

    const target = S.freeRoam
      ? nearestSafeTarget(S.pos)
      : clampTarget(S.pos.x, S.metrics.groundY);
    if (!target || !isTargetSafe(target.x, target.y)) return false;

    clearBehaviorTimers();
    if (Math.random() < 0.5) say(pickLine("moveAside"), { duration: 2400 });
    const mode = S.freeRoam && target.y < S.metrics.groundY - 10 ? "float" : "walk";
    moveTo({ x: target.x, y: target.y, mode: mode }, scaledSpeed(ROAM.returnSpeed));
    S.returning = true;
    return true;
  }

  function setMetrics(metrics, x, y) {
    if (!metrics || !metrics.bounds || !metrics.screen) return;
    S.metrics = metrics;
    // `screenRect` locates the current screen inside the metrics space. Older
    // shells omit it and use screen-local metrics, where the screen starts at
    // (0,0) with the full width/height.
    S.screenRect = metrics.screenRect || {
      x: 0, y: 0, w: metrics.screen.w, h: metrics.screen.h
    };
    measurePetRect();
    if (Number.isFinite(x) && Number.isFinite(y)) onPosition(x, y);
    else updatePetLift();
    scheduleSafeReturn(ROAM.safeReturnDelayMs);
  }

  /// Keeps the speech bubble fully on screen: it flips below the pet near the
  /// top edge and slides horizontally when the pet is close to a side edge.
  function updateBubbleLayout() {
    if (S.dragging || !S.metrics || !S.petRect || !S.pos) return;
    const pet = S.petRect;
    const localY = localScreenY(S.pos.y);
    const petTop = localY + petTopOffset(localY);
    const petCenterX = S.pos.x + pet.left + pet.width / 2;
    const screen = S.screenRect || { x: 0, y: 0, w: S.metrics.screen.w, h: S.metrics.screen.h };
    const threshold = bubble.classList.contains("below")
      ? BUBBLE_LAYOUT.topThreshold + 40
      : BUBBLE_LAYOUT.topThreshold;
    bubble.classList.toggle("below", petTop < threshold);

    // A shared screen edge only constrains the bubble if its full height
    // cannot fit across it (for example when the display tops are staggered).
    const bubbleTop = S.pos.y + bubble.offsetTop;
    const bubbleBottom = bubbleTop + bubble.offsetHeight;
    const rows = (S.metrics.screenRects || [screen])
      .filter(rect => bubbleTop >= rect.y && bubbleBottom <= rect.y + rect.h)
      .sort((a, b) => a.x - b.x);
    const spans = [];
    for (const rect of rows) {
      const last = spans[spans.length - 1];
      if (last && rect.x <= last.right) last.right = Math.max(last.right, rect.x + rect.w);
      else spans.push({ left: rect.x, right: rect.x + rect.w });
    }
    const span = spans.find(row => petCenterX >= row.left && petCenterX <= row.right)
      || { left: screen.x, right: screen.x + screen.w };
    const windowWidth = window.innerWidth || 0;
    const windowCenterX = S.pos.x + windowWidth / 2;
    const half = Math.min(BUBBLE_LAYOUT.halfWidth, windowWidth / 2);
    const canvasLeft = S.pos.x + half;
    const canvasRight = S.pos.x + windowWidth - half;
    const leftLimit = clampValue(span.left + half + 8, canvasLeft, canvasRight);
    const rightLimit = clampValue(span.right - half - 8, leftLimit, canvasRight);
    const targetCenter = clampValue(petCenterX, leftLimit, rightLimit);
    bubble.style.setProperty("--bubble-shift",
                             `${Math.round(targetCenter - windowCenterX)}px`);
  }

  function updatePetLift() {
    if (!S.petRect) return;
    const y = S.pos ? localScreenY(S.pos.y) : 0;
    const pad = petPad();
    const lift = Math.max(0, pad - petTopOffset(y));
    document.documentElement.style.setProperty("--pet-lift", `${lift}px`);
    petWrap.classList.toggle("is-lifted", lift > 1);
    measurePetRect();
    sendHitboxSoon();
    updateBubbleLayout();
  }

  function setScale(scale) {
    const value = Number(scale);
    if (!Number.isFinite(value) || value <= 0) return;
    const clamped = clampValue(value, SCALE_RANGE.min, SCALE_RANGE.max);
    S.scale = clamped;
    document.documentElement.style.setProperty("--pet-scale", String(clamped));
    measurePetRect();
    updatePetLift();
    if (!S.busy) {
      stopRoam();
      scheduleBehavior(rand(600, 1400));
    }
    scheduleSafeReturn(ROAM.safeReturnDelayMs);
  }

  function setFreeRoam(enabled) {
    S.freeRoam = !!enabled;
    if (!S.freeRoam && S.air && S.metrics && !S.busy && !S.dragging) {
      const x = S.pos ? S.pos.x : (S.metrics.bounds.minX + S.metrics.bounds.maxX) / 2;
      const target = clampTarget(x, S.metrics.groundY);
      moveTo({ x: target.x, y: target.y, mode: "float" }, scaledSpeed(ROAM.descentSpeed));
      return;
    }
    if (!S.busy && !S.dragging) {
      stopRoam();
      scheduleBehavior(rand(600, 1600));
    }
  }

  function setName(name) {
    const next = String(name == null ? "" : name).trim().slice(0, 20) || DEFAULT_PET_NAME;
    S.petName = next;
    if (bubbleName) bubbleName.textContent = next;
    document.title = `${next} · 桌面宠物`;
  }

  function setAvatar(source) {
    const value = typeof source === "string" ? source.trim() : "";
    if (petImage) petImage.src = value || DEFAULT_PET_IMAGE;
    if (avatarImage) avatarImage.src = value || DEFAULT_AVATAR_IMAGE;
    requestAnimationFrame(() => {
      measurePetRect();
      updatePetLift();
    });
  }

  function setMoveSpeed(multiplier) {
    const value = Number(multiplier);
    if (!Number.isFinite(value)) return;
    S.moveSpeed = clampValue(value, 0.5, 2);
  }

  function setLifeSchedule(value, resetFired) {
    S.lifeSchedule = normalizeLifeSchedule(value);
    applyLifeSchedule(S.lifeSchedule);
    if (resetFired) {
      ensureLifeDay(lifeNow().dayKey);
      S.firedLife.clear();
      persistFiredLife();
    }
    if (S.lifeReminders) {
      setTimeout(() => checkLifeSchedule(), 300);
    }
  }

  // ---------------------------------------------------------------------
  // Autonomous behaviour
  // ---------------------------------------------------------------------

  function clearBehaviorTimers() {
    clearTimeout(S.behaviorTimer);
    S.behaviorTimer = null;
  }

  function scheduleBehavior(delay) {
    clearTimeout(S.behaviorTimer);
    S.behaviorTimer = null;
    if (S.hidden || !S.wandering || S.busy || S.dragging || S.previewing || S.target || S.returning) return;
    const wait = delay == null ? rand(3200, 7200) : delay;
    S.behaviorTimer = setTimeout(() => {
      S.behaviorTimer = null;
      if (ensureSafe()) return;
      decideActivity();
    }, wait);
  }

  function decideActivity() {
    if (S.hidden || !S.wandering || S.busy || S.dragging || S.previewing || S.target || S.returning) return;

    const roll = Math.random();
    if (roll < 0.32) {
      setMode(S.air ? "float" : "idle");
      scheduleBehavior(rand(2400, 5200));
      return;
    }
    beginRoam();
  }

  function beginRoam() {
    clearBehaviorTimers();
    if (!S.metrics) {
      scheduleBehavior(rand(2400, 5200));
      return;
    }
    const target = randomTarget();
    if (!target) {
      scheduleBehavior(rand(2400, 5200));
      return;
    }
    if (target.mode === "walk" || target.mode === "run") {
      maybeSayStateLine(target.mode);
    }
    moveTo(target);
  }

  function maybeSayStateLine(category) {
    if (Math.random() > 0.16) return;
    if (bubble.classList.contains("show")) return;
    say(pickLine(category), { duration: 2800 });
  }

  // ---------------------------------------------------------------------
  // Speech bubble
  // ---------------------------------------------------------------------

  function clearBubbleTimers() {
    clearTimeout(S.bubbleTimer);
    clearInterval(S.typingTimer);
    S.bubbleTimer = null;
    S.typingTimer = null;
  }

  function say(text, options = {}) {
    if (S.dragging || !text) return;
    clearBubbleTimers();
    bubbleText.textContent = "";
    bubble.classList.add("show");
    const chars = Array.from(text);
    if (options.instant || chars.length < 4) {
      bubbleText.textContent = text;
    } else {
      let index = 0;
      const speed = options.typeSpeed == null ? 23 : options.typeSpeed;
      S.typingTimer = setInterval(() => {
        index = Math.min(index + 1, chars.length);
        bubbleText.textContent = chars.slice(0, index).join("");
        if (index >= chars.length) {
          clearInterval(S.typingTimer);
          S.typingTimer = null;
        }
      }, speed);
    }
    const life = options.duration == null ? Math.max(3800, chars.length * 88) : options.duration;
    S.bubbleTimer = setTimeout(hideBubble, life);
  }

  function hideBubble() {
    clearBubbleTimers();
    bubble.classList.remove("show");
    setTimeout(() => {
      if (!bubble.classList.contains("show")) bubbleText.textContent = "";
    }, 220);
  }

  function chooseLine(pool) {
    let candidates = pool.filter((line) => !S.recentLines.includes(line));
    if (candidates.length === 0) candidates = pool.slice();
    const line = pick(candidates);
    S.recentLines.push(line);
    if (S.recentLines.length > 9) S.recentLines.shift();
    return formatLine(line);
  }

  function pickLine(category) {
    return chooseLine(LINES[category] || LINES.click);
  }

  function pickTalkLine() {
    const roll = Math.random();
    if (roll < 0.36) return contextualWorkerLine();
    if (roll < 0.82) return pickLine("worker");
    return pickLine("click");
  }

  // ---------------------------------------------------------------------
  // Effects
  // ---------------------------------------------------------------------

  function spawnFx(kind, count, origin) {
    const stage = document.getElementById("stage");
    const stageRect = stage.getBoundingClientRect();
    const baseX = origin && origin.x != null ? origin.x : stageRect.width / 2;
    const baseY = origin && origin.y != null ? origin.y : stageRect.height * 0.5;

    for (let i = 0; i < count; i += 1) {
      const node = document.createElement("span");
      node.className = `fx-particle fx-${kind}`;
      if (kind === "heart") node.textContent = "♥";
      else if (kind === "spark") node.textContent = pick(["✦", "✧", "★", "・"]);
      else if (kind === "note") node.textContent = "♪";
      node.style.setProperty("--x", `${baseX + rand(-28, 28)}px`);
      node.style.setProperty("--y", `${baseY + rand(-12, 12)}px`);
      node.style.setProperty("--dx", `${rand(-34, 34)}px`);
      node.style.setProperty("--dy", `${rand(-66, -34)}px`);
      node.style.setProperty("--size", `${rand(7, 12)}px`);
      node.style.setProperty("--dur", `${rand(0.8, 1.4)}s`);
      node.style.setProperty("--rot", `${rand(-40, 40)}deg`);
      node.style.setProperty("--scale", `${rand(0.8, 1.25)}`);
      fxLayer.appendChild(node);
      setTimeout(() => node.remove(), 1600);
    }
  }

  function petRect() {
    return petWrap.getBoundingClientRect();
  }

  function footOrigin() {
    const r = petRect();
    return { x: r.left + r.width / 2 + rand(-12, 12), y: r.bottom - 14 };
  }

  function headOrigin() {
    const r = petRect();
    return { x: r.left + r.width / 2 + rand(-6, 6), y: r.top + r.height * 0.34 };
  }

  setInterval(() => {
    if (S.hidden || S.busy || S.dragging || S.previewing || !S.wandering) return;
    if (S.mode === "walk") {
      spawnFx("dust", 1, footOrigin());
    } else if (S.mode === "run") {
      spawnFx("dust", 2, footOrigin());
    }
  }, 210);

  // ---------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------

  function clearTalkTimer() {
    clearTimeout(S.talkTimer);
    S.talkTimer = null;
  }

  function talkFor(text, duration = 1700) {
    trace('talkFor');
    if (S.pendingFeed) return;
    clearTalkTimer();
    clearBehaviorTimers();
    stopRoam();
    S.busy = true;
    setMode("talk");
    say(text);
    playSound("boop");
    spawnFx("heart", 2, headOrigin());
    S.talkTimer = setTimeout(() => {
      if (S.dragging || S.mode === "eat" || S.pendingFeed) return;
      S.busy = false;
      setMode(S.air ? "float" : "idle");
      scheduleBehavior(rand(2600, 6000));
      scheduleSafeReturn(300);
    }, duration);
  }

  function notifyLife(event) {
    trace('life');
    const text = chooseLine(event.lines);
    const effect = event.fx || "spark";
    const effectCount = effect === "rice" ? 6 : 4;

    if (S.mode === "eat" || S.pendingFeed) {
      say(text, { duration: 7000, typeSpeed: 19 });
      playSound(event.sound || "boop");
      spawnFx(effect, effectCount, headOrigin());
      return;
    }

    clearBehaviorTimers();
    clearTalkTimer();
    stopRoam();
    S.busy = true;
    setMode("talk");
    say(text, { duration: 7200, typeSpeed: 19 });
    playSound(event.sound || "boop");
    spawnFx(effect, effectCount, headOrigin());
    S.talkTimer = setTimeout(() => {
      if (S.dragging || S.pendingFeed) return;
      S.busy = false;
      setMode(S.air ? "float" : "idle");
      scheduleBehavior(rand(2800, 5200));
      scheduleSafeReturn(300);
    }, 2800);
  }

  function checkLifeSchedule(atDate = new Date()) {
    if (!S.lifeReminders || S.hidden || S.previewing || S.dragging) return false;
    const now = lifeNow(atDate);
    ensureLifeDay(now.dayKey);

    const due = LIFE_SCHEDULE.filter((event) => {
      if (S.firedLife.has(event.id)) return false;
      const elapsed = now.minutes - event.minutes;
      return elapsed >= 0 && elapsed <= event.grace;
    });
    if (due.length === 0) return false;

    due.sort((a, b) => a.minutes - b.minutes);
    const latest = due[due.length - 1];
    for (const event of due) S.firedLife.add(event.id);
    persistFiredLife();
    notifyLife(latest);
    return true;
  }

  function handleTap() {
    if (S.dragging || S.pendingFeed) return;
    S.lastInteraction = Date.now();
    hideHint();

    if (S.mode === "eat") {
      say(pickLine("eatTalk"), { duration: 2200 });
      playSound("boop");
      return;
    }

    if (S.busy && S.mode !== "talk") return;
    talkFor(pickTalkLine(), rand(1550, 2050));
  }

  function playSound(name) {
    if (!S.soundOn) return;
    post({ type: "sound", name });
  }

  // ---------------------------------------------------------------------
  // Feeding + AI chat quota
  // ---------------------------------------------------------------------

  function rollFeedQuota() {
    const roll = Math.random();
    let gained;
    if (roll < 0.3) {
      gained = 0;
    } else if (roll < 0.72) {
      gained = 1;
    } else {
      gained = 2;
    }

    const mood = gained === 2
      ? pick(["今天心情超好", "吃饱喝足，心情大好", `今天的${S.petName}特别好说话`])
      : gained === 1
        ? pick(["今天心情不错", "这碗饭很合胃口", "心情刚刚好"])
        : pick(["今天有点困，不太想说话", "心情一般般", "本鲸现在只想安静地消化"]);

    post({ type: "addChatQuota", amount: gained });
    if (gained > 0) {
      spawnFx("heart", gained + 1, headOrigin());
    }
    return { gained, text: `${mood}，+${gained} 次 AI 对话额度！` };
  }

  // ---------------------------------------------------------------------
  // Feeding
  // ---------------------------------------------------------------------

  function cancelFeed() {
    for (const timer of S.feedTimers) clearTimeout(timer);
    S.feedTimers = [];
    petWrap.classList.remove("bowl-show", "is-happy");
    setTimeout(() => {
      petWrap.classList.remove("bite-1", "bite-2", "bite-3", "bite-4", "bowl-empty");
    }, 260);
  }

  function feedLater(fn, delay) {
    const timer = setTimeout(() => {
      S.feedTimers = S.feedTimers.filter((entry) => entry !== timer);
      fn();
    }, delay);
    S.feedTimers.push(timer);
    return timer;
  }

  function feed() {
    trace('feed');
    if (S.dragging) return;
    if (S.mode === "eat" && S.busy) return;
    if (S.pendingFeed) return;

    S.lastInteraction = Date.now();
    hideHint();
    clearBehaviorTimers();
    clearTalkTimer();
    cancelFeed();
    stopRoam();
    S.busy = true;

    // Floating? Come down to the ground first, then eat there.
    if (S.air && S.metrics) {
      S.pendingFeed = true;
      const x = S.pos ? S.pos.x : (S.metrics.bounds.minX + S.metrics.bounds.maxX) / 2;
      const target = clampTarget(x, S.metrics.groundY);
      const height = S.pos ? Math.max(0, S.metrics.groundY - S.pos.y) : 200;
      const pace = scaledSpeed(Math.max(ROAM.descentSpeed, height / 1.2));
      moveTo({ x: target.x, y: target.y, mode: "float" }, pace);
      clearTimeout(S.feedFallback);
      S.feedFallback = setTimeout(() => {
        if (!S.pendingFeed) return;
        S.pendingFeed = false;
        S.feedFallback = null;
        beginFeed();
      }, (height / pace) * 1000 + 1600);
      return;
    }

    beginFeed();
  }

  function beginFeed() {
    trace('beginFeed');
    S.pendingFeed = false;
    clearTimeout(S.feedFallback);
    S.feedFallback = null;
    S.busy = true;

    petWrap.classList.remove(
      "bite-1", "bite-2", "bite-3", "bite-4", "bowl-empty", "is-happy"
    );
    setMode("eat");
    requestAnimationFrame(() => petWrap.classList.add("bowl-show"));
    playSound("pop");
    say(pickLine("eatStart"), { duration: 1700 });

    const biteTimes = [900, 1600, 2300, 3000];
    biteTimes.forEach((time, index) => {
      feedLater(() => {
        petWrap.classList.remove("bite-1", "bite-2", "bite-3", "bite-4");
        petWrap.classList.add(`bite-${index + 1}`);
        playSound("munch");
        const bowl = document.getElementById("bowlScene").getBoundingClientRect();
        spawnFx("rice", 5, {
          x: bowl.left + bowl.width * 0.5 + rand(-8, 8),
          y: bowl.top + bowl.height * 0.4 + rand(-4, 4)
        });
      }, time);
    });

    feedLater(() => {
      petWrap.classList.add("bowl-empty", "is-happy");
      petWrap.classList.remove("bite-1", "bite-2", "bite-3", "bite-4");
      playSound("happy");
      const reward = rollFeedQuota();
      say(`${pickLine("eatEnd")} ${reward.text}`, { duration: 5200 });
      spawnFx("heart", 6, headOrigin());
      spawnFx("spark", 5, headOrigin());
    }, 3700);

    feedLater(() => {
      petWrap.classList.remove("bowl-show", "is-happy");
      feedLater(() => {
        petWrap.classList.remove("bite-1", "bite-2", "bite-3", "bite-4", "bowl-empty");
        if (!S.dragging) {
          S.busy = false;
          setMode(S.air ? "float" : "idle");
          scheduleBehavior(rand(2600, 5600));
          scheduleSafeReturn(300);
        }
      }, 500);
    }, 6500);
  }

  // ---------------------------------------------------------------------
  // Drag & click
  // ---------------------------------------------------------------------

  let dragState = null;
  let suppressClick = false;
  let lastClickAt = 0;

  hitArea.addEventListener("pointerdown", (event) => {
    if (event.button !== 0) return;
    event.preventDefault();
    clearTimeout(S.safeReturnTimer);
    S.safeReturnTimer = null;
    dragState = {
      pointerId: event.pointerId,
      screenX: event.screenX,
      screenY: event.screenY,
      started: false
    };
    suppressClick = false;
    try {
      hitArea.setPointerCapture(event.pointerId);
    } catch (error) {
      /* ignore */
    }
  });

  window.addEventListener("pointermove", (event) => {
    if (!dragState || event.pointerId !== dragState.pointerId) return;
    const dx = event.screenX - dragState.screenX;
    const dy = event.screenY - dragState.screenY;

    if (!dragState.started && Math.hypot(dx, dy) > 5) {
      dragState.started = true;
      suppressClick = true;
      clearBehaviorTimers();
      clearTalkTimer();
      cancelFeed();
      S.pendingFeed = false;
      clearTimeout(S.feedFallback);
      S.feedFallback = null;
      clearTimeout(S.arriveWatchdog);
      S.arriveWatchdog = null;
      S.target = null;
      S.returning = false;
      S.busy = true;
      S.dragging = true;
      S.lastInteraction = Date.now();
      setMode("drag");
      hideBubble();
      post({
        type: "dragStart",
        screenX: dragState.screenX,
        screenY: dragState.screenY
      });
    }

    if (dragState.started) {
      post({ type: "dragMove", screenX: event.screenX, screenY: event.screenY });
    }
  });

  function endDrag(event) {
    if (!dragState) return;
    if (event && event.pointerId !== dragState.pointerId) return;
    if (dragState.started) {
      post({ type: "dragEnd" });
      S.dragging = false;
      S.busy = false;
      setMode(S.air ? "float" : "idle");
      S.lastInteraction = Date.now();
      // Let the native position report arrive, then move out of the keep-out
      // if the user dropped the pet on top of the central work area.
      setTimeout(() => scheduleSafeReturn(ROAM.safeReturnDelayMs), 250);
      scheduleBehavior(rand(2600, 4600));
      spawnFx("dust", 2, footOrigin());
    }
    dragState = null;
  }

  window.addEventListener("pointerup", endDrag);
  window.addEventListener("pointercancel", endDrag);

  hitArea.addEventListener("click", (event) => {
    if (suppressClick) {
      suppressClick = false;
      return;
    }
    const now = Date.now();
    if (event.detail >= 2 || now - lastClickAt < 310) {
      clearTimeout(S.clickTimer);
      S.clickTimer = null;
      lastClickAt = 0;
      feed();
      return;
    }
    lastClickAt = now;
    clearTimeout(S.clickTimer);
    S.clickTimer = setTimeout(() => {
      S.clickTimer = null;
      handleTap();
    }, 245);
  });

  hitArea.addEventListener("contextmenu", (event) => {
    event.preventDefault();
    post({ type: "contextMenu" });
  });

  // Prevent WebKit's own image / SVG dragging.
  hitArea.addEventListener("dragstart", (event) => event.preventDefault());
  window.addEventListener("dragover", (event) => event.preventDefault());

  // ---------------------------------------------------------------------
  // Native callbacks
  // ---------------------------------------------------------------------

  function setWandering(enabled) {
    S.wandering = !!enabled;
    if (!S.wandering) {
      clearBehaviorTimers();
      stopRoam();
      if (S.mode === "walk" || S.mode === "run" || S.mode === "float") {
        setMode(S.air ? "float" : "idle");
      }
    } else {
      scheduleBehavior(rand(1600, 3600));
    }
    post({ type: "settings", wandering: S.wandering });
  }

  function setSound(enabled) {
    S.soundOn = !!enabled;
    post({ type: "settings", soundOn: S.soundOn });
  }

  function setLifeReminders(enabled) {
    S.lifeReminders = !!enabled;
    if (S.lifeReminders) {
      setTimeout(() => checkLifeSchedule(), 300);
    }
  }

  function setHidden(hidden) {
    S.hidden = !!hidden;
    if (!S.hidden) return;
    clearBehaviorTimers();
    clearTalkTimer();
    clearTimeout(S.clickTimer);
    S.clickTimer = null;
    stopRoam();
    cancelFeed();
    hideBubble();
    S.busy = false;
    setMode(S.air ? "float" : "idle");
  }

  function welcome() {
    if (bubble.classList.contains("show")) {
      scheduleBehavior(rand(2600, 4200));
      return;
    }
    S.hidden = false;
    S.lastInteraction = Date.now();
    stopRoam();
    S.busy = true;
    setMode("talk");
    say(`${greetingForNow()}我是${S.petName}。单击我会说话，双击请我吃白米饭～`, { duration: 4600 });
    playSound("happy");
    spawnFx("spark", 5, headOrigin());
    S.talkTimer = setTimeout(() => {
      S.busy = false;
      setMode(S.air ? "float" : "idle");
      scheduleBehavior(rand(2600, 4200));
      scheduleSafeReturn(300);
    }, 2800);
  }

  function onRecenter() {
    clearBehaviorTimers();
    clearTalkTimer();
    clearTimeout(S.arriveWatchdog);
    S.arriveWatchdog = null;
    S.target = null;
    S.returning = false;
    S.air = false;
    petWrap.classList.remove("is-air");
    if (!S.busy) {
      setMode("idle");
      scheduleBehavior(rand(2200, 4200));
    }
    spawnFx("spark", 3, headOrigin());
  }

  function onShown() {
    S.hidden = false;
    if (!S.previewing) {
      const showedLifeEvent = checkLifeSchedule();
      if (!showedLifeEvent) {
        say("我回来啦，打工人。", { duration: 2600 });
        scheduleBehavior(rand(2000, 4000));
      }
      scheduleSafeReturn(300);
    }
  }

  // ---------------------------------------------------------------------
  // Snapshot previews
  // ---------------------------------------------------------------------

  function preview(mode) {
    S.previewing = true;
    hideHint();
    clearBehaviorTimers();
    clearTalkTimer();
    clearTimeout(S.clickTimer);
    clearTimeout(S.arriveWatchdog);
    S.arriveWatchdog = null;
    S.target = null;
    S.returning = false;
    stopRoam();
    cancelFeed();
    hideBubble();
    S.busy = false;
    S.dragging = false;
    S.air = false;
    petWrap.classList.remove("is-happy", "bowl-show", "is-air");

    if (mode === "float") {
      S.air = true;
      petWrap.classList.add("is-air");
      setMode("float");
      return;
    }

    if (mode === "eat") {
      S.busy = true;
      setMode("eat");
      petWrap.classList.add("bowl-show", "bite-2");
      return;
    }

    if (mode === "talk") {
      S.busy = true;
      setMode("talk");
      say(`你好呀！我是${S.petName}，今天也要好好吃饭哦。`, { duration: 8000, instant: true });
      return;
    }

    if (mode === "life") {
      S.busy = true;
      setMode("talk");
      say(`${clockLabel(S.lifeSchedule.workEnd)}，下班！今天也辛苦啦，打工人。`, { duration: 8000, instant: true });
      return;
    }

    if (mode === "happy") {
      setMode("idle");
      petWrap.classList.add("is-happy");
      spawnFx("heart", 4, headOrigin());
      return;
    }

    setMode(mode === "walk" || mode === "run" ? mode : "idle");
    if (mode === "run") {
      spawnFx("dust", 3, footOrigin());
    }
  }

  // ---------------------------------------------------------------------
  // Debug helpers (smoke test / snapshot tooling)
  // ---------------------------------------------------------------------

  function debugState() {
    return JSON.stringify({
      mode: S.mode,
      scale: S.scale,
      busy: S.busy,
      pendingFeed: S.pendingFeed,
      air: S.air,
      trace: S.trace,
      freeRoam: S.freeRoam,
      returning: S.returning,
      pos: S.pos,
      target: S.target,
      metrics: S.metrics,
      petRect: S.petRect,
      petScreen: petScreenRect(S.pos),
      bubbleBelow: bubble.classList.contains("below"),
      bubbleShift: bubble.style.getPropertyValue("--bubble-shift"),
      bubbleRect: (() => {
        const rect = bubble.getBoundingClientRect();
        return { x: rect.left, y: rect.top, w: rect.width, h: rect.height };
      })(),
      unsafe: isUnsafeAt(S.pos),
      keepOut: keepOutRect(),
      stats: S.roamStats
    });
  }

  // ---------------------------------------------------------------------
  // Boot
  // ---------------------------------------------------------------------

  function hideHint() {
    hint.classList.add("hide");
  }

  applyLifeSchedule(S.lifeSchedule);
  setName(S.petName);

  setTimeout(hideHint, 12000);
  setTimeout(checkLifeSchedule, 7000);
  setInterval(checkLifeSchedule, 30000);

  setTimeout(() => {
    measurePetRect();
    updatePetLift();
    sendHitbox();
    post({ type: "ready" });
    if (!S.previewing) scheduleBehavior(rand(4500, 7000));
  }, 280);

  window.addEventListener("resize", () => {
    measurePetRect();
    updatePetLift();
    sendHitbox();
  });
  window.addEventListener("load", () => {
    measurePetRect();
    updatePetLift();
    sendHitbox();
  });

  window.PetAPI = {
    sayRandom: () => {
      if (S.mode === "eat") {
        say(pickLine("eatTalk"), { duration: 2200 });
        return;
      }
      S.lastInteraction = Date.now();
      talkFor(pickTalkLine(), 1800);
    },
    say: (text) => say(text),
    feed,
    setWandering,
    setSound,
    setLifeReminders,
    setLifeSchedule,
    setName,
    setAvatar,
    setMoveSpeed,
    setHidden,
    setFreeRoam,
    setMetrics,
    setScale,
    onPosition,
    onArrived,
    checkLifeSchedule,
    welcome,
    onRecenter,
    onShown,
    preview,
    hideBubble,
    debugState,
    debugDrop: () => {
      scheduleSafeReturn(0);
      return true;
    },
    debugSafeTargetTest: () => {
      if (!S.metrics) return 'no-metrics';
      const b = S.metrics.bounds;
      const points = [
        { x: (b.minX + b.maxX) / 2, y: (b.minY + b.maxY) / 2 },
        { x: b.minX, y: b.minY },
        { x: b.maxX, y: b.maxY }
      ];
      return JSON.stringify(points.map((point) => ({
        point: point,
        unsafe: isUnsafeAt(point),
        safe: nearestSafeTarget(point)
      })));
    },
    debugFloat: () => {
      if (!S.metrics) return false;
      S.previewing = false;
      S.busy = false;
      S.dragging = false;
      clearBehaviorTimers();
      // Deterministic top-center perch, useful for smoke tests and previews.
      const bounds = S.metrics.bounds;
      const target = {
        x: (bounds.minX + bounds.maxX) / 2,
        y: bounds.minY,
        mode: "float"
      };
      moveTo(target, 320);
      return true;
    },
    debugWalk: () => {
      S.previewing = false;
      S.busy = false;
      S.dragging = false;
      clearBehaviorTimers();
      if (!S.metrics) return false;
      const target = clampTarget(
        rand(S.metrics.bounds.minX, S.metrics.bounds.maxX),
        S.metrics.groundY
      );
      moveTo({ x: target.x, y: target.y, mode: "walk" });
      return true;
    }
  };
})();
