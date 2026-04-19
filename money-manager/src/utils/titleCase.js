/**
 * Converts a string to title case as the user types.
 * Capitalises the first letter of each word.
 */
export const toTitleCase = (str) =>
  str.replace(/(^| )(\w)/g, (_, space, ch) => space + ch.toUpperCase());
