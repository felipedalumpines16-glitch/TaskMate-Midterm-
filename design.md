# TaskMate UI/UX Design Guide

## Product Overview
TaskMate — Plan. Focus. Achieve. — is a calm, student-friendly mobile task and deadline organizer built in Flutter. It uses local SQLite accounts and tasks, responsive layouts, and local deadline notifications.

## Direction and Palette
Use rich indigo/purple as the primary color, soft lavender accents, white and very light lavender backgrounds, deep navy headings, and muted slate secondary text. Coral/red indicates overdue or urgent work, amber indicates due soon, and green indicates completed work. Use rounded cards, 12–20 px radii, subtle elevation, 8/12/16/20/24 px spacing, clear hierarchy, and accessible 48 px controls.

## Navigation
A bottom navigation bar exposes Home, Tasks, Calendar, and Profile. Home and Tasks show a prominent floating Add Task button.

## Screens
The native splash uses a plain deep-indigo background, with a minimal vector logo on Android 12 and later. Flutter displays a minimal TaskMate wordmark and animated loading state while initializing local services, then routes to login or registration. Sign-in is required on every launch; account and task data remain local. Login/register support username/email, validation, loading and inline errors. Home shows the user's greeting, progress, counts, and upcoming deadlines. Add/Edit Task includes title, description, subject, due date/time, priority, and reminder settings. Tasks supports All/Pending/Completed filters, category and priority filters, search, due-date sorting, completion toggles, edit/delete, and overdue labels. Calendar marks dates with tasks and displays the selected day's tasks. Details support edit, complete/reopen, reminder, and delete. Profile supports local avatar capture/gallery selection and username/email editing, notification settings, About, sign-out confirmation, and signed-out handling.

## Local Data Model
SQLite stores users with a unique username/email, PBKDF2-SHA256 password hash, optional local profile-picture path, and creation timestamp. Tasks are stored with a foreign key to their owning user, category, priority, deadline, reminder state, and timestamps. Local sessions persist between launches; there is no cloud synchronization.

## States and Accessibility
Every screen must handle loading, empty, success, and error states. Destructive actions require confirmation. Use readable contrast and touch targets of at least 44–48 px. Keep layouts scrollable and compatible with small Android and iOS screens.
