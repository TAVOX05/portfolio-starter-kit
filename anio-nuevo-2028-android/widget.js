// Cuenta regresiva para el 1 de enero de 2028, 00:00, en la hora local del teléfono.
const TARGET = "2028-01-01", YEAR = 2027;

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

const M = Modifier, P = ColorProvider, { Normal, SemiBold, Bold } = FontWeight, middle = Alignment.CenterVertically;
const GROUND = P("#1C2FA0", "#0F1B5C"), INK = "#FFFFFF", GRAY = P("#D3D8F2", "#C9CCE0"), TRACK = P("#4F5EB8", "#444E85"), GOLD = "#FFCB47", RAYS = [GOLD, "#FF8A7A", "#7FD0FF"];
const edge = ctx => (ctx.width < 150 || ctx.height < 130 ? 16 : 20);
const say = (text, size, weight, color, m = M, more) => Text(String(text), m, { fontSize: size, fontWeight: weight, color, letterSpacing: 0, maxLines: 1, overflow: TextOverflow.Ellipsis, fontFeatureSettings: "tnum", ...more });
const fits = (room, pitch, ctx) => Math.max(1, Math.floor(room / (pitch * Math.min(ctx.fontScale, 1.2)) + (ctx.fontScale > 1 ? 0.15 : 0)));
const dias = n => n + (n === 1 ? " día" : " días");

// Lo que falta: días completos, y el reloj vivo hasta la próxima medianoche.
const model = ctx => {
  const left = daysUntil(TARGET, ctx.now, ctx.timeZone), today = dayOf(ctx.now, ctx.timeZone), d = new Date(ctx.now), first = dayAt(YEAR, 1, 1), total = dayOf(TARGET) - first, over = left <= 0;
  return { over, full: left - 1, today, total, gone: Math.max(0, Math.min(total, today - first)), month: over ? 12 : today < first ? 0 : partsOf(today).month,
    locale: /^es/.test(ctx.locale) ? ctx.locale : "es-MX", midnight: new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1).getTime() };
};

// El motivo: un fuego artificial de 12 rayos, 1 por mes. Encendidos hasta el mes en curso.
const firework = (m, s, mod = M) => Canvas(mod.size(s).semantics({ contentDescription: m.month + " de 12 meses encendidos" }), { viewport: [100, 100] }, d => {
  for (let i = 0; i < 12; i++) {
    const a = (i * 30 - 90) * Math.PI / 180, at = (r, side) => (50 + r * Math.cos(a) - side * Math.sin(a)).toFixed(2) + " " + (50 + r * Math.sin(a) + side * Math.cos(a)).toFixed(2), look = { color: RAYS[i % 3], alpha: i < m.month ? 1 : 0.5 };
    d.drawPath({ path: Path(`M${at(13, -1.4)} L${at(33, -4.2)} Q${at(38.5, 0)} ${at(33, 4.2)} L${at(13, 1.4)} Z`), ...look });
    d.drawCircle({ radius: 4.5, center: Offset(50 + 44.5 * Math.cos(a), 50 + 44.5 * Math.sin(a)), ...look });
  }
});

// El número: días completos. El último día, el reloj. Después, que ya llegó.
const ticking = (m, size, weight, color) => Chronometer({ base: m.midnight, countDown: true, fontSize: size, fontWeight: weight, color, style: MaterialTheme.typography.bodyLarge.copy({ letterSpacing: 0 }) });
const hero = (m, room, most = 48) => {
  const pick = (list, wide) => list.find(s => s <= most && wide(s) <= room * 0.93) ?? list[list.length - 1];
  if (m.over) return say("¡Ya llegó!", pick([34, 28, 20, 15], s => s * 5.6), Bold, INK);
  if (m.full < 1) return ticking(m, pick([34, 28, 20, 17], s => s * 5), Bold, INK);
  const n = String(m.full).length, big = pick([48, 40, 34, 28], s => s * (n * 0.6 + 1.15) + 4), unit = big >= 34 ? big / 2 : 15;
  return Row(M, { horizontalArrangement: Arrangement.spacedBy(4) }, say(m.full, big, Bold, INK, M.alignByBaseline()), say(m.full === 1 ? "día" : "días", unit, Bold, INK, M.alignByBaseline()));
};
const after = (m, size, tail) => m.over ? say("Feliz año", size, SemiBold, GOLD) : m.full < 1 ? say("A medianoche", 13, Normal, GRAY)
  : Row(M, { horizontalArrangement: Arrangement.spacedBy(5) }, say("y", size, SemiBold, GOLD, M.alignByBaseline()), Box(M.alignByBaseline(), ticking(m, size, SemiBold, GOLD)), tail ? say("para 2028", 13, Normal, GRAY, M.alignByBaseline()) : null);
const title = (m, room) => say(room >= 130 ? "Año Nuevo 2028" : m.over ? "Año 2028" : "Para 2028", 15, Normal, GRAY);
const month = m => say("Mes " + m.month + " de 12", 13, Normal, GRAY);

// El encabezado: el número a un lado, el fuego artificial al otro.
const head = (m, w, h, mod) => { const s = Math.min(h, w * 0.44), room = w - s - 12;
  return Row(mod, { verticalAlignment: middle, horizontalArrangement: Arrangement.spacedBy(12) },
    Column(M.weight(1).fillMaxHeight(), title(m, room), hero(m, room, h < 116 ? 34 : 48), after(m, room >= 130 ? 20 : 17), Spacer(M.weight(1)), month(m)), firework(m, s)); };

// Fechas clave en el camino: primero las que vienen, al final las que ya pasaron.
const MARKS = [["Quedan 300 días", dayOf(TARGET) - 300, "Quedan 300"], ["Quedan 200 días", dayOf(TARGET) - 200, "Quedan 200"], ["Mitad del año", dayAt(YEAR, 7, 2), "Mitad"], ["Quedan 100 días", dayOf(TARGET) - 100, "Quedan 100"], ["Último mes", dayAt(YEAR, 12, 1)], ["Última noche", dayAt(YEAR, 12, 31)]];
const marks = (m, w, k, mod) => {
  const list = [...MARKS.filter(x => x[1] >= m.today), ...MARKS.filter(x => x[1] < m.today)], tiny = w < 125, narrow = w < 190;
  return LazyColumn(mod, itemsIndexed(list, { key: (i, x) => x[0] }, (i, [name, day, short]) => {
    const n = day - m.today, past = n < 0, on = i === 0 && !past, date = sayDay(day, m.locale, { day: "numeric", month: "short" }), ink = past ? GRAY : INK;
    const when = n === 0 ? "hoy" : tiny ? n + " d" : dias(n), done = Icon("check", M.size(20), { tint: GRAY, contentDescription: name + ", ya pasó" });
    if (narrow) return Row(M.fillMaxWidth().fillParentMaxHeight(1 / k), { verticalAlignment: middle }, Column(M.weight(1), { verticalArrangement: Arrangement.spacedBy(4) },
      say(tiny && short || name, 13, SemiBold, ink), say(date + (past ? "" : " · " + when), 13, Normal, on ? GOLD : GRAY)), past ? done : null);
    return Row(M.fillMaxWidth().fillParentMaxHeight(1 / k), { verticalAlignment: middle, horizontalArrangement: Arrangement.spacedBy(10) },
      w < 280 ? Column(M.weight(1), { verticalArrangement: Arrangement.spacedBy(4) }, say(name, 15, SemiBold, ink), say(date, 15, Normal, GRAY)) : [say(name, 15, SemiBold, ink, M.weight(1)), say(date, 15, Normal, GRAY)],
      Box(M.widthIn({ min: 72 }), { contentAlignment: Alignment.CenterEnd }, past ? done : say(when, 15, on ? Bold : Normal, on ? GOLD : INK)));
  }));
};

// El año en puntos: 1 por día
const yearDots = (m, w) => { let c = 31; while (Math.ceil(m.total / c) * w / c > 124) c++;
  return Column(M.fillMaxWidth(), { verticalArrangement: Arrangement.spacedBy(8) }, say(m.over ? "365 días de 2027" : "Día " + (m.gone + 1) + " de " + m.total, 15, SemiBold, INK),
    Dots(M.size(w, Math.ceil(m.total / c) * w / c).semantics({ contentDescription: m.gone + " días de 2027 ya pasaron" }), { data: Array.from({ length: m.total }, (_, i) => (i < m.gone ? 1 : 0)), columns: c, gap: 0.35, shape: "circle", color: GOLD, empty: TRACK, ...(m.over ? {} : { today: m.gone }) })); };

widget = {
  initialState: {},
  refreshMinutes: 720,
  timeline(ctx) { return midnights(ctx.now); },
  render(ctx) {
    const m = model(ctx), f = ctx.size, E = edge(ctx), w = ctx.width - 2 * E, h = ctx.height - 2 * E, all = M.fillMaxSize().padding(E);
    const root = content => Surface({ color: GROUND, contentColor: INK }, content);
    if (f === "small") { const s = Math.max(40, Math.min(w - 54, h - 72));
      return root(Column(all, Row(M.fillMaxWidth(), Column(M.weight(1), say(m.over ? "Año" : "Para", 15, Normal, GRAY), say("2028", 20, Bold, INK)), firework(m, s)), Spacer(M.weight(1)), hero(m, w, 40), after(m, 15))); }
    if (f === "wide") {
      const side = ctx.width >= 480, a = side ? Math.min(w * 0.55, 340) : w, flat = ctx.height < 160;
      const lead = flat ? Row(M.width(a).fillMaxHeight(), { verticalAlignment: middle, horizontalArrangement: Arrangement.spacedBy(12) }, Column(M.weight(1), hero(m, a - h - 12, 34), after(m, 15, true)), firework(m, h)) : head(m, a, h, M.width(a).fillMaxHeight());
      return root(side ? Row(all, { horizontalArrangement: Arrangement.spacedBy(28) }, lead, marks(m, w - a - 28, Math.min(6, fits(h, w - a - 28 < 280 ? 48 : 36, ctx)), M.weight(1).fillMaxHeight())) : Box(all, lead)); }
    if (f === "tall") {
      const s = Math.min(w, h < 340 ? h - 150 : h * 0.3), rest = h - 92 - s - 24, list = rest >= 52;
      return root(Column(all, title(m, w), hero(m, w, 40), after(m, w >= 130 ? 20 : 15), Spacer(M.height(12)), firework(m, s, M.align(Alignment.CenterHorizontally)), Spacer(M.height(12)),
        list ? marks(m, w, Math.min(6, fits(rest, 48, ctx)), M.weight(1).fillMaxWidth()) : [Spacer(M.weight(1)), month(m)])); }
    const dots = ctx.height >= 480, top = Math.max(100, Math.min(dots ? 140 : 190, h * 0.36)), rest = h - top - 14 - (dots ? 168 : 0);
    return root(Column(all, head(m, w, top, M.fillMaxWidth().height(top)), Spacer(M.height(14)), dots ? [yearDots(m, w), Spacer(M.height(14))] : null, marks(m, w, Math.min(6, fits(rest, w < 280 ? 50 : 34, ctx)), M.weight(1).fillMaxWidth())));
  },
  lockScreen: {
    circular: ctx => { const m = model(ctx); return Box(M.fillMaxSize().padding(4).semantics({ contentDescription: m.over ? "Ya es 2028" : dias(Math.max(0, m.full)) + " para 2028" }), { contentAlignment: Alignment.Center },
      CircularProgressIndicator(M.fillMaxSize(), { progress: m.gone / m.total, color: Color.White, trackColor: Color(0x40FFFFFF) }),
      Column(M.padding({ horizontal: ctx.width < 64 || m.over ? 9 : 12 }), { horizontalAlignment: Alignment.CenterHorizontally }, say(m.over ? "2028" : m.full < 1 ? "hoy" : m.full, ctx.width < 64 || m.over ? 12 : 14, Bold, INK), m.over ? null : say(m.full < 1 ? "2028" : m.full === 1 ? "día" : "días", 11, Normal, INK))); },
    rectangular: ctx => { const m = model(ctx); return Column(M.fillMaxSize().padding({ start: 18, end: 12 }), { verticalArrangement: Arrangement.Center },
      say(m.over ? "Año 2028" : "Para 2028", 12, Normal, INK), say(m.over ? "¡Ya llegó!" : m.full < 1 ? "Es hoy" : dias(m.full), ctx.width < 150 ? 15 : 18, Bold, INK)); },
  },
};
