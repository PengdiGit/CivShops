// Old CivShops mod clients stored a plain stack of 64, or 64 CI, as 1 CI.
// A corrected scan keeps the amount the exchange printed.

export function normUnit(s: unknown): string {
  const u = String(s ?? "").trim().toLowerCase();
  return u === "ci" || u === "cs" ? u : "";
}

export function oldStackRewrite(amount: number, unit: string | null): { amount: number; unit: string } {
  const u = normUnit(unit);
  const n = Number(amount);
  if (n === 64 && (u === "" || u === "ci")) return { amount: 1, unit: "ci" };
  return { amount: n, unit: u };
}

function sideWasRewritten(scanAmount: number, scanUnit: string): boolean {
  const rewritten = oldStackRewrite(scanAmount, scanUnit);
  return rewritten.amount !== scanAmount || rewritten.unit !== scanUnit;
}

function sideMatchesOldClient(
  storedAmount: number,
  storedUnit: string | null,
  scanAmount: number,
  scanUnit: string,
): boolean {
  const expected = oldStackRewrite(scanAmount, scanUnit);
  return Number(storedAmount) === expected.amount && normUnit(storedUnit) === expected.unit;
}

export type StackTrade = {
  want_item: string;
  want_amount: number;
  want_unit: string | null;
  sell_item: string;
  sell_amount: number;
  sell_unit: string | null;
  enchants?: string | null;
  notes?: string | null;
};

export type StackScan = {
  inItem: string;
  inAmt: number;
  inUnit: string;
  outItem: string;
  outAmt: number;
  outUnit: string;
};

/** Unknown saved by the old 64 → 1 CI rewrite of this same trade. Exact matches are excluded. */
export function unknownMistakenStackMatch(
  stored: StackTrade,
  scan: StackScan,
  scanEnchants: string,
  scanNotes: string,
  enchantKey: (s: unknown) => string,
  normText: (s: unknown) => string,
  normItem: (s: unknown) => string,
): boolean {
  if (normItem(stored.want_item) !== scan.inItem || normItem(stored.sell_item) !== scan.outItem) return false;
  if (!sideWasRewritten(scan.inAmt, scan.inUnit) && !sideWasRewritten(scan.outAmt, scan.outUnit)) return false;
  if (!sideMatchesOldClient(stored.want_amount, stored.want_unit, scan.inAmt, scan.inUnit)) return false;
  if (!sideMatchesOldClient(stored.sell_amount, stored.sell_unit, scan.outAmt, scan.outUnit)) return false;
  if (scanEnchants && enchantKey(stored.enchants) !== scanEnchants) return false;
  if (scanNotes && normText(stored.notes) !== scanNotes) return false;
  return true;
}
