/** GAP-15: E.164 validation and normalization */

/** E.164: + followed by 1-15 digits, first digit non-zero */
const E164_REGEX = /^\+[1-9]\d{6,14}$/;

export class PhoneValidationError extends Error {
  constructor(message = "invalid_phone") {
    super(message);
    this.name = "PhoneValidationError";
  }
}

/** Normalize to E.164 storage key. */
export function normalizePhoneE164(phone: string): string {
  const trimmed = phone.trim();
  const digits = trimmed.replace(/\D/g, "");
  if (!digits) return trimmed;
  return trimmed.startsWith("+") ? `+${digits}` : `+${digits}`;
}

/** Validate and normalize; throws Error('invalid_phone') if invalid. */
export function validateAndNormalizePhoneE164(phone: string): string {
  const normalized = normalizePhoneE164(phone);
  if (!E164_REGEX.test(normalized)) {
    throw new Error("invalid_phone");
  }
  return normalized;
}

/** Mask phone for logs/responses: +237***678 */
export function maskPhoneE164(phone: string): string {
  const n = normalizePhoneE164(phone);
  if (n.length <= 6) return n;
  return `${n.slice(0, 4)}***${n.slice(-3)}`;
}
