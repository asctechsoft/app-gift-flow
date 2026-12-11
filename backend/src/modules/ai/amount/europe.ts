import type { LangTable } from './latin';

/**
 * Bảng số đọc cho fr, de, es, pt, it, tr, ru (F-17 đợt 2), dùng chung bộ máy trong latin.ts.
 * Mọi từ khoá được chuẩn hoá bằng [foldIntl] (bỏ dấu, ß->ss, ı->i) nên khớp cả khi STT bỏ/ thêm dấu.
 * ar/fa chưa có bộ đọc số bằng chữ: chỉ đọc chữ số (kể cả chữ số Ả Rập/Ba Tư) + LLM, luôn buộc cross-check.
 */
export const foldIntl = (s: string): string =>
  s
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .replace(/ß/g, 'ss')
    .replace(/ı/g, 'i')
    .toLowerCase();

const nk = <T>(o: Record<string, T>): Record<string, T> => {
  const out: Record<string, T> = {};
  for (const [k, v] of Object.entries(o)) out[foldIntl(k)] = v;
  return out;
};
const ns = (a: string[]): string[] => a.map(foldIntl);

const COMMON_CUR = ['usd', 'eur', 'gbp', 'jpy', 'krw', 'cny', 'vnd', 'idr', 'try', 'rub', 'thb'];

const mk = (t: Omit<LangTable, 'units' | 'scales' | 'currency' | 'fillers' | 'hundred'> & {
  units: Record<string, number>;
  scales: Record<string, number>;
  currency: string[];
  fillers?: string[];
  hundred?: string[];
}): LangTable => ({
  ...t,
  units: nk(t.units),
  scales: { ...nk(t.scales), k: 1_000, m: 1_000_000 },
  currency: new Set([...ns(t.currency), ...COMMON_CUR]),
  fillers: new Set(ns(t.fillers ?? [])),
  hundred: ns(t.hundred ?? []),
  norm: foldIntl,
});

export const FR: LangTable = mk({
  units: {
    zero: 0, un: 1, une: 1, deux: 2, trois: 3, quatre: 4, cinq: 5, six: 6, sept: 7, huit: 8, neuf: 9, dix: 10,
    onze: 11, douze: 12, treize: 13, quatorze: 14, quinze: 15, seize: 16, vingt: 20, vingts: 20, trente: 30,
    quarante: 40, cinquante: 50, soixante: 60, quatrevingt: 80, quatrevingts: 80, septante: 70, octante: 80, nonante: 90,
  },
  hundred: ['cent', 'cents'],
  scales: { mille: 1_000, million: 1_000_000, millions: 1_000_000, milliard: 1_000_000_000, milliards: 1_000_000_000 },
  fillers: ['et'],
  currency: ['euro', 'euros', 'dollar', 'dollars', 'livre', 'livres', 'franc', 'francs', 'centimes'],
  prep: (s) => s.replace(/-/g, ' ').replace(/quatre[\s-]+vingts?/gi, 'quatrevingt'),
});

export const ES: LangTable = mk({
  units: {
    cero: 0, un: 1, uno: 1, una: 1, dos: 2, tres: 3, cuatro: 4, cinco: 5, seis: 6, siete: 7, ocho: 8, nueve: 9, diez: 10,
    once: 11, doce: 12, trece: 13, catorce: 14, quince: 15, dieciseis: 16, diecisiete: 17, dieciocho: 18, diecinueve: 19,
    veinte: 20, veinti: 20, treinta: 30, cuarenta: 40, cincuenta: 50, sesenta: 60, setenta: 70, ochenta: 80, noventa: 90,
    doscientos: 200, doscientas: 200, trescientos: 300, trescientas: 300, cuatrocientos: 400, cuatrocientas: 400,
    quinientos: 500, quinientas: 500, seiscientos: 600, seiscientas: 600, setecientos: 700, setecientas: 700,
    ochocientos: 800, ochocientas: 800, novecientos: 900, novecientas: 900,
  },
  hundred: ['cien', 'ciento'],
  scales: { mil: 1_000, millon: 1_000_000, millones: 1_000_000, billon: 1_000_000_000_000 },
  fillers: ['y'],
  currency: ['euro', 'euros', 'dolar', 'dolares', 'peso', 'pesos', 'sol', 'soles', 'libra', 'libras', 'centavos'],
  split: true,
});

export const PT: LangTable = mk({
  units: {
    zero: 0, um: 1, uma: 1, dois: 2, duas: 2, tres: 3, quatro: 4, cinco: 5, seis: 6, sete: 7, oito: 8, nove: 9, dez: 10,
    onze: 11, doze: 12, treze: 13, catorze: 14, quatorze: 14, quinze: 15, dezesseis: 16, dezasseis: 16, dezessete: 17,
    dezassete: 17, dezoito: 18, dezenove: 19, dezanove: 19, vinte: 20, trinta: 30, quarenta: 40, cinquenta: 50, sessenta: 60,
    setenta: 70, oitenta: 80, noventa: 90, duzentos: 200, duzentas: 200, trezentos: 300, trezentas: 300, quatrocentos: 400,
    quatrocentas: 400, quinhentos: 500, quinhentas: 500, seiscentos: 600, seiscentas: 600, setecentos: 700, setecentas: 700,
    oitocentos: 800, oitocentas: 800, novecentos: 900, novecentas: 900,
  },
  hundred: ['cem', 'cento'],
  scales: { mil: 1_000, milhao: 1_000_000, milhoes: 1_000_000, bilhao: 1_000_000_000, bilhoes: 1_000_000_000 },
  fillers: ['e'],
  currency: ['real', 'reais', 'euro', 'euros', 'dolar', 'dolares', 'centavos'],
});

export const IT: LangTable = mk({
  units: {
    zero: 0, uno: 1, una: 1, un: 1, due: 2, tre: 3, quattro: 4, cinque: 5, sei: 6, sette: 7, otto: 8, nove: 9, dieci: 10,
    undici: 11, dodici: 12, tredici: 13, quattordici: 14, quindici: 15, sedici: 16, diciassette: 17, diciotto: 18,
    diciannove: 19, venti: 20, vent: 20, trenta: 30, trent: 30, quaranta: 40, quarant: 40, cinquanta: 50, cinquant: 50,
    sessanta: 60, sessant: 60, settanta: 70, settant: 70, ottanta: 80, ottant: 80, novanta: 90, novant: 90,
  },
  hundred: ['cento'],
  scales: { mille: 1_000, mila: 1_000, milione: 1_000_000, milioni: 1_000_000, miliardo: 1_000_000_000, miliardi: 1_000_000_000 },
  fillers: ['e'],
  currency: ['euro', 'euros', 'dollaro', 'dollari', 'sterline', 'centesimi'],
  split: true,
});

export const DE: LangTable = mk({
  units: {
    null: 0, ein: 1, eins: 1, eine: 1, einen: 1, zwei: 2, drei: 3, vier: 4, funf: 5, sechs: 6, sieben: 7, acht: 8, neun: 9,
    zehn: 10, elf: 11, zwolf: 12, dreizehn: 13, vierzehn: 14, funfzehn: 15, sechzehn: 16, siebzehn: 17, achtzehn: 18,
    neunzehn: 19, zwanzig: 20, dreissig: 30, vierzig: 40, funfzig: 50, sechzig: 60, siebzig: 70, achtzig: 80, neunzig: 90,
  },
  hundred: ['hundert'],
  scales: { tausend: 1_000, million: 1_000_000, millionen: 1_000_000, milliarde: 1_000_000_000, milliarden: 1_000_000_000 },
  fillers: ['und'],
  currency: ['euro', 'euros', 'dollar', 'franken', 'chf', 'cent'],
  split: true,
});

export const TR: LangTable = mk({
  units: {
    sifir: 0, bir: 1, iki: 2, uc: 3, dort: 4, bes: 5, alti: 6, yedi: 7, sekiz: 8, dokuz: 9, on: 10, yirmi: 20, otuz: 30,
    kirk: 40, elli: 50, altmis: 60, yetmis: 70, seksen: 80, doksan: 90,
  },
  hundred: ['yuz'],
  scales: { bin: 1_000, milyon: 1_000_000, milyar: 1_000_000_000 },
  currency: ['lira', 'tl', 'liralik', 'kurus'],
});

export const RU: LangTable = mk({
  units: {
    ноль: 0, нуль: 0, один: 1, одна: 1, одно: 1, два: 2, две: 2, три: 3, четыре: 4, пять: 5, шесть: 6, семь: 7, восемь: 8,
    девять: 9, десять: 10, одиннадцать: 11, двенадцать: 12, тринадцать: 13, четырнадцать: 14, пятнадцать: 15,
    шестнадцать: 16, семнадцать: 17, восемнадцать: 18, девятнадцать: 19, двадцать: 20, тридцать: 30, сорок: 40,
    пятьдесят: 50, шестьдесят: 60, семьдесят: 70, восемьдесят: 80, девяносто: 90, сто: 100, двести: 200, триста: 300,
    четыреста: 400, пятьсот: 500, шестьсот: 600, семьсот: 700, восемьсот: 800, девятьсот: 900, полтора: 1.5, полторы: 1.5,
  },
  scales: {
    тысяча: 1_000, тысячи: 1_000, тысяч: 1_000, тыс: 1_000, миллион: 1_000_000, миллиона: 1_000_000, миллионов: 1_000_000,
    млн: 1_000_000, миллиард: 1_000_000_000, миллиарда: 1_000_000_000, миллиардов: 1_000_000_000,
  },
  currency: ['рубль', 'рубля', 'рублей', 'руб', 'р', 'доллар', 'доллара', 'долларов', 'евро'],
});

/** Từ điển hình vị cho các ngôn ngữ ghép từ (de "zweihundertfünfzig", it "duecentocinquanta", es "veintiuno"). */
export const vocabOf = (t: LangTable): Set<string> =>
  new Set([
    ...Object.keys(t.units),
    ...Object.keys(t.scales).filter((k) => k !== 'k' && k !== 'm'),
    ...t.hundred,
    ...[...t.fillers].filter((f) => f.length > 1),
  ]);

export const splitCompound = (word: string, vocab: Set<string>, maxLen = 16): string[] | null => {
  const go = (s: string): string[] | null => {
    if (!s) return [];
    for (let n = Math.min(s.length, maxLen); n > 0; n--) {
      const head = s.slice(0, n);
      if (vocab.has(head)) {
        const rest = go(s.slice(n));
        if (rest) return [head, ...rest];
      }
    }
    return null;
  };
  const r = go(word);
  return r && r.length > 1 ? r : null;
};
