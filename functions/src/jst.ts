export function jstDateString(now: Date = new Date(), offsetDays = 0): string {
  const fmt = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Tokyo",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  });
  const ymd = fmt.format(now);
  if (offsetDays === 0) {
    return ymd;
  }
  const [year, month, day] = ymd.split("-").map(Number);
  const shifted = Date.UTC(year, month - 1, day + offsetDays, 12);
  return fmt.format(new Date(shifted));
}

export function isValidDateKey(value: string): boolean {
  return /^\d{4}-\d{2}-\d{2}$/.test(value);
}
