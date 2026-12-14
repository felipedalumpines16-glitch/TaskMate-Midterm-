import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/app_user.dart';
import '../models/task.dart';
import '../services/task_service.dart';
import '../services/notification_service.dart';
import 'main_shell.dart';

class EmptyState extends StatelessWidget {
  const EmptyState(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        const Icon(Icons.task_alt_outlined, size: 40, color: indigo),
        const SizedBox(height: 8),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF6B7280)),
        ),
      ],
    ),
  );
}

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.tasks,
    required this.user,
  });
  final TaskModel task;
  final TaskService tasks;
  final AppUser user;
  @override
  Widget build(BuildContext context) {
    final overdue = !task.isCompleted && task.dueAt.isBefore(DateTime.now());
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TaskFormPage(tasks: tasks, user: user, task: task),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Checkbox(
                value: task.isCompleted,
                onChanged: (v) =>
                    tasks.setCompleted(user.id, task.id!, v ?? false),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: navy,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${task.subject.isEmpty ? 'General' : task.subject} • ${DateFormat('MMM d, h:mm a').format(task.dueAt)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: overdue
                            ? const Color(0xFFD94F59)
                            : const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: task.priority == 'high'
                      ? const Color(0xFFFFE5E7)
                      : const Color(0xFFE6E0FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  task.priority.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TaskFormPage extends StatefulWidget {
  const TaskFormPage({
    super.key,
    required this.tasks,
    required this.user,
    this.task,
  });
  final TaskService tasks;
  final AppUser user;
  final TaskModel? task;
  @override
  State<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends State<TaskFormPage> {
  late TextEditingController title, description, subject;
  late DateTime due;
  String priority = 'medium';
  bool reminder = false, loading = false;
  @override
  void initState() {
    super.initState();
    title = TextEditingController(text: widget.task?.title);
    description = TextEditingController(text: widget.task?.description);
    subject = TextEditingController(text: widget.task?.subject);
    due = widget.task?.dueAt ?? DateTime.now().add(const Duration(hours: 1));
    priority = widget.task?.priority ?? 'medium';
    reminder = widget.task?.reminderEnabled ?? false;
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    subject.dispose();
    super.dispose();
  }

  Future<void> pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: due,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (!mounted || d == null) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(due),
    );
    if (!mounted || t == null) return;
    setState(() => due = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> save() async {
    if (title.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Task title is required')));
      return;
    }
    setLoading(true);
    try {
      final now = DateTime.now();
      final id = widget.task?.id;
      final reminderAt = reminder ? due : null;
      final task = TaskModel(
        id: id,
        userId: widget.user.id,
        title: title.text.trim(),
        description: description.text.trim(),
        subject: subject.text.trim(),
        dueAt: due,
        priority: priority,
        isCompleted: widget.task?.isCompleted ?? false,
        reminderEnabled: reminder,
        reminderAt: reminderAt,
        createdAt: widget.task?.createdAt ?? now,
        updatedAt: now,
      );
      final taskId = id ?? await widget.tasks.createTask(widget.user.id, task);
      if (id != null) await widget.tasks.updateTask(widget.user.id, id, task);
      if (reminder) {
        await NotificationService.instance.requestPermission();
        await NotificationService.instance.scheduleTask(
          taskId,
          task.title,
          due,
        );
      } else {
        await NotificationService.instance.cancelTask(taskId);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not save task: $e')));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void setLoading(bool v) => setState(() => loading = v);
  Future<void> remove() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete task?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true && widget.task != null) {
      await NotificationService.instance.cancelTask(widget.task!.id!);
      await widget.tasks.deleteTask(widget.user.id, widget.task!.id!);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.task == null ? 'Add Task' : 'Task Details'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          controller: title,
          decoration: const InputDecoration(
            labelText: 'Task title *',
            filled: true,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: description,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Description',
            filled: true,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: subject,
          decoration: const InputDecoration(
            labelText: 'Subject / category',
            filled: true,
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          tileColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: const Text('Due date and time'),
          subtitle: Text(DateFormat('MMM d, yyyy • h:mm a').format(due)),
          trailing: const Icon(Icons.calendar_today_outlined),
          onTap: pickDate,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: priority,
          decoration: const InputDecoration(
            labelText: 'Priority',
            filled: true,
          ),
          items: const [
            DropdownMenuItem(value: 'low', child: Text('Low')),
            DropdownMenuItem(value: 'medium', child: Text('Medium')),
            DropdownMenuItem(value: 'high', child: Text('High')),
          ],
          onChanged: (v) => setState(() => priority = v!),
        ),
        SwitchListTile(
          title: const Text('Deadline reminder'),
          subtitle: const Text('Notify at the selected due time'),
          value: reminder,
          onChanged: (v) => setState(() => reminder = v),
        ),
        const SizedBox(height: 16),
        if (widget.task != null) ...[
          OutlinedButton(
            onPressed: () => widget.tasks.setCompleted(
              widget.user.id,
              widget.task!.id!,
              !widget.task!.isCompleted,
            ),
            child: Text(
              widget.task!.isCompleted ? 'Mark incomplete' : 'Mark complete',
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: remove,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFD94F59),
            ),
            child: const Text('Delete task'),
          ),
        ],
        const SizedBox(height: 8),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: loading ? null : save,
            style: FilledButton.styleFrom(backgroundColor: indigo),
            child: loading
                ? const CircularProgressIndicator(color: Colors.white)
                : const Text('Save Task'),
          ),
        ),
      ],
    ),
  );
}
