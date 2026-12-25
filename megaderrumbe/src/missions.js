// lote: "manzanaX,manzanaZ,loteX,loteZ" (manzanas -1..1, lotes 0..1)
const t = (k) => ({ t: k, target: true }), p = (k) => ({ t: k, protect: true });
export const MISSIONS = [
  { id: 'm1', name: 'Primer permiso', brief: 'Dos casas abandonadas estorban la nueva avenida. Tíralas.', preset: 'suburbio', seed: 3, tod: 'dia', force: { '0,0,0,0': t('casa'), '0,0,0,1': t('casa') }, goal: 'target', pct: 0.8, time: 120, c4: 0, reward: 3000 },
  { id: 'm2', name: 'Manzana completa', brief: 'Cuatro predios, un solo turno. Todo al suelo.', preset: 'suburbio', seed: 8, tod: 'tarde', force: { '0,0,0,0': t('casona'), '0,0,1,0': t('casa'), '0,0,0,1': t('tienda'), '0,0,1,1': t('casona') }, goal: 'target', pct: 0.75, time: 150, c4: 2, reward: 4500 },
  { id: 'm3', name: 'La vieja chimenea', brief: 'Dos chimeneas y un silo. Córtalos por la base y elige hacia dónde caen: el tanque elevado azul no se toca.', preset: 'industrial', seed: 5, tod: 'tarde', force: { '0,0,0,0': t('chimenea'), '0,0,1,0': p('elevado'), '0,0,0,1': { t: 'patio' }, '-1,0,1,0': t('chimenea'), '-1,0,1,1': t('silo') }, goal: 'target', pct: 0.8, time: 120, c4: 2, reward: 6000 },
  { id: 'm4', name: 'Nave 7', brief: 'Desmantela la nave y los dos silos. Cuidado con los tanques de combustible… o aprovéchalos.', preset: 'industrial', seed: 12, tod: 'dia', force: { '0,0,0,0': t('nave'), '0,0,1,1': t('silo'), '0,0,1,0': t('silo'), '0,0,0,1': { t: 'patio' } }, goal: 'target', pct: 0.7, time: 150, c4: 3, reward: 8000 },
  { id: 'm5', name: 'Sin cajones', brief: 'Estacionamiento de cuatro niveles. Quita columnas y la gravedad hace el resto.', preset: 'centro', seed: 4, tod: 'dia', force: { '0,0,0,0': t('parking') }, goal: 'target', pct: 0.8, time: 120, c4: 3, reward: 9000 },
  { id: 'm6', name: 'Cirugía urbana', brief: 'Derriba el edificio de departamentos sin tocar la torre de oficinas de al lado.', preset: 'centro', seed: 21, tod: 'niebla', force: { '0,0,0,0': t('depto'), '0,0,1,1': p('oficina'), '0,0,1,0': { t: 'cajones' }, '0,0,0,1': { t: 'parque' } }, goal: 'target', pct: 0.8, time: 150, c4: 5, reward: 12000 },
  { id: 'm7', name: 'Reacción en cadena', brief: 'Zona de gasolineras. Causa $80,000 en daños en dos minutos. Las rachas multiplican.', preset: 'mixta', seed: 17, tod: 'tarde', force: { '0,0,0,0': { t: 'gas' }, '0,0,1,1': { t: 'gas' }, '-1,0,1,0': { t: 'gas' }, '-1,0,1,1': { t: 'patio' }, '0,0,0,1': { t: 'patio' } }, goal: 'cash', cash: 80000, time: 120, c4: 4, reward: 12000 },
  { id: 'm8', name: 'Corporativo quebrado', brief: 'Dos torres gemelas de oficinas: fachada de vidrio, estructura de concreto. Ataca las esquinas.', preset: 'centro', seed: 9, tod: 'dia', force: { '0,0,0,0': t('oficina'), '0,0,1,1': t('oficina') }, goal: 'target', pct: 0.8, time: 180, c4: 4, reward: 15000 },
  { id: 'm9', name: 'Turno nocturno', brief: 'Tres torres deben desaparecer antes del amanecer.', preset: 'centro', seed: 30, tod: 'noche', force: { '0,0,0,0': t('torreB'), '0,0,1,1': t('oficina'), '0,0,1,0': t('bloque') }, goal: 'target', pct: 0.8, time: 210, c4: 6, reward: 20000 },
  { id: 'm10', name: 'MEGADERRUMBE', brief: 'El rascacielos y todo lo que alcance. Causa un millón en daños antes de que se acabe el turno.', preset: 'centro', seed: 44, tod: 'tarde', force: { '0,0,0,0': { t: 'torre' }, '0,0,1,1': { t: 'torreB' }, '-1,0,1,0': { t: 'oficina' }, '-1,0,1,1': { t: 'gas' } }, goal: 'cash', cash: 1000000, time: 300, c4: 10, reward: 40000 },
];
export const FREE = { id: 'free', name: 'Caos libre', brief: 'Sin reloj, sin límites, explosivos infinitos.', preset: 'mixta', seed: 77, tod: 'tarde', force: { '0,0,0,0': { t: 'depto' }, '0,0,1,1': { t: 'torre' }, '-1,0,1,1': { t: 'chimenea' }, '-1,0,1,0': { t: 'gas' } }, goal: 'free', c4: Infinity, reward: 0 };
export const RUSH = { id: 'rush', name: 'Contrarreloj', brief: 'Tres minutos. Causa todo el daño que puedas y supera tu récord.', preset: 'mixta', seed: 51, tod: 'dia', force: { '0,0,0,0': { t: 'tienda' }, '0,0,1,1': { t: 'oficina' } }, goal: 'rush', time: 180, c4: 6, reward: 0 };
export const UPS = [
  { id: 'motor', name: 'Motor', desc: '+10% velocidad y tracción' },
  { id: 'impact', name: 'Impacto', desc: '+16% daño, bola más pesada, brazo más largo' },
  { id: 'armor', name: 'Blindaje', desc: '+22% resistencia' },
  { id: 'c4', name: 'Explosivos', desc: '+1 carga y +8% potencia' },
];
export const upCost = (n) => Math.round((2500 * 1.7 ** n) / 100) * 100;
export const MAXUP = 5;
export const PRICE = { dozer: 0, excavator: 9000, crane: 22000 };
