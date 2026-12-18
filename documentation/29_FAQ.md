# LetNote Frequently Asked Questions

## Does LetNote work offline?
The documented architecture is offline-first and uses local SQLite as the primary source of truth. Individual features should still be checked against the installed build.

## Does configuring the API upload my notes?
No. The supplied README explicitly says the API client does not automatically upload local notes. Remote upload/sync must be explicitly implemented and enabled.

## What happens if the server is down?
Core local workflows should continue. Account or remote API workflows may be unavailable.

## Are all 50 modules already implemented?
The 50-module PDF is a feature checklist. The README explicitly says the supplied source is not certified as implementing every item. Use the feature acceptance matrix and test evidence.

## What is the local database version?
The supplied README documents SQLite schema version 6.

## What are the suggested Pro prices?
The checklist proposes ₹149/month, ₹999/year, and ₹2,499 lifetime. These are proposed values, not confirmation of active billing.
