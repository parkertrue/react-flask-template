/**
 * A pattern that matches any text containing `text`, for the jest-dom
 * matchers that take a string or a RegExp, such as
 * toHaveAccessibleDescription. Vitest types expect.stringContaining as
 * `any`, which the lint refuses as a matcher's argument.
 */
export function containing(text: string): RegExp {
  return new RegExp(text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'))
}
