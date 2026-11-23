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
  const fxLayer = document.getElementById("fx");
  const hint = document.getElementById("hint");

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
      "我是小鲸，不是小鲸鱼，是很有礼貌的小鲸。",
      "桌面这么大，我想多走两步。",
      "你刚刚是不是想摸我头？允许了。",
      "白米饭……热热的，软软的，香香的。",
      "再点我，我就要开始讲鲸鱼冷知识了。",
      "我没有偷吃你的零食，我只是在检查保质期。",
      "今天的风是从窗口吹进来的，还是从风扇吹进来的？",
      "如果累了，就和小鲸一起发五分钟的呆。",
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
      "不要跟我谈理想，我的理想是 19 点下班。",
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
    drag: [
      "哇——要飞起来了！",
      "轻一点轻一点，我的米饭要洒了！",
      "这里是哪里？新家吗？",
      "放我下来也可以，不过这里风景不错。"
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
  // 打工人作息提醒（10:00 上班 / 12:00 下班 / 14:00 上班 / 19:00 下班）
  // ---------------------------------------------------------------------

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
        "9 点 45 了，打工人请做好上线准备，咖啡可以续上了。",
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
        "10 点整，打工人正式上线！今天也要稳定输出、适度摸鱼。",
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
        "11 点 45，打工人的胃已经开始打卡了。",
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
        "12 点，下班干饭！工作暂停，米饭启动。",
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
        "13 点 45，午休余额不足，请打工人准备返场。",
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
        "14 点，下午班开始！打工人加油，距离下班又近了一步。",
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
        "15 点半，打工人进入省电模式。摸鱼 5 分钟，算设备散热。",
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
        "18 点 45，下班倒计时 15 分钟。请停止接新需求。",
        "打工人请注意，摸鱼姿势可以提前调整了。",
        "再坚持一下，19 点一到，工位就封印不了你了。"
      ]
    },
    {
      id: "offwork",
      time: "19:00",
      grace: 30,
      fx: "heart",
      sound: "happy",
      lines: [
        "19 点，下班！今天也辛苦啦，打工人。",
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
        "22 点半，打工人该收工了。熬夜可以，但别拿明天的自己抵债。",
        "今天的工作到此为止，明天的烦恼明天再骂。",
        "该睡了。梦里没有 KPI，只有一大碗白米饭。"
      ]
    }
  ];

  for (const event of LIFE_SCHEDULE) {
    const [hour, minute] = event.time.split(":").map(Number);
    event.minutes = hour * 60 + minute;
  }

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

  function contextualWorkerLine() {
    const now = lifeNow();
    const minutes = now.minutes;

    if (minutes < 10 * 60) {
      return pick([
        `距离 10 点上班还有 ${formatRemaining(10 * 60 - minutes)}。打工人，先把早饭吃了。`,
        "早上的灵魂还没开机，身体已经先到工位了。",
        "现在点我，是想逃避上班吗？我懂，但饭还是要吃。",
        "如果已经在工位了，敬你一杯咖啡；如果还在被窝，敬你一个全勤奖。"
      ]);
    }

    if (minutes < 12 * 60) {
      return pick([
        `距离 12 点下班还有 ${formatRemaining(12 * 60 - minutes)}。我帮你数着呢。`,
        "上午摸鱼额度还剩多少？省着点用。",
        "打工人的上午：假装很忙，实际在等饭点。",
        "上班加油。撑到 12 点，白米饭就是你的战利品。"
      ]);
    }

    if (minutes < 14 * 60) {
      return pick([
        "午休中，打工人正在和白米饭深度交流。",
        `距离 14 点上班还有 ${formatRemaining(14 * 60 - minutes)}。能躺就躺。`,
        "别在午休时间找我，除非你带了饭。",
        "午休是打工人的合法续命时间，请勿打扰。"
      ]);
    }

    if (minutes < 19 * 60) {
      return pick([
        `距离 19 点下班还有 ${formatRemaining(19 * 60 - minutes)}。稳住，能赢。`,
        "下午班，先喝水，再假装很精神。",
        "摸鱼的时候记得把窗口切回来，老板来了。",
        "这个点还在上班的，都是今天的英雄。",
        "再撑一会儿，19 点之后你就是自由的鲸。"
      ]);
    }

    if (minutes < 22 * 60 + 30) {
      return pick([
        "19 点以后还在点我？打工人，你是不是忘了下班。",
        "下班了！现在你的 KPI 是好好吃饭。",
        "今天辛苦了，允许你多加一碗白米饭。",
        "工位已经下班，你的灵魂也是。"
      ]);
    }

    return pick([
      "这个点还不睡，明天的你会感谢现在的你吗？不会。",
      "打工人，熬夜可以，但别拿头发和白米饭抵债。",
      "夜深了，KPI 不会跑，但你的困意会。快去睡吧。",
      "小鲸也要闭眼了。明天 10 点，工位见。"
    ]);
  }

  function greetingForNow() {
    const minutes = lifeNow().minutes;
    if (minutes < 10 * 60) return "早安，打工人！";
    if (minutes < 12 * 60) return "上午好，打工人！";
    if (minutes < 14 * 60) return "午休时间到。";
    if (minutes < 19 * 60) return "下午好，打工人！";
    return "下班啦，打工人！";
  }

  // ---------------------------------------------------------------------
  // State
  // ---------------------------------------------------------------------

  const S = {
    mode: "idle",
    facing: 1,
    wandering: true,
    soundOn: true,
    lifeReminders: true,
    hidden: false,
    busy: false,
    dragging: false,
    previewing: false,
    lifeDayKey: "",
    firedLife: new Set(),
    lastInteraction: Date.now(),
    behaviorTimer: null,
    activityTimer: null,
    talkTimer: null,
    bubbleTimer: null,
    typingTimer: null,
    clickTimer: null,
    feedTimers: [],
    recentLines: []
  };

  // ---------------------------------------------------------------------
  // Mode / movement
  // ---------------------------------------------------------------------

  function setMode(mode) {
    if (S.mode !== mode) {
      for (const name of ["idle", "walk", "run", "eat", "talk", "drag"]) {
        petWrap.classList.remove(`state-${name}`);
      }
    }
    S.mode = mode;
    petWrap.classList.add(`state-${mode}`);
    applyFacing();
    sendMotion();
    sendHitboxSoon();
  }

  function applyFacing() {
    // The source artwork is intentionally never mirrored: the Claude badge,
    // the peace sign and the hair clip must stay exactly as drawn.
  }

  function flipFacing() {
    S.facing *= -1;
    applyFacing();
    sendMotion();
  }

  function motionVelocity() {
    if (!S.wandering || S.busy || S.dragging || S.previewing) return 0;
    if (S.mode === "walk") return 56 * S.facing;
    if (S.mode === "run") return 146 * S.facing;
    return 0;
  }

  function sendMotion() {
    post({ type: "setMotion", vx: Math.round(motionVelocity()) });
  }

  function sendHitbox() {
    const r = hitArea.getBoundingClientRect();
    post({ type: "hitbox", x: r.left, y: r.top, w: r.width, h: r.height });
  }

  function sendHitboxSoon() {
    requestAnimationFrame(sendHitbox);
  }

  // ---------------------------------------------------------------------
  // Autonomous behaviour
  // ---------------------------------------------------------------------

  function clearBehaviorTimers() {
    clearTimeout(S.behaviorTimer);
    clearTimeout(S.activityTimer);
    S.behaviorTimer = null;
    S.activityTimer = null;
  }

  function scheduleBehavior(delay) {
    clearTimeout(S.behaviorTimer);
    S.behaviorTimer = null;
    if (!S.wandering || S.busy || S.dragging || S.previewing) return;
    const wait = delay == null ? rand(3200, 7200) : delay;
    S.behaviorTimer = setTimeout(decideActivity, wait);
  }

  function decideActivity() {
    if (!S.wandering || S.busy || S.dragging || S.previewing) return;

    const roll = Math.random();
    if (roll < 0.42) {
      setMode("idle");
      scheduleBehavior(rand(2400, 5200));
    } else if (roll < 0.84) {
      beginWalk();
    } else {
      beginRun();
    }
  }

  function beginWalk() {
    clearBehaviorTimers();
    if (Math.random() < 0.38) flipFacing();
    setMode("walk");
    maybeSayStateLine("walk");
    scheduleStop(rand(2600, 6200));
  }

  function beginRun() {
    clearBehaviorTimers();
    if (Math.random() < 0.45) flipFacing();
    setMode("run");
    maybeSayStateLine("run");
    scheduleStop(rand(1700, 3600));
  }

  function scheduleStop(delay) {
    clearTimeout(S.activityTimer);
    S.activityTimer = setTimeout(() => {
      if (S.busy || S.dragging || S.previewing) return;
      if (S.mode === "walk" || S.mode === "run") {
        setMode("idle");
        scheduleBehavior(rand(2200, 5200));
      }
    }, delay);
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
    if (!text) return;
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
    return line;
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
    if (S.busy || S.dragging || S.previewing || !S.wandering) return;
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
    clearTalkTimer();
    clearBehaviorTimers();
    S.busy = true;
    setMode("talk");
    say(text);
    playSound("boop");
    spawnFx("heart", 2, headOrigin());
    S.talkTimer = setTimeout(() => {
      if (S.dragging || S.mode === "eat") return;
      S.busy = false;
      setMode("idle");
      scheduleBehavior(rand(2600, 6000));
    }, duration);
  }

  function notifyLife(event) {
    const text = chooseLine(event.lines);
    const effect = event.fx || "spark";
    const effectCount = effect === "rice" ? 6 : 4;

    if (S.mode === "eat") {
      say(text, { duration: 7000, typeSpeed: 19 });
      playSound(event.sound || "boop");
      spawnFx(effect, effectCount, headOrigin());
      return;
    }

    clearBehaviorTimers();
    clearTalkTimer();
    S.busy = true;
    setMode("talk");
    say(text, { duration: 7200, typeSpeed: 19 });
    playSound(event.sound || "boop");
    spawnFx(effect, effectCount, headOrigin());
    S.talkTimer = setTimeout(() => {
      if (S.dragging) return;
      S.busy = false;
      setMode("idle");
      scheduleBehavior(rand(2800, 5200));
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
    if (S.dragging) return;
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
      ? pick(["今天心情超好", "吃饱喝足，心情大好", "今天的小鲸特别好说话"])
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
    if (S.dragging) return;
    if (S.mode === "eat" && S.busy) return;

    S.lastInteraction = Date.now();
    hideHint();
    clearBehaviorTimers();
    clearTalkTimer();
    cancelFeed();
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
          setMode("idle");
          scheduleBehavior(rand(2600, 5600));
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
      S.busy = true;
      S.dragging = true;
      S.lastInteraction = Date.now();
      setMode("drag");
      post({
        type: "dragStart",
        screenX: dragState.screenX,
        screenY: dragState.screenY
      });
      hideBubble();
      if (Math.random() < 0.55) {
        say(pickLine("drag"), { duration: 2000 });
      }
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
      setMode("idle");
      S.lastInteraction = Date.now();
      scheduleBehavior(rand(2200, 4200));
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
      if (S.mode === "walk" || S.mode === "run") {
        setMode("idle");
      }
    } else {
      scheduleBehavior(rand(1600, 3600));
    }
    sendMotion();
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
  }

  function welcome() {
    if (bubble.classList.contains("show")) {
      scheduleBehavior(rand(2600, 4200));
      return;
    }
    S.hidden = false;
    S.lastInteraction = Date.now();
    S.busy = true;
    setMode("talk");
    say(`${greetingForNow()}我是小鲸。单击我会说话，双击请我吃白米饭～`, { duration: 4600 });
    playSound("happy");
    spawnFx("spark", 5, headOrigin());
    S.talkTimer = setTimeout(() => {
      S.busy = false;
      setMode("idle");
      scheduleBehavior(rand(2600, 4200));
    }, 2800);
  }

  function onBounce() {
    if (S.dragging || S.previewing) return;
    S.facing *= -1;
    applyFacing();
    sendMotion();
    if (S.mode === "run") spawnFx("dust", 3, footOrigin());
  }

  function onRecenter() {
    clearBehaviorTimers();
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
    cancelFeed();
    hideBubble();
    S.busy = false;
    S.dragging = false;
    petWrap.classList.remove("is-happy", "bowl-show");

    if (mode === "eat") {
      S.busy = true;
      setMode("eat");
      petWrap.classList.add("bowl-show", "bite-2");
      return;
    }

    if (mode === "talk") {
      S.busy = true;
      setMode("talk");
      say("你好呀！我是小鲸，今天也要好好吃饭哦。", { duration: 8000, instant: true });
      return;
    }

    if (mode === "life") {
      S.busy = true;
      setMode("talk");
      say("19 点，下班！今天也辛苦啦，打工人。", { duration: 8000, instant: true });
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
  // Boot
  // ---------------------------------------------------------------------

  function hideHint() {
    hint.classList.add("hide");
  }

  setTimeout(hideHint, 12000);
  setTimeout(checkLifeSchedule, 7000);
  setInterval(checkLifeSchedule, 30000);

  setTimeout(() => {
    sendHitbox();
    post({ type: "ready" });
    if (!S.previewing) scheduleBehavior(rand(4500, 7000));
  }, 280);

  window.addEventListener("resize", sendHitbox);
  window.addEventListener("load", sendHitbox);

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
    setHidden,
    checkLifeSchedule,
    welcome,
    onBounce,
    onRecenter,
    onShown,
    preview,
    hideBubble,
    debugWalk: () => {
      S.previewing = false;
      S.busy = false;
      S.dragging = false;
      clearBehaviorTimers();
      beginWalk();
    }
  };
})();
