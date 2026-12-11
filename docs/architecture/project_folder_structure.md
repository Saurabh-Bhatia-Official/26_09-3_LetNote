# LetNote project folder structure

```text
LetNote/
├── frontend/                         # Complete Flutter application
│   ├── android/                      # Android project
│   ├── ios/                          # iOS project
│   ├── linux/                        # Linux desktop project
│   ├── macos/                        # macOS desktop project
│   ├── windows/                      # Windows desktop project
│   ├── web/                          # Web project scaffold
│   ├── assets/images/                # Local application assets
│   ├── lib/
│   │   ├── auth/                     # Local username/password authentication
│   │   ├── core/                     # Constants, theme, utilities, encryption
│   │   ├── data/
│   │   │   ├── datasources/          # SQLite database and migrations
│   │   │   ├── models/               # SQLite data models
│   │   │   └── repositories/         # Local data access implementations
│   │   ├── domain/
│   │   │   ├── entities/             # Business entities
│   │   │   └── repositories/         # Repository contracts
│   │   ├── presentation/
│   │   │   ├── providers/            # Riverpod state management
│   │   │   ├── screens/              # Dashboard, notes, editor, search, trash, settings
│   │   │   └── widgets/              # Reusable UI components
│   │   └── main.dart                 # Flutter entry point
│   ├── test/                         # Flutter tests
│   └── pubspec.yaml                  # Flutter dependencies
├── backend/                          # Intentionally empty; reserved for future use
├── docs/
│   ├── architecture/                 # Architecture and folder structure
│   ├── database/                     # SQLite schema documentation
│   ├── deployment/                   # Local setup and recovery guides
│   ├── release/                      # Release notes
│   ├── security/                     # Local authentication and security
│   ├── testing/                      # Test plan and verification status
│   └── user_admin/                   # User guide
├── .github/workflows/                # Flutter build workflow
├── README.md
├── START_HERE.md
├── feature.md
└── run.md
```

The `backend/` directory contains no source code or service configuration in this edition. The Flutter application does not call it. All account and notes data are stored locally in SQLite.
