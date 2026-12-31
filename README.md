# Project 01: Student Information Management System

A modular Dart console application and matching REST API server for managing students, teachers, courses, enrollments, attendance, academic results, and institutional reports with role-based access control (`Admin`, `Teacher`, `Student`).

## Project Structure

```text
student_management_system/
├── bin/
│   ├── main.dart                  # Console application entry point
│   └── server.dart                # Standalone REST API server entry point
├── lib/
│   ├── api/                       # HTTP client wrapper (package:http) & config
│   ├── models/                    # OOP models (Entity, Person, Student, Teacher, AdminUser, Course, ...)
│   ├── screens/                   # Menu-driven role-based console UI screens
│   ├── server/                    # Built-in REST API server & JSON-persisted DataStore
│   ├── services/                  # Business logic separated from UI
│   └── utils/                     # Custom exceptions, validators, ConsoleIO helpers
└── test/
    ├── models_test.dart           # OOP, encapsulation, JSON, and grading tests
    ├── validators_test.dart       # Input and date validation tests
    └── api_integration_test.dart  # End-to-end HTTP integration & RBAC tests
```

## Quick Start

### 1. Install dependencies
```bash
dart pub get
```

### 2. Run the application

**Option A — Single command (starts built-in REST API server automatically and connects over HTTP):**
```bash
dart run bin/main.dart --with-server
```

**Option B — Two terminals (standalone server + console client):**
```bash
# Terminal 1: Start the REST API server on http://127.0.0.1:8080
dart run bin/server.dart

# Terminal 2: Launch the Dart console client
dart run bin/main.dart
```

**Option C — Connect to an external REST API:**
```bash
dart run bin/main.dart --api-url=http://your-api-host:8080
```

## Default Seeded Demo Accounts

| Role | Username | Password | Linked Profile |
| :--- | :--- | :--- | :--- |
| Admin | `admin` | `admin123` | Dr. Elena Vance |
| Teacher | `teacher1` | `teacher123` | Prof. Marcus Chen (`TCH-1`) |
| Teacher | `teacher2` | `teacher123` | Dr. Sofia Patel (`TCH-2`) |
| Student | `student1` | `student123` | Alice Johnson (`STU-1`) |
| Student | `student2` | `student123` | Bob Williams (`STU-2`) |

## REST API Resources

- `GET /health`
- `POST /auth/login`, `POST /auth/logout`, `GET /auth/me`, `GET/POST/PUT/DELETE /auth/users`
- `GET/POST/PUT/DELETE /students` (supports `?q=` search by ID, code, name, major)
- `GET/POST/PUT/DELETE /teachers`
- `GET/POST/PUT/DELETE /courses` (supports `?teacherId=`)
- `GET/POST/PUT/DELETE /enrollments` (supports `?studentId=`, `?courseId=`)
- `GET/POST/PUT/DELETE /attendance` (supports `?studentId=`, `?courseId=`, `?date=`)
- `GET/POST/PUT/DELETE /results` (supports `?studentId=`, `?courseId=`)

## Grading & Attendance Formulas

- **Academic Total Score:** `Assignment (20%) + Midterm (30%) + Final (50%)`
- **Grades:** `A >= 90`, `B >= 80`, `C >= 70`, `D >= 60`, `F < 60`
- **Attendance Percentage:** `((Present + Late) / Total Recorded Sessions) * 100`

## Running Tests & Static Analysis

```bash
dart analyze
dart test
```
