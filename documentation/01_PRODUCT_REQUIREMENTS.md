# LetNote Product Requirements Document

## 1. Product overview
LetNote is an offline-first personal productivity and note-taking workspace. It combines notes, nested pages, tasks, planning, habits, goals, calendars, reusable templates, and structured databases in one Flutter application.

## 2. Product objectives
1. Make core note-taking and organization available without an internet connection.
2. Keep user data locally stored and under the user's control.
3. Provide a clean, responsive, Notion-inspired workspace experience without copying proprietary branding.
4. Support focused personal workflows for study, work, and personal planning.
5. Offer optional paid capabilities without making locally stored data inaccessible when a subscription ends.
6. Keep optional server connectivity separate from core offline usage.

## 3. Target users
- Students organizing notes, assignments, study plans, and habits.
- Individuals managing personal projects and routines.
- Professionals organizing work notes, tasks, meeting notes, and goals.

## 4. Platforms
Flutter is the client framework. Supported targets must be confirmed by the actual build configuration and tested independently. Responsive design should cover phone, tablet, and desktop/web layouts.

## 5. Functional requirements
The product scope is defined by 50 modules: 01–35 Free and 36–50 Pro. See `03_50_MODULE_CATALOG.md` and `04_FEATURE_ACCEPTANCE_MATRIX.md`.

## 6. Non-functional requirements
- Offline-first: core local workflows must not require API availability.
- Persistence: SQLite is the local source of truth.
- Data safety: schema upgrades must be additive and preserve existing user data.
- Responsiveness: layouts adapt to narrow and wide screens.
- Reliability: errors must be visible and recoverable; never show success before persistence succeeds.
- Security: protect account credentials and any optional remote resources.
- Accessibility: keyboard access, readable contrast, semantic labels, and scalable text.
- Maintainability: feature modules, repository boundaries, documented migrations, and automated tests.

## 7. Out of scope unless separately approved
Automatic cloud synchronization, real-time collaboration, email delivery, push notifications, billing-provider integration, and enterprise administration must not be advertised as available until implemented, configured, and tested.

## 8. Acceptance
A feature is accepted only when UI, domain logic, persistence, validation, failure handling, and relevant automated/manual tests work together.
