// Cuenta regresiva para el 1 de enero de 2028, 00:00, en la hora local del iPhone.
const TARGET = "2028-01-01", YEAR = 2027;
const FULL = { maxWidth: "infinity", maxHeight: "infinity" }, LEFT = { maxWidth: "infinity", frameAlign: "leading" };

// Fechas (de start.js, tal cual)
const DAY = 86400000;
const dayAt = (year, month, day) => Date.UTC(year, month - 1, day) / DAY;
const FORMATS = new Map(), formatOf = (locale, options) => { const key = locale + JSON.stringify(options); if (!FORMATS.has(key)) FORMATS.set(key, new Intl.DateTimeFormat(locale, options)); return FORMATS.get(key); };
const dayOf = (when, zone) => {
  if (typeof when === "string" && /^\d{4}-\d{2}-\d{2}([T ][\d:.]+)?$/.test(when)) return dayAt(+when.slice(0, 4), +when.slice(5, 7), +when.slice(8, 10));
  if (typeof when === "number" && Math.abs(when) < 1e7) return when;
  const date = new Date(typeof when === "number" && when >= 1e9 && when < 4e9 ? when * 1000 : when ?? NaN), p = {};
  if (isNaN(date)) return NaN;
  for (const { type, value } of formatOf("en-US", { timeZone: zone, year: "numeric", month: "numeric", day: "numeric" }).formatToParts(date)) p[type] = +value;
  return dayAt(p.year, p.month, p.day);
};
const partsOf = day => { const d = new Date(day * DAY); return { year: d.getUTCFullYear(), month: d.getUTCMonth() + 1, n: d.getUTCDate(), weekday: d.getUTCDay() }; };
const sayDay = (day, locale, options = { weekday: "short", month: "short", day: "numeric" }) => formatOf(locale, { ...options, timeZone: "UTC" }).format(new Date(day * DAY));
const daysUntil = (when, now, zone) => dayOf(when, zone) - dayOf(now, zone);
const midnights = (now, n = 3) => Array.from({ length: n }, (_, i) => { const d = new Date(now); return { at: new Date(d.getFullYear(), d.getMonth(), d.getDate() + i + 1).getTime() + 1000, state: {} }; });

const P = (light, dark) => ({ light, dark });
const GROUND = P("#1C2FA0", "#0F1B5C"), INK = "#FFFFFF", GRAY = "#FFFFFFC7", MUTED = "#FFFFFFA6", GOLD = "#FFCB47", RAYS = [GOLD, "#FF8A7A", "#7FD0FF"];
const t = (s, font, weight = "regular", o = {}) => Text(String(s), { font, weight, color: INK, lineLimit: 1, ...o });
const dias = n => n + (n === 1 ? " día" : " días");

// Lo que falta: días completos, y el reloj vivo hasta la próxima medianoche.
const model = ctx => {
  const left = daysUntil(TARGET, ctx.now, ctx.timeZone), today = dayOf(ctx.now, ctx.timeZone), d = new Date(ctx.now), first = dayAt(YEAR, 1, 1), total = dayOf(TARGET) - first;
  const over = left <= 0, gone = Math.max(0, Math.min(total, today - first));
  return { over, full: left - 1, today, gone, total, month: over ? 12 : today < first ? 0 : partsOf(today).month,
    locale: /^es/.test(ctx.locale) ? ctx.locale : "es-MX", span: [ctx.now, new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1).getTime()] };
};
const clock = (m, font, o = {}) => Text({ timerInterval: m.span, countsDown: true }, { font, weight: "semibold", color: GOLD, monospacedDigit: true, lineLimit: 1, ...LEFT, ...o });

// El motivo: un fuego artificial de 12 rayos, 1 por mes. Encendidos hasta el mes en curso.
const ray = i => {
  const a = (i * 30 - 90) * Math.PI / 180, at = (r, side) => [0.5 + r * Math.cos(a) - side * Math.sin(a), 0.5 + r * Math.sin(a) + side * Math.cos(a)], end = at(0.445, 0);
  return [["M", ...at(0.13, -0.014)], ["L", ...at(0.33, -0.042)], ["Q", ...at(0.385, 0), ...at(0.33, 0.042)], ["L", ...at(0.13, 0.014)], ["Z"], ["M", end[0] + 0.045, end[1]], ["A", ...end, 0.045, 0, 360], ["Z"]];
};
const burst = (m, s) => ZStack({ width: s, height: s, label: m.over ? "Fuego artificial completo" : m.month + " de 12 meses encendidos" },
  RAYS.flatMap((fill, c) => [true, false].map(lit => {
    const d = [0, 1, 2, 3].map(k => k * 3 + c).filter(i => i < m.month === lit).flatMap(ray);
    return d.length ? Path({ d, width: s, height: s, fill, opacity: lit ? 1 : 0.5 }) : null;
  })));

const hero = (m, font) => m.over ? t("¡Ya es 2028!", font > 28 ? 28 : 17, "bold", { accentable: true })
  : m.full > 0 && font < 34 ? HStack({ align: "baseline", spacing: 4 }, t(m.full, 34, "bold", { accentable: true, contentTransition: "numericText" }), t(m.full === 1 ? "día" : "días", 17, "bold"))
  : m.full > 0 ? t(dias(m.full), font, "bold", { accentable: true, contentTransition: "numericText" })
  : clock(m, font < 34 ? 20 : font, { weight: "bold", color: INK, accentable: true });
const after = (m, font) => m.over ? t("Feliz año nuevo", font > 15 ? 17 : 13, "semibold", { color: GOLD })
  : m.full > 0 ? HStack({ spacing: 5, ...LEFT }, t("y", font, "semibold", { color: GOLD }), clock(m, font)) : t("Es hoy a medianoche", font > 15 ? 15 : 13, "regular", { color: GRAY, minScale: 0.9 });

const head = (m, h) => HStack({ spacing: 14, height: h, maxWidth: "infinity" },
  VStack({ align: "leading", spacing: 0, ...FULL, frameAlign: "leading" },
    t("Año Nuevo 2028", 15, "regular", { color: GRAY }), hero(m, 34), after(m, 20), Spacer({ minLength: 0 }),
    t(m.over ? "12 de 12 meses" : "Mes " + m.month + " de 12", 13, "regular", { color: GRAY })),
  burst(m, h));

// Fechas clave en el camino
const MARKS = [["Quedan 300 días", dayOf(TARGET) - 300], ["Quedan 200 días", dayOf(TARGET) - 200], ["Mitad del año", dayAt(YEAR, 7, 2)], ["Quedan 100 días", dayOf(TARGET) - 100], ["Último mes", dayAt(YEAR, 12, 1)], ["Última noche", dayAt(YEAR, 12, 31)]];
const marks = (m, rh, tall) => {
  const next = MARKS.findIndex(([, day]) => day >= m.today);
  return VStack({ spacing: 0, maxWidth: "infinity" }, MARKS.map(([name, day], i) => {
    const n = day - m.today, past = n < 0, on = i === next, date = sayDay(day, m.locale, { day: "numeric", month: "short" });
    const title = t(name, 15, "semibold", { color: past ? MUTED : INK, ...LEFT }), when = t(date, 15, "regular", { color: past ? MUTED : GRAY });
    return HStack({ spacing: 10, height: rh, maxWidth: "infinity" },
      tall ? VStack({ align: "leading", spacing: 6, ...LEFT }, title, when) : title, tall ? null : when,
      past ? Icon("check", { font: 17, color: GRAY, label: name + ", ya pasó", width: 96, frameAlign: "trailing" })
        : t(n === 0 ? "hoy" : "en " + dias(n), 15, on ? "bold" : "regular", { color: on ? GOLD : INK, width: 96, frameAlign: "trailing" }));
  }));
};
// El año en puntos: 1 por día
const year = (m, w) => VStack({ align: "leading", spacing: 8, maxWidth: "infinity" },
  t(m.over ? "365 días de 2027" : "Día " + (m.gone + 1) + " de " + m.total, 15, "semibold", LEFT),
  Dots({ data: Array.from({ length: m.total }, (_, i) => (i < m.gone ? 1 : 0)), columns: 31, gap: 0.35, color: GOLD, empty: { color: INK, opacity: 0.25 }, ...(m.over ? {} : { today: m.gone }), width: w, height: w * 12 / 31, label: m.gone + " días de 2027 ya pasaron" }));

widget = {
  layout: 2,
  initialState: {},
  refreshMinutes: 720,
  timeline(ctx) { return midnights(ctx.now); },
  relevantNow(ctx) { const m = model(ctx); return !m.over && m.full === 0; },
  render(ctx) {
    const m = model(ctx), f = ctx.family, W = ctx.width - 40, H = ctx.height - 40;
    const root = { containerBackground: { linear: [GROUND, GROUND] }, tint: GOLD, color: INK, design: "rounded", padding: 4, spacing: 0, ...FULL };
    if (f === "small") return VStack({ ...root, align: "leading" },
      HStack({ align: "top", spacing: 0, maxWidth: "infinity" }, VStack({ align: "leading", spacing: 0, ...LEFT }, t(m.over ? "Año" : "Para", 15, "regular", { color: GRAY }), t("2028", 20, "bold")), burst(m, 62)),
      Spacer({ minLength: 0 }), hero(m, 28), after(m, 15));
    if (f === "medium") return VStack(root, head(m, H));
    const top = 122;
    if (f === "large") return VStack(root, head(m, top), Spacer({ minLength: 0 }), marks(m, Math.floor((H - top - 16) / 6)));
    if (f === "extraWide") { const w = (W - 32) / 2; return HStack({ ...root, spacing: 32 },
      VStack({ spacing: 0, width: w, maxHeight: "infinity" }, head(m, top), Spacer({ minLength: 0 }), year(m, w)),
      VStack({ spacing: 0, width: w, maxHeight: "infinity" }, marks(m, Math.floor(H / 6), true))); }
    const dots = W * 12 / 31 + 26;
    return VStack(root, head(m, top), Spacer({ minLength: 0 }), year(m, W), Spacer({ minLength: 0 }), marks(m, Math.floor((H - top - dots - 36) / 6)));
  },
  extraWide: ctx => widget.render(ctx),
  lockScreen: {
    circular: ctx => { const m = model(ctx); return Gauge({ value: m.gone, max: m.total, valueLabel: m.over ? "2028" : String(m.full > 0 ? m.full : "hoy"), label: "Días para 2028", style: "circularCapacity" }); },
    rectangular: ctx => { const m = model(ctx), o = { color: "primary" }; return VStack({ align: "leading", spacing: 0, ...LEFT },
      t("Año Nuevo 2028", 15, "semibold", o), t(m.over ? "¡Ya es 2028!" : m.full > 0 ? dias(m.full) + " y" : "Es hoy, en", 15, "regular", o), m.over ? t("Feliz año nuevo", 15, "regular", o) : clock(m, 15, o)); },
    inline: ctx => { const m = model(ctx); return m.over ? Text("¡Ya es 2028!") : m.full > 0 ? Text(dias(m.full) + " para 2028") : HStack(Text("2028 en"), Text({ timerInterval: m.span, countsDown: true })); },
  },
};
