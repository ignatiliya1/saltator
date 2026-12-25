// saltator site. PAL: the colors saltator makes from each wallpaper (its colors.json), dark and light;
// wall/NAME.webp and wall/NAME-light.webp are the real desktop in them
{
const PAL = {"starry":{"dark":{"bg":"#111318","bg_alt":"#282a2f","outer":"#0c0e13","mid":"#bec6dc","dim":"#8e9099","fg":"#aac7ff","bright":"#d7e3ff","text":"#e2e2e9"},"light":{"bg":"#f9f9ff","bg_alt":"#e7e8ee","outer":"#d9d9e0","mid":"#565e71","dim":"#74777f","fg":"#415f91","bright":"#001b3e","text":"#191c20"}},"wave":{"dark":{"bg":"#15130c","bg_alt":"#2c2a21","outer":"#100e07","mid":"#d0c7a2","dim":"#969180","fg":"#d8c770","bright":"#f5e389","text":"#e8e2d4"},"light":{"bg":"#fff9ec","bg_alt":"#eee8da","outer":"#dfdacc","mid":"#655f40","dim":"#7b7768","fg":"#6b5e10","bright":"#211c00","text":"#1e1c13"}},"cliffs":{"dark":{"bg":"#1a110f","bg_alt":"#322825","outer":"#140c0a","mid":"#e7bdb1","dim":"#a08d87","fg":"#ffb59e","bright":"#ffdbd0","text":"#f1dfda"},"light":{"bg":"#fff8f6","bg_alt":"#f7e4df","outer":"#e8d6d1","mid":"#77574d","dim":"#85736e","fg":"#8f4c36","bright":"#3a0b00","text":"#231917"}},"fog":{"dark":{"bg":"#111318","bg_alt":"#272a2f","outer":"#0c0e13","mid":"#bcc7db","dim":"#8d9199","fg":"#a4c9fe","bright":"#d4e3ff","text":"#e1e2e9"},"light":{"bg":"#f8f9ff","bg_alt":"#e7e8ee","outer":"#d9dae0","mid":"#545f71","dim":"#73777f","fg":"#3b608f","bright":"#001c39","text":"#191c20"}},"ninth":{"dark":{"bg":"#1a120e","bg_alt":"#322823","outer":"#140c09","mid":"#e6beab","dim":"#a08d84","fg":"#ffb690","bright":"#ffdbca","text":"#f0dfd8"},"light":{"bg":"#fff8f6","bg_alt":"#f6e5dd","outer":"#e8d7cf","mid":"#765848","dim":"#85736b","fg":"#8d4e2a","bright":"#331100","text":"#221a15"}},"forest":{"dark":{"bg":"#16130b","bg_alt":"#2d2a21","outer":"#100e07","mid":"#d2c6a1","dim":"#969080","fg":"#dcc66e","bright":"#f9e287","text":"#e9e2d4"},"light":{"bg":"#fff9ee","bg_alt":"#eee7da","outer":"#e0d9cc","mid":"#665e40","dim":"#7c7767","fg":"#6e5d0e","bright":"#221b00","text":"#1e1b13"}},"sunrise":{"dark":{"bg":"#11140f","bg_alt":"#272b25","outer":"#0b0f0a","mid":"#bbcbb2","dim":"#8d9387","fg":"#a4d397","bright":"#bff0b1","text":"#e1e4da"},"light":{"bg":"#f8fbf1","bg_alt":"#e6e9e0","outer":"#d8dbd2","mid":"#53634e","dim":"#73796e","fg":"#3f6837","bright":"#002201","text":"#191d17"}},"earthrise":{"dark":{"bg":"#13140d","bg_alt":"#2a2b23","outer":"#0e0f08","mid":"#c5c9a8","dim":"#919283","fg":"#bfce7f","bright":"#dbea98","text":"#e4e3d7"},"light":{"bg":"#fbfaed","bg_alt":"#eae9dc","outer":"#dbdbce","mid":"#5c6146","dim":"#77786a","fg":"#576421","bright":"#181e00","text":"#1b1c15"}}};

const names = { starry: "The Starry Night", wave: "The Great Wave", cliffs: "Cosmic Cliffs", fog: "Sea of Fog", ninth: "The Ninth Wave", forest: "Morning in a Pine Forest", sunrise: "Impression, Sunrise", earthrise: "Earthrise" };
const pages = [["hello", "hello"], ["wall", "wallpaper"], ["look", "look around"], ["inside", "what's inside"], ["wm", "window manager"], ["keys", "keys"], ["install", "install"]];
const shots = [
  ["panel", "sound for each app, brightness, wifi, bluetooth and power."],
  ["picker", "every wallpaper you have, 19 palettes, two colors or the picture as it is."],
  ["settings", "everything can be changed here, and changes apply at once."],
  ["launcher", "apps, and also a calculator, commands, clipboard history, emoji and colors."],
  ["windows", "the terminal and its apps take the same colors."],
  ["overview", "every workspace with its windows."],
  ["guide", "opens once after the install. this page is made to look like it."],
  ["login", "the login screen follows the wallpaper too."],
];
const features = [
  ["Bar", "", "workspaces, music, clock, tray, volume, network, updates. any edge of the screen, several shapes."],
  ["Dock", "", "your favorite apps, with window previews and badges."],
  ["Control panel", "Super+S", "a volume for each app, brightness, night light, wifi, bluetooth, tools, power."],
  ["Launcher", "Super+R", "apps, = calculator, > commands, / clipboard, ! emoji, # colors."],
  ["Wallpapers", "Super+Shift+W", "still or animated. every new one recolors the desktop and your apps."],
  ["Desktop widgets", "", "clock, calendar, weather, music, lyrics, visualizer, Discord messages, most of them in several looks."],
  ["Lock screen", "Super+L", "locks and turns the screen off when you're away. the login screen matches."],
  ["Screenshots", "Super+Shift+S", "an editor with arrows and stickers, text and QR codes from the screen, recordings and GIFs."],
  ["Notifications", "Super+N", "with a history. do not disturb also quiets chat apps, except calls."],
  ["Batteries", "", "laptop, mouse, keyboard, headset, gamepad."],
  ["Settings", "Super+,", "keys, mouse, monitors, fonts, default apps. in English and Russian."],
  ["Fun", "", "rain, snow, seasons, screensavers, pranks, pixel trophies."],
];
const comps = [
  ["umbriel", "tiles windows by itself. saltator is made for this one first."],
  ["hyprland", "tiles windows by itself. needs version 0.57 or newer."],
  ["niri", "windows stand side by side in an endless row that you scroll."],
  ["sway", "tiles windows, you decide where the screen splits."],
];
const distros = [
  ["Arch, CachyOS", "supported, with all four"],
  ["Fedora 45+", "new. Umbriel, niri or sway, the first install takes about 25 minutes"],
  ["Void", "new. Umbriel, niri or sway"],
  ["EndeavourOS, Garuda", "should work, not tested"],
];
const keys = [
  ["Super+R", "open apps, search, calculate"], ["Super+Q", "terminal"], ["Super+Tab", "see every workspace and window"], ["Super+C", "close the window"],
  ["Super+S", "sound, wifi, bluetooth, power"], ["Super+,", "settings"], ["Super+Shift+W", "change the wallpaper"], ["Super+Shift+S", "screenshot or record"],
];

// ---- English -> Russian (the page is written in English; data-t elements and the lists above switch)
const RU = {
  "a two-tone desktop for Linux that recolors itself from your wallpaper.": "двухцветный рабочий стол для Linux, который перекрашивается под ваши обои.",
  "for Umbriel, Hyprland, niri and sway, on Arch, Fedora and Void.": "для Umbriel, Hyprland, niri и sway, на Arch, Fedora и Void.",
  "copy": "копировать", "copied": "скопировано", "look around": "осмотреться", "next": "дальше", "back": "назад", "to the top": "наверх",
  "hello": "начало", "wallpaper": "обои", "what's inside": "что внутри", "window manager": "оконный менеджер", "keys": "клавиши", "install": "установка",
  "Pick a wallpaper": "Выберите обои", "the colors of everything come from it. here too: click one.": "цвета всего берутся с них. здесь тоже: нажмите на любые.",
  "dark": "тёмная", "light": "светлая",
  "The Starry Night": "Звёздная ночь", "The Great Wave": "Большая волна", "Cosmic Cliffs": "Космические утёсы", "Sea of Fog": "Странник над морем тумана",
  "The Ninth Wave": "Девятый вал", "Morning in a Pine Forest": "Утро в сосновом лесу", "Impression, Sunrise": "Впечатление. Восходящее солнце", "Earthrise": "Восход Земли",
  "Look around": "Осмотритесь", "panel": "панель", "picker": "выбор обоев", "settings": "настройки", "launcher": "лаунчер", "windows": "окна", "overview": "обзор", "guide": "первый запуск", "login": "экран входа",
  "sound for each app, brightness, wifi, bluetooth and power.": "звук каждого приложения, яркость, wi-fi, bluetooth и питание.",
  "every wallpaper you have, 19 palettes, two colors or the picture as it is.": "все ваши обои, 19 палитр, два цвета или картинка как есть.",
  "everything can be changed here, and changes apply at once.": "здесь меняется всё, и сразу применяется.",
  "apps, and also a calculator, commands, clipboard history, emoji and colors.": "приложения, а ещё калькулятор, команды, история буфера, эмодзи и цвета.",
  "the terminal and its apps take the same colors.": "терминал и программы в нём берут те же цвета.",
  "every workspace with its windows.": "все рабочие столы с их окнами.",
  "opens once after the install. this page is made to look like it.": "открывается один раз после установки. эта страница сделана похожей на него.",
  "the login screen follows the wallpaper too.": "экран входа тоже следует за обоями.",
  "What's inside": "Что внутри", "Bar": "Бар", "Dock": "Док", "Control panel": "Панель управления", "Launcher": "Лаунчер", "Wallpapers": "Обои", "Desktop widgets": "Виджеты",
  "Lock screen": "Экран блокировки", "Screenshots": "Скриншоты", "Notifications": "Уведомления", "Batteries": "Батареи", "Settings": "Настройки", "Fun": "Веселье",
  "workspaces, music, clock, tray, volume, network, updates. any edge of the screen, several shapes.": "рабочие столы, музыка, часы, трей, громкость, сеть, обновления. у любого края экрана, разной формы.",
  "your favorite apps, with window previews and badges.": "любимые приложения, с превью окон и значками уведомлений.",
  "a volume for each app, brightness, night light, wifi, bluetooth, tools, power.": "громкость каждого приложения, яркость, ночной свет, wi-fi, bluetooth, инструменты, питание.",
  "apps, = calculator, > commands, / clipboard, ! emoji, # colors.": "приложения, = калькулятор, > команды, / буфер, ! эмодзи, # цвета.",
  "still or animated. every new one recolors the desktop and your apps.": "обычные или живые. каждые новые перекрашивают рабочий стол и приложения.",
  "clock, calendar, weather, music, lyrics, visualizer, Discord messages, most of them in several looks.": "часы, календарь, погода, музыка, текст песни, визуализатор, сообщения Discord, почти все в нескольких видах.",
  "locks and turns the screen off when you're away. the login screen matches.": "блокирует и гасит экран, пока вас нет. экран входа в том же стиле.",
  "an editor with arrows and stickers, text and QR codes from the screen, recordings and GIFs.": "редактор со стрелками и стикерами, текст и QR-коды с экрана, записи и GIF.",
  "with a history. do not disturb also quiets chat apps, except calls.": "с историей. «не беспокоить» глушит и мессенджеры, кроме звонков.",
  "laptop, mouse, keyboard, headset, gamepad.": "ноутбук, мышь, клавиатура, гарнитура, геймпад.",
  "keys, mouse, monitors, fonts, default apps. in English and Russian.": "клавиши, мышь, мониторы, шрифты, приложения по умолчанию. на русском и английском.",
  "rain, snow, seasons, screensavers, pranks, pixel trophies.": "дождь, снег, времена года, заставки, розыгрыши, пиксельные трофеи.",
  "Window manager": "Оконный менеджер", "Which one": "Какой", "Which system": "Какая система",
  "tiles windows by itself. saltator is made for this one first.": "сам раскладывает окна. saltator в первую очередь сделан для него.",
  "tiles windows by itself. needs version 0.57 or newer.": "сам раскладывает окна. нужна версия 0.57 или новее.",
  "windows stand side by side in an endless row that you scroll.": "окна стоят рядом в бесконечном ряду, который вы прокручиваете.",
  "tiles windows, you decide where the screen splits.": "раскладывает окна, а где делить экран, решаете вы.",
  "supported, with all four": "поддерживаются, со всеми четырьмя",
  "new. Umbriel, niri or sway, the first install takes about 25 minutes": "новое. Umbriel, niri или sway, первая установка идёт около 25 минут",
  "new. Umbriel, niri or sway": "новое. Umbriel, niri или sway", "should work, not tested": "должно работать, не проверялось",
  "Keys to know": "Полезные клавиши", "Super is the key with the Windows logo. every key can be changed in the settings.": "Super это клавиша с логотипом Windows. любую клавишу можно сменить в настройках.",
  "open apps, search, calculate": "открыть приложения, поиск, калькулятор", "terminal": "терминал", "see every workspace and window": "все столы и окна", "close the window": "закрыть окно",
  "sound, wifi, bluetooth, power": "звук, wi-fi, bluetooth, питание", "change the wallpaper": "сменить обои", "screenshot or record": "скриншот или запись",
  "Install": "Установка", "one line": "одной строкой", "or from a clone": "или из клона",
  "it asks a few questions, and nothing changes until you press install. your old configs are saved first and come back when you uninstall.": "он задаст пару вопросов, и до кнопки «установить» ничего не меняется. старые конфиги сначала сохраняются и вернутся при удалении.",
  "read more": "подробнее", "ask or report a problem": "спросить или сообщить о проблеме", "MIT license": "лицензия MIT", "made with": "сделано на",
  "the pictures: Van Gogh, Hokusai, Friedrich, Aivazovsky, Shishkin, Monet, NASA. all public domain.": "картины: Ван Гог, Хокусай, Фридрих, Айвазовский, Шишкин, Моне, NASA. всё в общественном достоянии.",
};
let lang = "en", wall = "starry", mode = "dark", shot = "panel", comp = "umbriel";
const t = s => lang === "ru" ? (RU[s] ?? s) : s;
const $ = id => document.getElementById(id);
const all = q => [...document.querySelectorAll(q)];
const esc = s => String(s).replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
const caps = k => `<span class="caps">${k.split("+").map(x => `<kbd>${esc(x)}</kbd>`).join("")}</span>`;
const save = () => { try { localStorage.setItem("saltator-guide", JSON.stringify({ wall, mode, lang })); } catch (e) {} };

// ---- what doesn't depend on the language: strip, back / next, letters, columns
$("strip").innerHTML = pages.map(([id]) => `<a href="#${id}"><span></span></a>`).join("");
$("name").innerHTML = [..."saltator"].map((c, i) => `<i style="--n:${i};color:color-mix(in srgb, var(--fg), var(--bright) ${Math.round(i / 7 * 100)}%)">${c}</i>`).join("");
$("cols").innerHTML = Array.from({ length: 16 }, (_, i) => `<i style="--n:${i}"></i>`).join("");
pages.forEach(([id], i) => {
  const n = document.createElement("div");
  n.className = "nav rise";
  n.innerHTML = i === 0 ? `<a class="btn on" href="#${pages[1][0]}" data-t>look around</a>`
    : `<a class="btn" href="#${pages[i - 1][0]}" data-t>back</a>` + (pages[i + 1] ? `<a class="btn on" href="#${pages[i + 1][0]}" data-t>next</a>` : `<a class="btn on" href="#hello" data-t>to the top</a>`);
  $(id).append(n);
});

// ---- titles type themselves the first time they are seen
function title(h, typed) {
  clearInterval(h.timer);
  const full = t(h.dataset.en);
  h.setAttribute("aria-label", full);
  let n = typed || still ? full.length : 0;
  const draw = () => { h.innerHTML = `<span>${esc(full.slice(0, n))}</span>${n < full.length ? "<i>█</i>" : ""}`; };
  draw();
  if (n < full.length) h.timer = setInterval(() => { n++; draw(); if (n >= full.length) clearInterval(h.timer); }, 38);
}

function render() {
  document.documentElement.lang = lang;
  $("lang").textContent = lang === "en" ? "RU" : "EN";
  for (const el of all("[data-t]")) {
    el.dataset.en ??= el.textContent;
    if (el.tagName !== "H2") el.textContent = t(el.dataset.en);
    else if (el.closest("section").classList.contains("seen")) title(el, true);
  }
  all("#strip a span").forEach((s, i) => { s.textContent = t(pages[i][1]); s.parentElement.ariaLabel = s.textContent; });
  $("walls").innerHTML = Object.keys(PAL).map(k => `<button type="button" data-k="${k}" title="${esc(t(names[k]))}"><img src="wall/${k}-thumb.webp" alt="${esc(t(names[k]))}" width="440" height="248"></button>`).join("");
  $("tabs").innerHTML = shots.map(([k]) => `<button class="btn" type="button" role="tab" data-k="${k}">${esc(t(k))}</button>`).join("");
  $("features").innerHTML = features.map(([n, k, d]) => `<div class="rise"><dt>${esc(t(n))}${k ? caps(k) : ""}</dt><dd>${esc(t(d))}</dd></div>`).join("");
  $("comps").innerHTML = comps.map(([k]) => `<button class="btn" type="button" data-k="${k}">${k}</button>`).join("");
  $("distros").innerHTML = distros.map(([n, d]) => `<dt>${esc(n)}</dt><dd>${esc(t(d))}</dd>`).join("");
  $("keyList").innerHTML = keys.map(([k, d]) => `<li class="rise">${caps(k)}<span>${esc(t(d))}</span></li>`).join("");
  for (const s of all("section")) [...s.querySelectorAll(".rise")].forEach((r, i) => r.style.setProperty("--i", Math.min(i, 12)));
  showShot(); showComp(); marks();
}
function marks() {
  for (const b of all("#walls button")) { b.classList.toggle("on", b.dataset.k === wall); b.ariaPressed = b.dataset.k === wall; }
  $("dark").classList.toggle("on", mode === "dark");
  $("light").classList.toggle("on", mode === "light");
}

// ---- a wallpaper: columns in the new color grow over the page, then it takes the rest of the palette
let front = 0, busy = 0;
function colors() {
  const s = document.documentElement.style;
  for (const [k, v] of Object.entries(PAL[wall][mode])) s.setProperty("--" + k.replace("_", "-"), v);
  s.setProperty("--pic", `url(wall/${wall}-bg.webp)`);
  s.colorScheme = mode;
}
function photo() {
  const p = all(".photo");
  front = 1 - front;
  p[front].style.backgroundImage = `url(wall/${wall}-bg.webp)`;
  p[front].classList.add("on");
  p[1 - front].classList.remove("on");
}
function setWall(k, m) {
  wall = k; mode = m;
  marks(); save();
  const file = `wall/${k}${m === "light" ? "-light" : ""}.webp`, img = new Image(), me = ++busy;
  img.onload = () => { if (me === busy) { $("desk").src = file; $("desk").alt = t(names[k]); } };
  img.src = file;
  const c = $("cols");
  c.classList.remove("up");
  for (const i of c.children) i.style.background = PAL[k][m].bg;
  void c.offsetWidth;
  if (!still) c.classList.add("up");
  setTimeout(() => { if (me === busy) { colors(); photo(); } }, still ? 0 : 420);
  setTimeout(() => { if (me === busy) c.classList.remove("up"); }, 900);
}
$("walls").addEventListener("click", e => { const b = e.target.closest("button"); if (b) setWall(b.dataset.k, mode); });
$("dark").addEventListener("click", () => setWall(wall, "dark"));
$("light").addEventListener("click", () => setWall(wall, "light"));

// ---- screenshots
function showShot() {
  const s = shots.find(x => x[0] === shot);
  for (const b of all("#tabs button")) { b.classList.toggle("on", b.dataset.k === shot); b.ariaSelected = b.dataset.k === shot; }
  if (!$("shot").src.endsWith(shot + ".jpg")) $("shot").src = shot + ".jpg";
  $("shotLink").href = shot + ".jpg";
  $("shot").alt = `${t(shot)}: ${t(s[1])}`;
  $("cap").textContent = t(s[1]);
}
$("tabs").addEventListener("click", e => { const b = e.target.closest("button"); if (b) { shot = b.dataset.k; showShot(); } });
$("tabs").addEventListener("keydown", e => {
  const d = { ArrowLeft: -1, ArrowRight: 1 }[e.key];
  if (!d) return;
  const b = all("#tabs button"), n = b[(b.findIndex(x => x.dataset.k === shot) + d + b.length) % b.length];
  shot = n.dataset.k; showShot(); n.focus();
});

// ---- the little screen: windows open one by one the way the compositor places them (left, top, width, height in %)
let count = 1;
function place() {
  const full = [2, 4, 96, 87], L = [2, 4, 47, 87], R = [51, 4, 47, 87], T = [51, 4, 47, 42], B = [51, 49, 47, 42];
  const at = comp === "niri" ? [[L], [L, R], [[-47, 4, 47, 87], L, R]][count - 1] : [[full], [L, R], [L, T, B]][count - 1];
  all("#screen .win").forEach((w, i) => {
    const p = at[i] ?? (comp === "niri" ? [51, 4, 47, 87] : [R, R, B][i]);
    w.classList.toggle("off", !at[i]);
    w.classList.toggle("new", i === count - 1);
    ["left", "top", "width", "height"].forEach((k, j) => { w.style[k] = p[j] + "%"; });
  });
}
function showComp() {
  for (const b of all("#comps button")) b.classList.toggle("on", b.dataset.k === comp);
  $("compSays").textContent = t(comps.find(c => c[0] === comp)[1]);
  place();
}
$("comps").addEventListener("click", e => { const b = e.target.closest("button"); if (b) { comp = b.dataset.k; count = 1; showComp(); } });
if (still) count = 3; else setInterval(() => { count = count % 3 + 1; place(); }, 1300);

// ---- keys light up one after the other
let lit = 0;
if (!still) setInterval(() => { all("#keyList li").forEach((l, i) => l.classList.toggle("lit", i === lit)); lit = (lit + 1) % keys.length; }, 800);

// ---- pixels drifting up
const cv = $("dust"), cx = cv.getContext("2d");
let tick = 0;
function dust() {
  const w = innerWidth, h = innerHeight;
  if (cv.width !== w || cv.height !== h) { cv.width = w; cv.height = h; }
  cx.clearRect(0, 0, w, h);
  cx.fillStyle = PAL[wall][mode].fg;
  for (let i = 0; i < 22; i++) {
    const px = (i % 3 + 1) * 4, speed = .6 + i * .37 % 1 * 1.6;
    cx.globalAlpha = .12 + i % 4 * .07;
    cx.fillRect(Math.round(i * .618034 % 1 * w + Math.sin(tick / 40 + i) * 18), Math.round(h + 20 - (tick * speed + i * .271 % 1 * (h + 40)) % (h + 40)), px, px);
  }
  tick++;
}
dust();
if (!still) setInterval(() => { if (!document.hidden) dust(); }, 50);

// ---- copy the install line
$("copy").addEventListener("click", async () => {
  try { await navigator.clipboard.writeText($("cmd").textContent); $("copy").textContent = t("copied"); }
  catch (e) { getSelection().selectAllChildren($("cmd")); }
  setTimeout(() => { $("copy").textContent = t("copy"); }, 1500);
});
$("lang").addEventListener("click", () => { lang = lang === "en" ? "ru" : "en"; save(); render(); });

// ---- start: last choice, else the starry night / dark / the browser's language
try {
  const s = JSON.parse(localStorage.getItem("saltator-guide") || "{}");
  if (Object.hasOwn(PAL, s.wall ?? "")) wall = s.wall;
  if (s.mode === "light" || s.mode === "dark") mode = s.mode;
  lang = s.lang === "ru" || s.lang === "en" ? s.lang : (navigator.language || "").startsWith("ru") ? "ru" : "en";
} catch (e) {}
const q = new URLSearchParams(location.search);     // ?wall=wave&mode=light&lang=ru
if (Object.hasOwn(PAL, q.get("wall") ?? "")) wall = q.get("wall");
if (["dark", "light"].includes(q.get("mode"))) mode = q.get("mode");
if (["en", "ru"].includes(q.get("lang"))) lang = q.get("lang");
colors(); photo(); render();
$("desk").src = `wall/${wall}${mode === "light" ? "-light" : ""}.webp`;

// ---- pages come up when they are seen; the strip fills up to the one in the middle of the screen
const seen = new IntersectionObserver(es => {
  for (const e of es) if (e.isIntersecting && !e.target.classList.contains("seen")) {
    e.target.classList.add("seen");
    const h = e.target.querySelector("h2");
    if (h) title(h);
    seen.unobserve(e.target);
  }
}, { rootMargin: "0px 0px -18% 0px" });
all("section").forEach(s => seen.observe(s));
function where() {
  const y = innerHeight / 2, end = scrollY + innerHeight >= document.documentElement.scrollHeight - 4;
  const n = end ? pages.length - 1 : pages.findLastIndex(([id]) => $(id).getBoundingClientRect().top <= y);
  all("#strip a").forEach((a, i) => { a.classList.toggle("on", i <= n); if (i === n) a.setAttribute("aria-current", "true"); else a.removeAttribute("aria-current"); });
}
addEventListener("scroll", where, { passive: true });
addEventListener("resize", where);
where();
}
