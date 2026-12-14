'use strict';
// Presence is not independent verification. Never upgrade a source to validated here.
window.atlasEvidenceProvenance = record => {
  let url;
  try { url = new URL(record.source_url); } catch { return 'missing'; }
  if (url.protocol !== 'https:' || url.username || url.password || !url.hostname ||
      typeof record.citation !== 'string' || !record.citation.trim()) return 'missing';
  return 'supplied_unverified';
};
