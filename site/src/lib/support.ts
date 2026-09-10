export const supportSiteKey = '0x4AAAAAAErxnszg-NwEY4yj';
export const supportTopics = [
  { value: 'bug', label: 'Report a problem' },
  { value: 'help', label: 'Ask a question' },
  { value: 'feature', label: 'Suggest a feature' },
  { value: 'privacy', label: 'Privacy request' }
] as const;

export interface SupportInput {
  email: string;
  topic: typeof supportTopics[number]['value'];
  subject: string;
  content: string;
  appVersion: string;
  macosVersion: string;
  macModel: string;
  turnstileToken: string;
}

export function validateSupportInput(value: unknown): SupportInput | null {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return null;
  const source = value as Record<string, unknown>;
  const limits = { email: 254, topic: 20, subject: 200, content: 10000, appVersion: 80, macosVersion: 80, macModel: 120, turnstileToken: 2048 };
  const clean: Record<string, string> = {};
  for (const [key, limit] of Object.entries(limits)) {
    const v = source[key] ?? '';
    if (typeof v !== 'string' || v.length > limit) return null;
    clean[key] = v.trim();
  }
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(clean.email) || !clean.subject || !clean.content || !clean.turnstileToken) return null;
  if (!supportTopics.some((topic) => topic.value === clean.topic)) return null;
  clean.email = clean.email.toLowerCase();
  return clean as unknown as SupportInput;
}
