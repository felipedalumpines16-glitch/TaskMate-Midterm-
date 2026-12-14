import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../models/app_user.dart';
import '../models/task.dart';
import '../services/auth_service.dart';
import '../services/task_service.dart';
import 'profile_page.dart';
import 'task_widgets.dart';

const indigo = Color(0xFF5B4ACF);
const navy = Color(0xFF18233A);

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.auth,
    required this.tasks,
    required this.user,
  });
  final AuthService auth;
  final TaskService tasks;
  final AppUser user;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(tasks: widget.tasks, user: widget.user),
      TasksPage(tasks: widget.tasks, user: widget.user),
      CalendarPage(tasks: widget.tasks, user: widget.user),
      ProfilePage(auth: widget.auth, user: widget.user),
    ];
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FF),
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (v) => setState(() => index = v),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_outlined),
            selectedIcon: Icon(Icons.checklist),
            label: 'Tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Calendar',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
      floatingActionButton: index < 2
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      TaskFormPage(tasks: widget.tasks, user: widget.user),
                ),
              ),
              backgroundColor: indigo,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Add Task'),
            )
          : null,
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.tasks, required this.user});
  final TaskService tasks;
  final AppUser user;
  @override
  Widget build(BuildContext context) => StreamBuilder<List<TaskModel>>(
    stream: tasks.watchTasks(user.id),
    builder: (context, snapshot) {
      final list = snapshot.data ?? [];
      final done = list.where((t) => t.isCompleted).length;
      final progress = list.isEmpty ? 0.0 : done / list.length;
      final upcoming = list.where((t) => !t.isCompleted).toList()
        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
      return SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Good day, ${user.username}',
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: navy,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: indigo,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'My Progress',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$done of ${list.length} tasks completed',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    color: Colors.white,
                    backgroundColor: Colors.white24,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            ..._deadlineSection(
              'Overdue',
              upcoming.where((t) => t.dueAt.isBefore(DateTime.now())).toList(),
              tasks,
              user,
              'No overdue tasks',
            ),
            ..._deadlineSection(
              'Upcoming Deadlines',
              upcoming.where((t) => !t.dueAt.isBefore(DateTime.now())).toList(),
              tasks,
              user,
              'No upcoming deadlines. Add your first task!',
            ),
          ],
        ),
      );
    },
  );
}

List<Widget> _deadlineSection(
  String title,
  List<TaskModel> tasksForSection,
  TaskService tasks,
  AppUser user,
  String emptyMessage,
) => [
  Text(
    title,
    style: const TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.bold,
      color: navy,
    ),
  ),
  const SizedBox(height: 12),
  if (tasksForSection.isEmpty)
    EmptyState(emptyMessage)
  else
    ...tasksForSection
        .take(5)
        .map((task) => TaskCard(task: task, tasks: tasks, user: user)),
  const SizedBox(height: 24),
];

class TasksPage extends StatefulWidget {
  const TasksPage({super.key, required this.tasks, required this.user});
  final TaskService tasks;
  final AppUser user;
  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  String filter = 'All', query = '';
  String categoryFilter = 'All', priorityFilter = 'All';
  @override
  Widget build(BuildContext context) => StreamBuilder<List<TaskModel>>(
    stream: widget.tasks.watchTasks(widget.user.id),
    builder: (context, snapshot) {
      final allTasks = snapshot.data ?? [];
      var list = allTasks;
      if (filter == 'Pending') {
        list = list.where((t) => !t.isCompleted).toList();
      }
      if (filter == 'Completed') {
        list = list.where((t) => t.isCompleted).toList();
      }
      if (query.isNotEmpty) {
        list = list
            .where(
              (t) =>
                  t.title.toLowerCase().contains(query.toLowerCase()) ||
                  t.description.toLowerCase().contains(query.toLowerCase()) ||
                  t.subject.toLowerCase().contains(query.toLowerCase()),
            )
            .toList();
      }
      if (categoryFilter != 'All') {
        list = list.where((t) => t.subject == categoryFilter).toList();
      }
      if (priorityFilter != 'All') {
        list = list.where((t) => t.priority == priorityFilter).toList();
      }
      list.sort((a, b) => a.dueAt.compareTo(b.dueAt));
      final categories = allTasks
          .map((task) => task.subject.trim())
          .where((category) => category.isNotEmpty)
          .toSet()
          .toList();
      if (categoryFilter != 'All' && !categories.contains(categoryFilter)) {
        categories.add(categoryFilter);
      }
      categories.sort();
      return SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'My Tasks',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: navy,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                onChanged: (v) => setState(() => query = v),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Search tasks',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: ['All', 'Pending', 'Completed']
                    .map(
                      (f) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f),
                          selected: filter == f,
                          onSelected: (v) => setState(() => filter = f),
                          selectedColor: const Color(0xFFE6E0FF),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: categoryFilter,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: [
                        const DropdownMenuItem(
                          value: 'All',
                          child: Text('All categories'),
                        ),
                        ...categories.map(
                          (category) => DropdownMenuItem(
                            value: category,
                            child: Text(
                              category,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => categoryFilter = value ?? 'All'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: priorityFilter,
                      decoration: const InputDecoration(labelText: 'Priority'),
                      items: const [
                        DropdownMenuItem(value: 'All', child: Text('All')),
                        DropdownMenuItem(value: 'low', child: Text('Low')),
                        DropdownMenuItem(
                          value: 'medium',
                          child: Text('Medium'),
                        ),
                        DropdownMenuItem(value: 'high', child: Text('High')),
                      ],
                      onChanged: (value) =>
                          setState(() => priorityFilter = value ?? 'All'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: list.isEmpty
                  ? const EmptyState('No tasks match this view')
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 80),
                      children: list
                          .map(
                            (t) => TaskCard(
                              task: t,
                              tasks: widget.tasks,
                              user: widget.user,
                            ),
                          )
                          .toList(),
                    ),
            ),
          ],
        ),
      );
    },
  );
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, required this.tasks, required this.user});
  final TaskService tasks;
  final AppUser user;
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  DateTime selected = DateTime.now(), focused = DateTime.now();
  @override
  Widget build(BuildContext context) => StreamBuilder<List<TaskModel>>(
    stream: widget.tasks.watchTasks(widget.user.id),
    builder: (context, snapshot) {
      final list = snapshot.data ?? [];
      final day = list.where((t) => isSameDay(t.dueAt, selected)).toList();
      return SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Calendar',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: navy,
              ),
            ),
            TableCalendar<TaskModel>(
              firstDay: DateTime.utc(2020),
              lastDay: DateTime.utc(2035),
              focusedDay: focused,
              selectedDayPredicate: (d) => isSameDay(d, selected),
              onDaySelected: (d, f) => setState(() => selected = focused = d),
              eventLoader: (d) =>
                  list.where((t) => isSameDay(t.dueAt, d)).toList(),
              calendarStyle: const CalendarStyle(
                markerDecoration: BoxDecoration(
                  color: indigo,
                  shape: BoxShape.circle,
                ),
                selectedDecoration: BoxDecoration(
                  color: indigo,
                  shape: BoxShape.circle,
                ),
              ),
              headerStyle: const HeaderStyle(
                formatButtonVisible: false,
                titleCentered: true,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              DateFormat('EEEE, MMMM d').format(selected),
              style: const TextStyle(fontWeight: FontWeight.bold, color: navy),
            ),
            if (day.isEmpty)
              const EmptyState('No tasks due this day')
            else
              ...day.map(
                (t) =>
                    TaskCard(task: t, tasks: widget.tasks, user: widget.user),
              ),
          ],
        ),
      );
    },
  );
}
